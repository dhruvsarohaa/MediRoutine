"""Tests for ai.py: ports of MediRoutineTests/VoiceAssistantTests.swift. No network, no real keys."""

from __future__ import annotations

import asyncio
import base64
import json
import os
import sys

import httpx
import pytest
from fastapi import FastAPI
from fastapi.testclient import TestClient

sys.path.insert(0, os.path.join(os.path.dirname(__file__), ".."))

import ai  # noqa: E402

FAKE_GROQ = "FAKE_GROQ_KEY_FOR_TESTS"
FAKE_GEMINI = "FAKE_GEMINI_KEY_FOR_TESTS"


def run(coro):
    return asyncio.run(coro)


@pytest.fixture(autouse=True)
def clean_env(monkeypatch):
    monkeypatch.delenv("GROQ_API_KEY", raising=False)
    monkeypatch.delenv("GEMINI_API_KEY", raising=False)


def both_keys(monkeypatch):
    monkeypatch.setenv("GROQ_API_KEY", FAKE_GROQ)
    monkeypatch.setenv("GEMINI_API_KEY", FAKE_GEMINI)


def groq_chat_body(content: str) -> dict:
    return {"choices": [{"message": {"content": content}}]}


def gemini_body(text: str) -> dict:
    return {"candidates": [{"content": {"parts": [{"text": text}]}}]}


GOOD_JSON = json.dumps(
    {
        "answer": "Take it with food.",
        "category": "Diet",
        "is_emergency": False,
        "action": "Ask your pharmacist",
        "language_code": "hi-IN",
    }
)


def client_for(handler) -> httpx.AsyncClient:
    return httpx.AsyncClient(transport=httpx.MockTransport(handler))


# MARK: parsing


def test_parses_structured_json():
    r = ai.parse_reply(GOOD_JSON)
    assert r == {
        "answer": "Take it with food.",
        "category": "Diet",
        "is_emergency": False,
        "action": "Ask your pharmacist",
        "language_code": "hi-IN",
    }


def test_parses_json_inside_code_fences_and_strips_markdown():
    raw = '```json\n{"answer": "**Drink** water # now", "category": "Nonsense", "is_emergency": true, "action": ""}\n```'
    r = ai.parse_reply(raw)
    assert r["answer"] == "Drink water  now"
    assert r["category"] == "General Health"  # unknown category falls back
    assert r["is_emergency"] is True
    assert r["action"] is None  # empty action becomes None


def test_plain_text_falls_back_to_answer():
    r = ai.parse_reply("  Just rest and drink water.  ")
    assert r["answer"] == "Just rest and drink water."
    assert r["category"] == "General Health"
    assert r["is_emergency"] is False and r["action"] is None and r["language_code"] is None


def test_json_without_answer_falls_back_to_raw_text():
    r = ai.parse_reply('{"category": "Diet"}')
    assert r["answer"] == '{"category": "Diet"}'


# MARK: prompt and safety


def test_emergency_detector_catches_english_and_hindi():
    for text in ["I have chest pain", "CAN'T BREATHE", "he is unconscious", "मुझे सीने में दर्द है", "वह बेहोश हो गया"]:
        assert ai.contains_emergency(text), text
    for text in ["Can I take paracetamol with metformin?", "What should I eat?"]:
        assert not ai.contains_emergency(text), text


def test_system_prompt_includes_language_safety_and_context():
    prompt = ai.build_system_prompt("ta-IN", "Takes Metformin 500 mg")
    assert "app language: ta-IN" in prompt
    assert "Never diagnose, never prescribe" in prompt
    assert "call 112" in prompt
    assert "Takes Metformin 500 mg" in prompt
    assert "en-IN, hi-IN, ta-IN, te-IN, bn-IN, mr-IN, gu-IN, kn-IN, ml-IN, pa-IN" in prompt
    assert "Drug Interaction, Missed Dose, Diet, Side Effects, Cost Saving, Insurance, General Health, Emergency" in prompt
    assert "health context" not in ai.build_system_prompt("en-IN", "   ")


def test_missing_or_placeholder_key_is_rejected(monkeypatch):
    assert ai.groq_key() is None
    monkeypatch.setenv("GROQ_API_KEY", "YOUR_GROQ_API_KEY")
    monkeypatch.setenv("GEMINI_API_KEY", "   ")
    assert ai.groq_key() is None and ai.gemini_key() is None
    assert ai.providers() == []
    monkeypatch.setenv("GEMINI_API_KEY", f"  {FAKE_GEMINI} ")
    assert ai.gemini_key() == FAKE_GEMINI
    assert [p.name for p in ai.providers()] == ["Gemini"]  # Gemini-only without a Groq key


def test_safety_net_forces_emergency_and_112_even_if_model_misses_it():
    parsed = ai.apply_safety_net("I have chest pain", ai.parse_reply(GOOD_JSON))
    assert parsed["is_emergency"] is True
    assert parsed["category"] == "Emergency"
    assert parsed["answer"].endswith("Please call 112 for emergency help.")
    again = ai.apply_safety_net("chest pain", parsed)
    assert again["answer"].count("112") == 1  # not appended twice


# MARK: providers (request shape)


def test_groq_chat_sends_expected_request_and_parses_reply(monkeypatch):
    both_keys(monkeypatch)
    seen = {}

    def handler(request: httpx.Request) -> httpx.Response:
        seen["url"] = str(request.url)
        seen["auth"] = request.headers["authorization"]
        seen["body"] = json.loads(request.content)
        return httpx.Response(200, json=groq_chat_body(GOOD_JSON))

    async def go():
        async with client_for(handler) as client:
            return await ai.chat_answer(
                client, "Can I take paracetamol?", [{"role": "user", "content": "hi"}, {"role": "assistant", "content": "hello"}], "en-IN", ""
            )

    result = run(go())
    assert seen["url"] == "https://api.groq.com/openai/v1/chat/completions"
    assert seen["auth"] == f"Bearer {FAKE_GROQ}"
    body = seen["body"]
    assert body["model"] == "openai/gpt-oss-120b"
    assert body["response_format"] == {"type": "json_object"}
    assert body["messages"][0]["role"] == "system"
    assert [m["role"] for m in body["messages"][1:]] == ["user", "assistant", "user"]
    assert body["messages"][-1]["content"] == "Can I take paracetamol?"
    assert result["answer"] == "Take it with food." and result["category"] == "Diet"


def test_gemini_chat_uses_header_key_and_parses_parts(monkeypatch):
    monkeypatch.setenv("GEMINI_API_KEY", FAKE_GEMINI)
    seen = {}

    def handler(request: httpx.Request) -> httpx.Response:
        seen["url"] = str(request.url)
        seen["key_header"] = request.headers["x-goog-api-key"]
        seen["body"] = json.loads(request.content)
        return httpx.Response(200, json={"candidates": [{"content": {"parts": [{"text": GOOD_JSON[:20]}, {"text": GOOD_JSON[20:]}]}}]})

    async def go():
        async with client_for(handler) as client:
            return await ai.chat_answer(client, "Hello", [{"role": "assistant", "content": "earlier"}], "en-IN", "ctx")

    result = run(go())
    assert FAKE_GEMINI not in seen["url"]  # key never in the URL
    assert seen["key_header"] == FAKE_GEMINI
    assert seen["url"].endswith(":generateContent")
    body = seen["body"]
    assert body["contents"][0] == {"role": "model", "parts": [{"text": "earlier"}]}
    assert body["contents"][-1] == {"role": "user", "parts": [{"text": "Hello"}]}
    assert "ctx" in body["systemInstruction"]["parts"][0]["text"]
    assert body["generationConfig"]["responseMimeType"] == "application/json"
    assert result["answer"] == "Take it with food."


def test_groq_transcribe_sends_multipart_audio(monkeypatch):
    both_keys(monkeypatch)
    seen = {}

    def handler(request: httpx.Request) -> httpx.Response:
        seen["url"] = str(request.url)
        seen["ctype"] = request.headers["content-type"]
        seen["body"] = request.content
        return httpx.Response(200, json={"text": " नमस्ते "})

    async def go():
        async with client_for(handler) as client:
            return await ai.transcribe_audio(client, b"RIFFfakewav", "audio/wav")

    assert run(go()) == "नमस्ते"
    assert seen["url"].endswith("/audio/transcriptions")
    assert seen["ctype"].startswith("multipart/form-data")
    assert b"whisper-large-v3-turbo" in seen["body"] and b"RIFFfakewav" in seen["body"]


def test_gemini_transcribe_sends_inline_audio(monkeypatch):
    monkeypatch.setenv("GEMINI_API_KEY", FAKE_GEMINI)
    seen = {}

    def handler(request: httpx.Request) -> httpx.Response:
        seen["body"] = json.loads(request.content)
        return httpx.Response(200, json=gemini_body("hello there"))

    async def go():
        async with client_for(handler) as client:
            return await ai.transcribe_audio(client, b"abc", "audio/webm")

    assert run(go()) == "hello there"
    part = seen["body"]["contents"][0]["parts"][1]["inline_data"]
    assert part == {"mime_type": "audio/webm", "data": base64.b64encode(b"abc").decode()}


# MARK: orchestration


def test_falls_back_to_gemini_when_groq_fails_and_surfaces_server_message(monkeypatch):
    both_keys(monkeypatch)
    calls = []

    def handler(request: httpx.Request) -> httpx.Response:
        calls.append(request.url.host)
        if request.url.host == "api.groq.com":
            return httpx.Response(429, json={"error": {"message": "rate limited"}})
        return httpx.Response(200, json=gemini_body(GOOD_JSON))

    async def go():
        async with client_for(handler) as client:
            return await ai.chat_answer(client, "Hello", [], "en-IN", "")

    assert run(go())["answer"] == "Take it with food."
    assert calls == ["api.groq.com", "generativelanguage.googleapis.com"]


def test_all_providers_failing_raises_with_last_message(monkeypatch):
    both_keys(monkeypatch)

    def handler(request: httpx.Request) -> httpx.Response:
        return httpx.Response(500, json={"error": {"message": "boom"}})

    async def go():
        async with client_for(handler) as client:
            return await ai.chat_answer(client, "Hello", [], "en-IN", "")

    with pytest.raises(ai.ProviderError) as info:
        run(go())
    assert "Gemini returned an error (500): boom" in str(info.value)


def test_network_failure_is_a_provider_error(monkeypatch):
    monkeypatch.setenv("GEMINI_API_KEY", FAKE_GEMINI)

    def handler(request: httpx.Request) -> httpx.Response:
        raise httpx.ConnectError("no route", request=request)

    async def go():
        async with client_for(handler) as client:
            return await ai.chat_answer(client, "Hello", [], "en-IN", "")

    with pytest.raises(ai.ProviderError, match="Could not reach Gemini"):
        run(go())


def test_emergency_is_forced_even_if_model_misses_it(monkeypatch):
    monkeypatch.setenv("GEMINI_API_KEY", FAKE_GEMINI)

    def handler(request: httpx.Request) -> httpx.Response:
        return httpx.Response(200, json=gemini_body(GOOD_JSON))

    async def go():
        async with client_for(handler) as client:
            return await ai.chat_answer(client, "My father has chest pain", [], "en-IN", "")

    r = run(go())
    assert r["is_emergency"] is True and r["category"] == "Emergency" and "112" in r["answer"]


def test_history_is_trimmed_to_the_last_8_turns(monkeypatch):
    monkeypatch.setenv("GEMINI_API_KEY", FAKE_GEMINI)
    seen = {}

    def handler(request: httpx.Request) -> httpx.Response:
        seen["n"] = len(json.loads(request.content)["contents"])
        return httpx.Response(200, json=gemini_body(GOOD_JSON))

    history = [{"role": "user" if i % 2 == 0 else "assistant", "content": f"m{i}"} for i in range(30)]

    async def go():
        async with client_for(handler) as client:
            await ai.chat_answer(client, "q", history, "en-IN", "")

    run(go())
    assert seen["n"] == 16 + 1


def test_unsupported_language_code_in_reply_falls_back_to_request_language(monkeypatch):
    monkeypatch.setenv("GEMINI_API_KEY", FAKE_GEMINI)
    odd = json.dumps({"answer": "ok", "category": "Diet", "is_emergency": False, "action": "", "language_code": "xx-XX"})

    def handler(request: httpx.Request) -> httpx.Response:
        return httpx.Response(200, json=gemini_body(odd))

    async def go():
        async with client_for(handler) as client:
            return await ai.chat_answer(client, "q", [], "ta-IN", "")

    assert run(go())["language_code"] == "ta-IN"


# MARK: HTTP API


def api() -> TestClient:
    app = FastAPI()
    app.include_router(ai.router)
    return TestClient(app)


def test_api_returns_503_without_any_key():
    r = api().post("/ai/chat", json={"question": "hello"})
    assert r.status_code == 503
    assert api().post("/ai/transcribe", json={"audio_base64": "AAAA"}).status_code == 503


def test_api_validates_input(monkeypatch):
    monkeypatch.setenv("GEMINI_API_KEY", FAKE_GEMINI)
    c = api()
    assert c.post("/ai/chat", json={"question": ""}).status_code == 422
    assert c.post("/ai/chat", json={"question": "x" * 2001}).status_code == 422
    assert c.post("/ai/chat", json={"question": "hi", "history": [{"role": "system", "content": "x"}]}).status_code == 422
    assert c.post("/ai/transcribe", json={"audio_base64": "***not base64***"}).status_code == 422
    assert c.post("/ai/chat", json={"question": "   "}).status_code == 422


def test_api_chat_success_and_provider_failure(monkeypatch):
    monkeypatch.setenv("GEMINI_API_KEY", FAKE_GEMINI)

    async def fake_ok(client, question, history, language_code, health_context):
        return {"answer": "A", "category": "Diet", "is_emergency": False, "action": None, "language_code": language_code}

    monkeypatch.setattr(ai, "chat_answer", fake_ok)
    r = api().post("/ai/chat", json={"question": "hi", "language_code": "hi-IN"})
    assert r.status_code == 200 and r.json()["answer"] == "A" and r.json()["language_code"] == "hi-IN"

    async def fake_fail(*args, **kwargs):
        raise ai.ProviderError("Gemini returned an error (500): boom")

    monkeypatch.setattr(ai, "chat_answer", fake_fail)
    r = api().post("/ai/chat", json={"question": "hi"})
    assert r.status_code == 502 and "boom" in r.json()["detail"]
    assert FAKE_GEMINI not in r.text


def test_api_transcribe_success(monkeypatch):
    monkeypatch.setenv("GEMINI_API_KEY", FAKE_GEMINI)

    async def fake(client, audio, mime_type):
        assert audio == b"hello" and mime_type == "audio/webm"
        return "text"

    monkeypatch.setattr(ai, "transcribe_audio", fake)
    r = api().post("/ai/transcribe", json={"audio_base64": base64.b64encode(b"hello").decode(), "mime_type": "audio/webm"})
    assert r.status_code == 200 and r.json() == {"text": "text"}
