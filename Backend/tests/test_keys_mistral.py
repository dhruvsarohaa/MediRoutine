"""Several Gemini keys (rotation on quota) and Mistral as the third prescription reader. No network."""

from __future__ import annotations

import asyncio
import json
import os
import sys

import httpx
import pytest

sys.path.insert(0, os.path.join(os.path.dirname(__file__), ".."))

import ai  # noqa: E402
import vision  # noqa: E402
from test_vision import IMG, gemini_resp, groq_resp, med, reading  # noqa: E402

K1, K2, K3 = "FAKE_KEY_ONE_FOR_TESTS", "FAKE_KEY_TWO_FOR_TESTS", "FAKE_KEY_THREE_FOR_TESTS"


@pytest.fixture(autouse=True)
def env(monkeypatch):
    monkeypatch.delenv("GEMINI_API_KEY", raising=False)
    monkeypatch.setenv("GEMINI_API_KEYS", f"{K1}, {K2},{K3},{K1}")
    monkeypatch.setenv("GROQ_API_KEY", "FAKE_GROQ_KEY_FOR_TESTS")
    monkeypatch.setenv("MISTRAL_API_KEY", "FAKE_MISTRAL_KEY_FOR_TESTS")
    monkeypatch.setattr(vision, "GEMINI_MODELS", ["m1"])
    monkeypatch.setattr(vision, "MISTRAL_MODELS", ["mm"])
    ai._quota_until.clear()

    async def no_sleep(_):
        return None

    monkeypatch.setattr(vision.asyncio, "sleep", no_sleep)


def run(coro):
    return asyncio.run(coro)


def mistral_resp(d):
    return httpx.Response(200, json={"choices": [{"message": {"content": json.dumps(d)}}]})


def read(handler):
    async def go():
        async with httpx.AsyncClient(transport=httpx.MockTransport(handler)) as c:
            return await vision.read_image(c, IMG, "image/jpeg", "prescription")

    return run(go())


def test_keys_are_collected_without_duplicates(monkeypatch):
    assert ai.gemini_keys() == [K1, K2, K3]
    monkeypatch.setenv("GEMINI_API_KEY", "FAKE_SINGLE_KEY_FOR_TESTS")
    assert ai.gemini_keys() == [K1, K2, K3, "FAKE_SINGLE_KEY_FOR_TESTS"]
    monkeypatch.setenv("GEMINI_API_KEYS", "YOUR_KEY_HERE, ,")
    assert ai.gemini_keys() == ["FAKE_SINGLE_KEY_FOR_TESTS"]


def test_a_key_out_of_quota_hands_over_and_is_skipped_next_time():
    used = []

    def handler(request: httpx.Request) -> httpx.Response:
        if request.url.host == "api.groq.com":
            return groq_resp(reading(med("Metformin")))
        key = request.headers["x-goog-api-key"]
        used.append(key)
        if key == K1:
            return httpx.Response(429, json={"error": {"message": "quota exceeded"}})
        return gemini_resp(reading(med("Metformin")))

    r = read(handler)
    assert used == [K1, K2]
    assert r["method"] == "two readers agree"
    used.clear()
    read(handler)
    assert used == [K2]  # the empty key is tried last for a minute


def test_an_invalid_key_is_passed_over():
    used = []

    def handler(request: httpx.Request) -> httpx.Response:
        if request.url.host == "api.groq.com":
            return groq_resp(reading(med("A")))
        key = request.headers["x-goog-api-key"]
        used.append(key)
        if key in (K1, K2):
            return httpx.Response(400, json={"error": {"message": "API key not valid"}})
        return gemini_resp(reading(med("A")))

    read(handler)
    assert used == [K1, K2, K3]


def test_mistral_is_not_asked_when_the_two_agree():
    hosts = []

    def handler(request: httpx.Request) -> httpx.Response:
        hosts.append(request.url.host)
        if request.url.host == "api.groq.com":
            return groq_resp(reading(med("Metformin")))
        return gemini_resp(reading(med("Metformin")))

    read(handler)
    assert "api.mistral.ai" not in hosts


def test_three_readers_majority_settles_a_disagreement():
    hosts = []

    def handler(request: httpx.Request) -> httpx.Response:
        hosts.append(request.url.host)
        if request.url.host == "api.groq.com":
            return groq_resp(reading(med("Metformin", dosage="850 mg")))
        if request.url.host == "api.mistral.ai":
            body = json.loads(request.content)
            assert body["messages"][0]["content"][1]["image_url"].startswith("data:image/jpeg;base64,")
            return mistral_resp(reading(med("Metformin")))
        prompt = json.loads(request.content)["contents"][0]["parts"][0]["text"]
        if "READER C (Mistral)" in prompt:
            assert "prefer them" in prompt
        return gemini_resp(reading(med("Metformin")))

    r = read(handler)
    assert r["method"] == "three readers + reconciliation"
    assert hosts.count("api.mistral.ai") == 1
    m = r["medicines"][0]
    assert m["needs_check"] is False  # Gemini and Mistral agree on 500 mg
    assert "Groq read the strength as '850 mg'" in m["check_reason"]


def test_mistral_steps_in_when_gemini_is_out_and_reconciles():
    def handler(request: httpx.Request) -> httpx.Response:
        if request.url.host == "api.groq.com":
            return groq_resp(reading(med("Metformin")))
        if request.url.host == "api.mistral.ai":
            return mistral_resp(reading(med("Metformin")))
        return httpx.Response(429, json={"error": {"message": "quota exceeded"}})

    r = read(handler)
    assert r["method"] == "two readers + reconciliation"
    assert r["medicines"][0]["name"] == "Metformin"


def test_only_mistral_left():
    def handler(request: httpx.Request) -> httpx.Response:
        if request.url.host == "api.mistral.ai":
            return mistral_resp(reading(med("Metformin")))
        return httpx.Response(500, json={"error": {"message": "down"}})

    r = read(handler)
    assert r["method"] == "mistral only"


def test_chat_uses_the_next_key_on_quota():
    used = []

    def handler(request: httpx.Request) -> httpx.Response:
        key = request.headers["x-goog-api-key"]
        used.append(key)
        if key == K1:
            return httpx.Response(429, json={"error": {"message": "quota exceeded"}})
        return httpx.Response(200, json={"candidates": [{"content": {"parts": [{"text": "hello"}]}}]})

    async def go():
        async with httpx.AsyncClient(transport=httpx.MockTransport(handler)) as c:
            return await ai.GeminiProvider()._generate(c, {"contents": []}, 10)

    assert run(go()) == "hello"
    assert used == [K1, K2]
