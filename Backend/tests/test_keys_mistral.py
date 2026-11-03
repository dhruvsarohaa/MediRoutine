"""Several Gemini keys (rotation on quota) and Mistral as the third prescription reader. No network."""

from __future__ import annotations

import asyncio
import json
import os
import sys
import time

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


def route(gemini=None, groq=None, mistral=None):
    """Mock handler: each host answers with its reading, or an error response."""
    def handler(request: httpx.Request) -> httpx.Response:
        host = request.url.host
        if host == "api.groq.com":
            return groq_resp(groq) if isinstance(groq, dict) else (groq or httpx.Response(500, json={"error": {"message": "down"}}))
        if host == "api.mistral.ai":
            return mistral_resp(mistral) if isinstance(mistral, dict) else (mistral or httpx.Response(500, json={"error": {"message": "down"}}))
        g = gemini(request) if callable(gemini) else gemini
        return gemini_resp(g) if isinstance(g, dict) else (g or httpx.Response(500, json={"error": {"message": "down"}}))
    return handler


def test_a_key_out_of_quota_hands_over_and_is_skipped_next_time():
    used = []

    def gem(request):
        key = request.headers["x-goog-api-key"]
        used.append(key)
        if key == K1:
            return httpx.Response(429, json={"error": {"message": "quota exceeded"}})
        return reading(med("Metformin"))

    h = route(gem, reading(med("Metformin")), reading(med("Metformin")))
    r = read(h)
    assert used == [K1, K2]
    assert r["method"].startswith("two readers agree")
    used.clear()
    read(h)
    assert used == [K2]  # the empty key is tried last for a minute


def test_an_invalid_key_is_passed_over():
    used = []

    def gem(request):
        key = request.headers["x-goog-api-key"]
        used.append(key)
        if key in (K1, K2):
            return httpx.Response(400, json={"error": {"message": "API key not valid"}})
        return reading(med("A"))

    read(route(gem, reading(med("A")), reading(med("A"))))
    assert used == [K1, K2, K3]


def test_all_three_read_at_once_and_agreement_needs_no_extra_call():
    hosts = []
    inner = route(reading(med("Metformin")), reading(med("Metformin")), reading(med("Metformin")))

    def h(request):
        hosts.append(request.url.host)
        return inner(request)

    r = read(h)
    assert hosts.count("generativelanguage.googleapis.com") == 1  # no extra pass
    assert r["method"].startswith("two readers agree")


def test_two_of_three_settle_a_disagreement_without_an_extra_call():
    hosts = []

    def gem(request):
        hosts.append("gemini")
        return reading(med("Metformin"))

    r = read(route(gem, reading(med("Metformin", dosage="850 mg")), reading(med("Metformin"))))
    assert hosts == ["gemini"]  # no reconciliation pass
    assert r["method"] == "two readers agree (gemini + mistral)"
    m = r["medicines"][0]
    assert m["needs_check"] is False  # Gemini and Mistral agree on 500 mg
    assert "Groq read the strength as '850 mg'" in m["check_reason"]


def test_no_majority_is_marked_for_checking_without_an_extra_call():
    calls = []

    def gem(request):
        calls.append(1)
        return reading(med("Metformin"))

    r = read(route(gem, reading(med("Metformin", dosage="850 mg")), reading(med("Metformin", dosage="1000 mg"))))
    assert len(calls) == 1
    assert r["method"] == "3 readers disagree (marked for checking)"
    assert r["medicines"][0]["needs_check"] is True
    assert any("did not agree" in w for w in r["warnings"])


def test_a_medicine_only_the_other_two_found_is_reported():
    r = read(route(reading(med("Metformin")), reading(med("Metformin"), med("Aspirin", dosage="75 mg")), reading(med("Metformin"), med("Aspirin", dosage="75 mg"))))
    assert r["method"] == "3 readers disagree (marked for checking)"
    assert any("Aspirin" in w for w in r["warnings"])


def _slow_mistral(gemini, groq):
    """Mistral never answers: proves the scan does not wait for it beyond its deadline."""
    forever = asyncio.Event()

    async def h(request):
        if request.url.host == "api.mistral.ai":
            await forever.wait()
        return route(gemini, groq)(request)

    return h


def test_a_slow_mistral_never_delays_an_agreeing_scan(monkeypatch):
    monkeypatch.setattr(vision, "SECOND_OPINION_GRACE", 30.0)
    t = time.monotonic()
    r = read(_slow_mistral(reading(med("Metformin")), reading(med("Metformin"))))
    assert r["method"].startswith("two readers agree")
    assert time.monotonic() - t < 2


def test_the_tie_break_wait_is_capped(monkeypatch):
    monkeypatch.setattr(vision, "SECOND_OPINION_GRACE", 0.3)
    t = time.monotonic()
    r = read(_slow_mistral(reading(med("Metformin")), reading(med("Metformin", dosage="850 mg"))))
    assert time.monotonic() - t < 2
    assert r["method"] == "2 readers disagree (marked for checking)"
    assert r["medicines"][0]["needs_check"] is True


def test_mistral_payload_has_image_and_greedy_settings():
    seen = {}

    def h(request):
        if request.url.host == "api.mistral.ai":
            seen.update(json.loads(request.content))
            return mistral_resp(reading(med("A")))
        return route(reading(med("A")), reading(med("A")))(request)

    read(h)
    assert seen["top_p"] == 1 and seen["temperature"] == 0
    assert seen["messages"][0]["content"][1]["image_url"].startswith("data:image/jpeg;base64,")


def test_gemini_out_leaves_two_readers_that_agree():
    r = read(route(httpx.Response(429, json={"error": {"message": "quota exceeded"}}), reading(med("Metformin")), reading(med("Metformin"))))
    assert r["method"].startswith("two readers agree")
    assert r["medicines"][0]["name"] == "Metformin"


def test_only_mistral_left():
    r = read(route(None, None, reading(med("Metformin"))))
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
