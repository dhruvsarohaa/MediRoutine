"""Tests for vision.py (prescription reader). No network, fake keys, no real images."""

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

import ai as vision_ai  # noqa: E402
import vision  # noqa: E402

IMG = b"\xff\xd8\xff" + b"0" * 2000  # not a real photo: the providers are mocked


@pytest.fixture(autouse=True)
def env(monkeypatch):
    monkeypatch.setenv("GEMINI_API_KEY", "FAKE_GEMINI_KEY_FOR_TESTS")
    monkeypatch.setenv("GROQ_API_KEY", "FAKE_GROQ_KEY_FOR_TESTS")
    monkeypatch.delenv("GEMINI_API_KEYS", raising=False)
    monkeypatch.delenv("MISTRAL_API_KEY", raising=False)
    vision_ai._quota_until.clear()
    monkeypatch.setattr(vision, "GEMINI_MODELS", ["m1", "m2"])
    monkeypatch.setenv("CODEX_VISION", "false")  # the keyed readers, unless a test turns Codex on

    async def no_sleep(_):
        return None

    monkeypatch.setattr(vision.asyncio, "sleep", no_sleep)


def run(coro):
    return asyncio.run(coro)


def med(name, dosage="500 mg", freq="1-0-1", **kw):
    base = {"name": name, "dosage": dosage, "form": "tablet", "timing": "After food", "frequency_text": freq,
            "slots": [], "as_needed": False, "duration": "30 days", "notes": "", "confidence": 0.95,
            "needs_check": False, "check_reason": ""}
    base.update(kw)
    return base


def reading(*meds):
    return {"is_prescription": True, "legibility": "clear", "doctor_name": "Dr X", "clinic": "", "date": "",
            "patient_name": "P", "diagnosis": "", "vitals": "", "advice": "", "transcript": "t",
            "medicines": list(meds), "warnings": []}


def gemini_resp(d):
    return httpx.Response(200, json={"candidates": [{"content": {"parts": [{"text": json.dumps(d)}]}}]})


def groq_resp(d):
    return httpx.Response(200, json={"choices": [{"message": {"content": json.dumps(d)}}]})


# MARK: frequency parsing (deterministic)


@pytest.mark.parametrize(
    "text,expected",
    [
        ("OD", (["morning"], False)),
        ("od x 30d", (["morning"], False)),
        ("BD", (["morning", "night"], False)),
        ("BID", (["morning", "night"], False)),
        ("TDS", (["morning", "afternoon", "night"], False)),
        ("TID", (["morning", "afternoon", "night"], False)),
        ("QID", (["morning", "afternoon", "evening", "night"], False)),
        ("HS", (["night"], False)),
        ("1-0-1", (["morning", "night"], False)),
        ("1-0-1 pc x 30d", (["morning", "night"], False)),
        ("0-0-1", (["night"], False)),
        ("1-1-1", (["morning", "afternoon", "night"], False)),
        ("1-0-0-1", (["morning", "night"], False)),
        ("1-1-1-1", (["morning", "afternoon", "evening", "night"], False)),
        ("½-0-½", (["morning", "night"], False)),
        ("SOS", ([], True)),
        ("1-1-1 (SOS / When Needed)", ([], True)),
        ("twice daily", (["morning", "night"], False)),
    ],
)
def test_slots_from_frequency(text, expected):
    assert vision.slots_from_frequency(text) == expected


def test_unknown_or_empty_frequency_is_none():
    assert vision.slots_from_frequency("") is None
    assert vision.slots_from_frequency("as directed by doctor") is None


def test_written_frequency_beats_the_models_slot_guess_and_unknown_is_flagged():
    m = vision.clean_medicine(med("A", freq="TDS", slots=["morning"]))
    assert m["slots"] == ["morning", "afternoon", "night"]
    m = vision.clean_medicine(med("B", freq="as directed", slots=["morning"]))
    assert m["needs_check"] and "Frequency not understood" in m["check_reason"]


def test_clean_medicine_defaults_and_low_confidence():
    m = vision.clean_medicine({"name": "", "form": "ointment", "timing": "whenever", "confidence": "x"})
    assert m["name"] == "[illegible]" and m["form"] == "other" and m["timing"] == "Anytime"
    assert m["needs_check"] is True
    assert vision.clean_medicine(med("A", confidence=0.5))["needs_check"] is True
    assert vision.clean_medicine(med("A", confidence=0.9))["needs_check"] is False


# MARK: disagreements


def test_disagreements_mark_needs_check_with_both_readings():
    final = vision.clean_reading(reading(med("Metformin"), med("Telmisartan", "40 mg")))
    a = vision.clean_reading(reading(med("Metformin"), med("Telmisartan", "40 mg")))
    b = vision.clean_reading(reading(med("Metformin"), med("Telmisartin", "80 mg")))
    vision.apply_disagreements(final, a, b)
    assert final["medicines"][0]["needs_check"] is False
    t = final["medicines"][1]
    assert t["needs_check"] is True
    assert "Groq read the strength as '80 mg'" in t["check_reason"]


def test_unit_formatting_is_not_a_disagreement():
    final = vision.clean_reading(reading(med("Dolo", "650 mg")))
    other = vision.clean_reading(reading(med("Dolo 650", "650")))
    vision.apply_disagreements(final, other, other)
    assert final["medicines"][0]["needs_check"] is False


def test_medicine_found_by_only_one_reader_is_reported():
    final = vision.clean_reading(reading(med("Metformin")))
    a = vision.clean_reading(reading(med("Metformin")))
    b = vision.clean_reading(reading(med("Metformin"), med("Zincovit", "")))
    vision.apply_disagreements(final, a, b)
    assert any("Zincovit" in w for w in final["warnings"])


# MARK: orchestration


def test_two_readers_then_reconciliation():
    calls = []

    def handler(request: httpx.Request) -> httpx.Response:
        calls.append(request.url.host)
        if request.url.host == "api.groq.com":
            return groq_resp(reading(med("Metformin")))
        body = json.loads(request.content)
        prompt = body["contents"][0]["parts"][0]["text"]
        assert ("READER A" in prompt) == (calls.count("generativelanguage.googleapis.com") > 1 and "READER A" in prompt)
        return gemini_resp(reading(med("Metformin")))

    async def go():
        async with httpx.AsyncClient(transport=httpx.MockTransport(handler)) as c:
            return await vision.read_image(c, IMG, "image/jpeg", "prescription")

    r = run(go())
    # They agree, so there is no extra reconciliation pass (faster).
    assert r["method"].startswith("two readers agree")
    assert calls.count("generativelanguage.googleapis.com") == 1 and calls.count("api.groq.com") == 1
    assert r["medicines"][0]["slots"] == ["morning", "night"]


def test_disagreement_is_marked_without_an_extra_call():
    calls = []

    def handler(request: httpx.Request) -> httpx.Response:
        calls.append(request.url.host)
        if request.url.host == "api.groq.com":
            return groq_resp(reading(med("Metformin", dosage="850 mg")))
        return gemini_resp(reading(med("Metformin")))

    async def go():
        async with httpx.AsyncClient(transport=httpx.MockTransport(handler)) as c:
            return await vision.read_image(c, IMG, "image/jpeg", "prescription")

    r = run(go())
    assert r["method"] == "2 readers disagree (marked for checking)"
    assert calls.count("generativelanguage.googleapis.com") == 1  # fast: no second Gemini pass
    assert r["medicines"][0]["needs_check"] is True  # Groq read 850 mg


def test_gemini_model_fallback_on_503():
    seen = []

    def handler(request: httpx.Request) -> httpx.Response:
        if request.url.host == "api.groq.com":
            return httpx.Response(500, json={"error": {"message": "down"}})
        model = request.url.path.split("/models/")[1].split(":")[0]
        seen.append(model)
        if model == "m1":
            return httpx.Response(503, json={"error": {"message": "high demand"}})
        return gemini_resp(reading(med("Metformin")))

    async def go():
        async with httpx.AsyncClient(transport=httpx.MockTransport(handler)) as c:
            return await vision.read_image(c, IMG, "image/jpeg", "prescription")

    r = run(go())
    assert seen == ["m1", "m1", "m2"]  # m1 retried once, then m2 answers
    assert r["method"] == "gemini only"
    assert any("Only one AI reader" in w for w in r["warnings"])


def test_not_found_model_is_skipped_without_retry():
    seen = []

    def handler(request: httpx.Request) -> httpx.Response:
        if request.url.host == "api.groq.com":
            return httpx.Response(500, json={"error": {"message": "down"}})
        model = request.url.path.split("/models/")[1].split(":")[0]
        seen.append(model)
        if model == "m1":
            return httpx.Response(404, json={"error": {"message": "no longer available"}})
        return gemini_resp(reading(med("A")))

    async def go():
        async with httpx.AsyncClient(transport=httpx.MockTransport(handler)) as c:
            return await vision.read_image(c, IMG, "image/jpeg", "prescription")

    run(go())
    assert seen == ["m1", "m2"]


def test_groq_only_when_gemini_fails(monkeypatch):
    def handler(request: httpx.Request) -> httpx.Response:
        if request.url.host == "api.groq.com":
            return groq_resp(reading(med("Metformin", confidence=0.9)))
        return httpx.Response(503, json={"error": {"message": "high demand"}})

    async def go():
        async with httpx.AsyncClient(transport=httpx.MockTransport(handler)) as c:
            return await vision.read_image(c, IMG, "image/jpeg", "prescription")

    assert run(go())["method"] == "groq only"


def test_both_fail_raises():
    def handler(request: httpx.Request) -> httpx.Response:
        return httpx.Response(500, json={"error": {"message": "boom"}})

    async def go():
        async with httpx.AsyncClient(transport=httpx.MockTransport(handler)) as c:
            return await vision.read_image(c, IMG, "image/jpeg", "prescription")

    with pytest.raises(vision.ProviderError):
        run(go())


def test_invalid_json_from_a_reader_is_an_error_not_a_crash():
    with pytest.raises(vision.ProviderError):
        vision._loads("no json here")
    with pytest.raises(vision.ProviderError):
        vision._loads("{broken")
    assert vision._loads('text {"a": 1} more') == {"a": 1}


def test_box_mode_prompt_differs():
    assert "medicine box" in vision.read_prompt("medicine_box").lower()
    assert "doctor's prescription" in vision.read_prompt("prescription").lower()
    assert "never invent" in vision.read_prompt("prescription").lower()


# MARK: HTTP API


def api() -> TestClient:
    app = FastAPI()
    app.include_router(vision.router)
    return TestClient(app)


def test_api_validation_and_no_keys(monkeypatch):
    c = api()
    ok = base64.b64encode(IMG).decode()
    assert c.post("/ai/prescription", json={"image_base64": "***"}).status_code == 422
    assert c.post("/ai/prescription", json={"image_base64": base64.b64encode(b"tiny").decode()}).status_code == 422
    assert c.post("/ai/prescription", json={"image_base64": ok, "mime_type": "image/gif"}).status_code == 422
    assert c.post("/ai/prescription", json={"image_base64": ok, "mode": "x"}).status_code == 422
    monkeypatch.delenv("GEMINI_API_KEY")
    monkeypatch.delenv("GROQ_API_KEY")
    assert c.post("/ai/prescription", json={"image_base64": ok}).status_code == 503


def test_api_success_and_failure(monkeypatch):
    c = api()
    ok = base64.b64encode(IMG).decode()
    good = vision.clean_reading(reading(med("Metformin")))
    good["method"] = "x"

    async def fake(client, image, mime, mode):
        assert image == IMG and mime == "image/jpeg" and mode == "prescription"
        return good

    monkeypatch.setattr(vision, "read_image", fake)
    r = c.post("/ai/prescription", json={"image_base64": ok})
    assert r.status_code == 200 and r.json()["medicines"][0]["name"] == "Metformin"

    async def boom(*a, **k):
        raise vision.ProviderError("Gemini returned an error (503): busy")

    monkeypatch.setattr(vision, "read_image", boom)
    r = c.post("/ai/prescription", json={"image_base64": ok})
    assert r.status_code == 502 and "busy" in r.json()["detail"]
    assert "FAKE_" not in r.text


def test_gemini_reads_with_thinking_off_by_default():
    seen = {}

    def handler(request: httpx.Request) -> httpx.Response:
        if request.url.host == "api.groq.com":
            return groq_resp(reading(med("A")))
        seen.update(json.loads(request.content)["generationConfig"])
        return gemini_resp(reading(med("A")))

    async def go():
        async with httpx.AsyncClient(transport=httpx.MockTransport(handler)) as c:
            return await vision.read_image(c, IMG, "image/jpeg", "prescription")

    run(go())
    assert seen["thinkingConfig"] == {"thinkingBudget": 0}



# MARK: Codex as the reader


def codex_on(monkeypatch, reply):
    seen = []

    def fake(image, mime, prompt, timeout):
        seen.append((mime, prompt))
        if isinstance(reply, Exception):
            raise reply
        return reply

    monkeypatch.setattr(vision, "codex_vision_enabled", lambda: True)
    monkeypatch.setattr(vision, "codex_read_image", fake)
    return seen


def test_codex_reads_alone_when_enabled(monkeypatch):
    seen = codex_on(monkeypatch, "Here it is: " + json.dumps(reading(med("Metformin"), med("Telma 40", "40 mg", "OD"))))

    def no_network(request):
        raise AssertionError("the keyed readers must not run")

    async def go():
        async with httpx.AsyncClient(transport=httpx.MockTransport(no_network)) as c:
            return await vision.read_image(c, IMG, "image/png", "prescription")

    out = run(go())
    assert out["method"] == "codex"
    assert [m["name"] for m in out["medicines"]] == ["Metformin", "Telma 40"]
    assert out["medicines"][1]["slots"] == ["morning"]  # the written frequency is still parsed in code
    assert seen[0][0] == "image/png" and "difficult doctor handwriting" in seen[0][1]


def test_codex_failure_falls_back_to_the_keyed_readers(monkeypatch):
    codex_on(monkeypatch, vision.ProviderError("Codex CLI timed out after 75 s."))
    r = reading(med("Metformin"))

    def handler(request):
        return gemini_resp(r) if "generativelanguage" in str(request.url) else groq_resp(r)

    async def go():
        async with httpx.AsyncClient(transport=httpx.MockTransport(handler)) as c:
            return await vision.read_image(c, IMG, "image/jpeg", "prescription")

    out = run(go())
    assert out["method"] != "codex" and out["medicines"][0]["name"] == "Metformin"


def test_codex_reply_without_json_falls_back(monkeypatch):
    codex_on(monkeypatch, "I cannot read this.")
    r = reading(med("Metformin"))

    def handler(request):
        return gemini_resp(r) if "generativelanguage" in str(request.url) else groq_resp(r)

    async def go():
        async with httpx.AsyncClient(transport=httpx.MockTransport(handler)) as c:
            return await vision.read_image(c, IMG, "image/jpeg", "prescription")

    assert run(go())["method"] != "codex"
