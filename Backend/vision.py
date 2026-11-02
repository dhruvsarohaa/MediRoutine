"""
MediRoutine prescription reader (vision).

Reads a photo of a doctor's prescription (or a medicine box / strip) with two independent AI readers,
then reconciles them. API keys stay on the server.

  POST /ai/prescription -> structured prescription (see ReadResponse)

Pipeline
  1. Reader A: Gemini (image -> JSON).
  2. Reader B: Groq vision model (image -> JSON), independent of A.
  3. If both worked: Gemini sees the image plus both readings and produces the reconciled result.
  4. Deterministic checks: dose slots are parsed from the frequency text in code (OD, BD, TDS, 1-0-1, ...),
     and every medicine where the two readers disagreed on the name or strength is marked needs_check.
  If only one reader works the result is returned with a warning. Nothing is "guessed" silently:
  uncertain items carry needs_check=true and a reason, and the app makes the user review them.

This reads text only. It gives no medical advice and does not check interactions or doses.
"""

from __future__ import annotations

import asyncio
import base64
import difflib
import json
import logging
import os
import re
from typing import Any, Literal

import httpx
from fastapi import APIRouter, HTTPException
from pydantic import BaseModel, Field

from ai import ProviderError, _post, gemini_key, groq_key

log = logging.getLogger("mediroutine.vision")

# Models are tried in this order: the owner's account is often rate limited or "high demand" (503) on
# individual models, so each one is retried once and then the next one is used.
GEMINI_MODELS = [
    m.strip()
    for m in os.getenv(
        "VISION_GEMINI_MODELS", "gemini-3.5-flash,gemini-3.8-flash,gemini-3.6-flash,gemini-flash-latest"
    ).split(",")
    if m.strip()
]
GROQ_VISION_MODEL = os.getenv("VISION_GROQ_MODEL", "qwen/qwen3.8-27b")

FORMS = ["tablet", "capsule", "syrup", "injection", "drops", "inhaler", "other"]
TIMINGS = ["After food", "Before food", "With food", "Empty stomach", "Before sleep", "Anytime"]
SLOTS = ["morning", "afternoon", "evening", "night"]

SHARED_RULES = """You read photos of Indian medical prescriptions, including difficult doctor handwriting.
Read every part of the image carefully, zooming in mentally on each line. Rules:
- Copy what is written. Never invent, complete from guesswork, or correct a drug name to a different drug.
- If a word or number is hard to read, give your best reading, set needs_check to true and say why in check_reason.
  Never present a guess as certain. If something is completely unreadable write "[illegible]".
- Common abbreviations: Tab/T=tablet, Cap=capsule, Syp=syrup, Inj=injection, Drops/gtt=drops; OD=once daily,
  BD/BID=twice daily, TDS/TID=three times daily, QID=four times daily, HS=at bedtime, SOS/PRN=only when needed,
  pc=after food, ac=before food, x 5d / for 5 days = duration, 1-0-1 = morning-afternoon-night counts.
- Do not add advice, doses or warnings that are not written on the page.
- Output ONLY one JSON object, no other text."""

PRESCRIPTION_FIELDS = """{
  "is_prescription": true or false (false if the picture is not a prescription),
  "legibility": "clear" | "partly_unclear" | "poor",
  "doctor_name": string or "",
  "clinic": string or "",
  "date": string as written or "",
  "patient_name": string or "",
  "diagnosis": string or "",
  "vitals": string or "",
  "advice": string as written or "",
  "transcript": "every line of text on the page, top to bottom, one per line, exactly as written",
  "medicines": [
    {
      "name": "medicine name as written (brand or generic)",
      "dosage": "strength/amount as written, e.g. 500 mg, 5 ml, or empty",
      "form": one of tablet|capsule|syrup|injection|drops|inhaler|other,
      "timing": one of "After food"|"Before food"|"With food"|"Empty stomach"|"Before sleep"|"Anytime",
      "frequency_text": "frequency exactly as written, e.g. 1-0-1, OD, TDS, SOS",
      "slots": subset of ["morning","afternoon","evening","night"] the dose is taken in (empty if only when needed),
      "as_needed": true if SOS/PRN/when needed,
      "duration": "as written, e.g. 30 days, or empty",
      "notes": "anything else written about this medicine",
      "confidence": number 0 to 1 (how sure you are of the name and strength),
      "needs_check": true if any part is hard to read or uncertain,
      "check_reason": short reason or empty
    }
  ],
  "warnings": [short strings about anything the user should double-check]
}"""

BOX_FIELDS = """{
  "is_prescription": true if this is a medicine box, strip or bottle label (false otherwise),
  "legibility": "clear" | "partly_unclear" | "poor",
  "doctor_name": "", "clinic": "", "date": "", "patient_name": "", "diagnosis": "", "vitals": "", "advice": "",
  "transcript": "all text visible on the pack, one line per text line",
  "medicines": [ one object per distinct medicine on the pack with the same fields as a prescription medicine:
    name, dosage (strength), form, timing "Anytime", frequency_text "", slots [], as_needed false, duration "",
    notes (put manufacturer, batch number, expiry date, MRP here if visible), confidence, needs_check, check_reason ],
  "warnings": []
}"""


def read_prompt(mode: str) -> str:
    fields = BOX_FIELDS if mode == "medicine_box" else PRESCRIPTION_FIELDS
    task = (
        "Read this medicine box / strip / bottle label."
        if mode == "medicine_box"
        else "Read this doctor's prescription."
    )
    return f"{SHARED_RULES}\n\n{task} Return JSON with exactly this shape:\n{fields}"


def reconcile_prompt(mode: str, a: dict[str, Any], b: dict[str, Any]) -> str:
    return (
        f"{read_prompt(mode)}\n\nTwo independent readers already read this same image. "
        "Look at the image again yourself, line by line, and decide for each field which reading is right "
        "(or give a better one). Where the readers disagree and you cannot be sure from the image, "
        "set needs_check to true and mention both readings in check_reason. Do not drop a medicine that either "
        "reader found unless you can clearly see it is not on the page.\n\n"
        f"READER A (Gemini):\n{json.dumps(a, ensure_ascii=False)}\n\n"
        f"READER B (Groq):\n{json.dumps(b, ensure_ascii=False)}"
    )


# MARK: - Providers


def _loads(text: str) -> dict[str, Any]:
    text = text.strip()
    start, end = text.find("{"), text.rfind("}")
    if start == -1 or end <= start:
        raise ProviderError("The reader returned no JSON.")
    try:
        data = json.loads(text[start : end + 1])
    except ValueError as error:
        raise ProviderError("The reader returned invalid JSON.") from error
    if not isinstance(data, dict):
        raise ProviderError("The reader returned an unexpected shape.")
    return data


async def gemini_read(client: httpx.AsyncClient, image: bytes, mime: str, prompt: str, model: str) -> dict[str, Any]:
    key = gemini_key()
    if key is None:
        raise ProviderError("Gemini API key is missing.")
    payload = {
        "contents": [
            {
                "parts": [
                    {"text": prompt},
                    {"inline_data": {"mime_type": mime, "data": base64.b64encode(image).decode()}},
                ]
            }
        ],
        "generationConfig": {"temperature": 0, "maxOutputTokens": 8192, "responseMimeType": "application/json"},
    }
    data = await _post(
        client,
        "Gemini",
        f"https://generativelanguage.googleapis.com/v1beta/models/{model}:generateContent",
        headers={"x-goog-api-key": key, "Content-Type": "application/json"},
        json=payload,
        timeout=75,
    )
    try:
        parts = data["candidates"][0]["content"]["parts"]
        text = "".join(p.get("text", "") for p in parts)
    except (KeyError, IndexError, TypeError, AttributeError):
        text = ""
    if not text.strip():
        raise ProviderError("Gemini returned an empty response.")
    return _loads(text)


_RETRYABLE = ("(503)", "(429)", "(500)", "(502)", "(504)", "ReadTimeout", "Could not reach")


async def gemini_read_any(client: httpx.AsyncClient, image: bytes, mime: str, prompt: str) -> dict[str, Any]:
    """Try each configured Gemini model (one retry each) until one answers."""
    last: Exception | None = None
    for model in GEMINI_MODELS:
        for attempt in range(2):
            try:
                return await gemini_read(client, image, mime, prompt, model)
            except ProviderError as error:
                last = error
                log.warning("gemini %s attempt %d failed: %s", model, attempt + 1, error)
                if not any(tag in str(error) for tag in _RETRYABLE):
                    break  # not a capacity problem (bad key, 404...): go straight to the next model
                await asyncio.sleep(1.5)
    raise ProviderError(str(last) if last else "No Gemini model is configured.")


async def groq_read(client: httpx.AsyncClient, image: bytes, mime: str, prompt: str) -> dict[str, Any]:
    key = groq_key()
    if key is None:
        raise ProviderError("Groq API key is missing.")
    # Groq's free tier allows only ~1000 output tokens per minute, so the second reader answers with a
    # short list (names, strengths, frequencies); that is enough to spot disagreements with Gemini.
    compact = (
        prompt.split("Return JSON with exactly this shape:")[0]
        + "Return ONLY this compact JSON (no transcript, no other fields):\n"
        + '{"is_prescription": true, "doctor_name": "", "patient_name": "", "legibility": "clear", '
        + '"medicines": [{"name": "", "dosage": "", "form": "tablet", "frequency_text": "", '
        + '"confidence": 0.9, "needs_check": false}]}'
    )
    data = None
    for attempt in range(2):
        try:
            data = await _post(
                client,
                "Groq",
                "https://api.groq.com/openai/v1/chat/completions",
                headers={"Authorization": f"Bearer {key}"},
                json=_groq_body(compact, image, mime),
                timeout=90,
            )
            break
        except ProviderError as error:
            # The free tier allows very few output tokens per minute: wait once and retry.
            wait = re.search(r"try again in ([0-9.]+)s", str(error))
            if attempt == 0 and "(429)" in str(error) and wait and float(wait.group(1)) <= 30:
                await asyncio.sleep(float(wait.group(1)) + 1)
                continue
            raise
    try:
        text = str(data["choices"][0]["message"]["content"])
    except (KeyError, IndexError, TypeError):
        text = ""
    if not text.strip():
        raise ProviderError("Groq returned an empty response.")
    return _loads(text)


def _groq_body(prompt: str, image: bytes, mime: str) -> dict[str, Any]:
    return {
            "model": GROQ_VISION_MODEL,
            "temperature": 0,
            "reasoning_effort": "none",
            "max_tokens": 700,
            "messages": [
                {
                    "role": "user",
                    "content": [
                        {"type": "text", "text": prompt},
                        {"type": "image_url", "image_url": {"url": f"data:{mime};base64,{base64.b64encode(image).decode()}"}},
                    ],
                }
            ],
    }


# MARK: - Normalisation and deterministic checks

_DIGITS = re.compile(r"(?<![0-9½¼¾.])([0-9½¼¾]+(?:\.5)?)\s*-\s*([0-9½¼¾]+(?:\.5)?)\s*-\s*([0-9½¼¾]+(?:\.5)?)(?:\s*-\s*([0-9½¼¾]+(?:\.5)?))?(?![0-9½¼¾-])")


def slots_from_frequency(text: str) -> tuple[list[str], bool] | None:
    """(slots, as_needed) from frequency text, or None if the text is not a known pattern."""
    t = re.sub(r"[().,]", " ", text.lower()).strip()
    if not t:
        return None
    if re.search(r"\b(sos|prn|when needed|if needed|as needed)\b", t):
        return [], True
    m = _DIGITS.search(text.replace("–", "-").replace("—", "-"))
    if m:
        counts = [g for g in m.groups() if g is not None]
        order = ["morning", "afternoon", "night"] if len(counts) == 3 else ["morning", "afternoon", "evening", "night"]
        slots = [slot for slot, c in zip(order, counts) if c.strip() not in ("0", "")]
        return slots, False
    words = re.findall(r"[a-z]+", t)
    for w in words:
        if w in ("od", "qd", "daily") and "twice" not in t:
            return ["morning"], False
        if w in ("bd", "bid"):
            return ["morning", "night"], False
        if w in ("tds", "tid"):
            return ["morning", "afternoon", "night"], False
        if w == "qid":
            return ["morning", "afternoon", "evening", "night"], False
        if w == "hs":
            return ["night"], False
    if "twice" in t:
        return ["morning", "night"], False
    if "thrice" in t or "three times" in t:
        return ["morning", "afternoon", "night"], False
    return None


def _norm(s: Any) -> str:
    return re.sub(r"[^a-z0-9]+", "", str(s or "").lower())


def _same(a: Any, b: Any, threshold: float = 0.8) -> bool:
    x, y = _norm(a), _norm(b)
    if not x or not y:
        return x == y
    return difflib.SequenceMatcher(None, x, y).ratio() >= threshold


def _name_key(name: Any) -> str:
    """Drug name without a strength folded into it ("Dolo 650" -> "dolo")."""
    return _norm(re.sub(r"[0-9]+(?:\.[0-9]+)?\s*(?:mg|mcg|ml|gm|g|iu)?", "", str(name or ""), flags=re.I))


def _same_name(a: Any, b: Any, threshold: float) -> bool:
    return _same(_name_key(a) or a, _name_key(b) or b, threshold)


def _dose_same(a: str, b: str) -> bool:
    """Strengths match when their numbers match ("650" == "650 mg"); units alone are not a disagreement."""
    na, nb = re.findall(r"[0-9]+(?:\.[0-9]+)?", a), re.findall(r"[0-9]+(?:\.[0-9]+)?", b)
    return na == nb if na and nb else _norm(a) == _norm(b)


def clean_medicine(m: dict[str, Any]) -> dict[str, Any]:
    form = str(m.get("form", "")).lower()
    if form not in FORMS:
        form = "other"
    timing = m.get("timing")
    if timing not in TIMINGS:
        timing = "Anytime"
    slots = [s for s in (m.get("slots") or []) if s in SLOTS]
    as_needed = bool(m.get("as_needed"))
    freq = str(m.get("frequency_text") or "")
    parsed = slots_from_frequency(freq)
    if parsed is not None:  # the written frequency wins over the model's own slot guess
        slots, as_needed = parsed
    try:
        confidence = max(0.0, min(1.0, float(m.get("confidence", 0.5))))
    except (TypeError, ValueError):
        confidence = 0.5
    needs = bool(m.get("needs_check")) or confidence < 0.75
    reason = str(m.get("check_reason") or "")
    if freq and parsed is None and not as_needed:
        needs = True
        reason = (reason + " Frequency not understood; set the dose times yourself.").strip()
    if not str(m.get("name") or "").strip():
        needs = True
    return {
        "name": str(m.get("name") or "").strip() or "[illegible]",
        "dosage": str(m.get("dosage") or "").strip(),
        "form": form,
        "timing": timing,
        "frequency_text": freq,
        "slots": slots,
        "as_needed": as_needed,
        "duration": str(m.get("duration") or "").strip(),
        "notes": str(m.get("notes") or "").strip(),
        "confidence": confidence,
        "needs_check": needs,
        "check_reason": reason,
    }


def clean_reading(d: dict[str, Any]) -> dict[str, Any]:
    out = {k: str(d.get(k) or "").strip() for k in ("doctor_name", "clinic", "date", "patient_name", "diagnosis", "vitals", "advice", "transcript")}
    out["is_prescription"] = bool(d.get("is_prescription", True))
    legibility = d.get("legibility")
    out["legibility"] = legibility if legibility in ("clear", "partly_unclear", "poor") else "partly_unclear"
    out["medicines"] = [clean_medicine(m) for m in (d.get("medicines") or []) if isinstance(m, dict)]
    out["warnings"] = [str(w) for w in (d.get("warnings") or []) if str(w).strip()]
    return out


def apply_disagreements(final: dict[str, Any], a: dict[str, Any] | None, b: dict[str, Any] | None) -> None:
    """Mark medicines where the two independent readers disagree with each other or with the result."""
    if not a or not b:
        return
    for med in final["medicines"]:
        notes: list[str] = []
        for label, reading in (("Gemini", a), ("Groq", b)):
            match = next((x for x in reading["medicines"] if _same_name(x["name"], med["name"], 0.7)), None)
            if match is None:
                notes.append(f"{label} did not find this medicine")
                continue
            if not _same_name(match["name"], med["name"], 0.9):
                notes.append(f"{label} read the name as '{match['name']}'")
            if match["dosage"] and med["dosage"] and not _dose_same(match["dosage"], med["dosage"]):
                notes.append(f"{label} read the strength as '{match['dosage']}'")
        if notes:
            med["needs_check"] = True
            med["check_reason"] = (med["check_reason"] + " " + "; ".join(notes) + ".").strip()
    finals = final["medicines"]
    for label, reading in (("Gemini", a), ("Groq", b)):
        for x in reading["medicines"]:
            if not any(_same_name(x["name"], f["name"], 0.7) for f in finals):
                final["warnings"].append(f"{label} also read a medicine '{x['name']}' that is not in the final list. Check the picture.")


# MARK: - Orchestration


async def read_image(client: httpx.AsyncClient, image: bytes, mime: str, mode: str) -> dict[str, Any]:
    prompt = read_prompt(mode)
    results = {}
    errors: list[str] = []

    async def run(name: str, coro):
        try:
            results[name] = clean_reading(await coro)
        except ProviderError as error:
            errors.append(str(error))
            log.warning("vision reader %s failed: %s", name, error)

    await asyncio.gather(
        run("gemini", gemini_read_any(client, image, mime, prompt)) if gemini_key() else asyncio.sleep(0),
        run("groq", groq_read(client, image, mime, prompt)) if groq_key() else asyncio.sleep(0),
    )
    a, b = results.get("gemini"), results.get("groq")
    if a is None and b is None:
        raise ProviderError(errors[0] if errors else "No AI provider is configured.")

    warnings: list[str] = []
    if a and b and gemini_key():
        try:
            final = clean_reading(
                await gemini_read_any(client, image, mime, reconcile_prompt(mode, a, b))
            )
            method = "two readers + reconciliation"
        except ProviderError as error:
            log.warning("reconcile failed: %s", error)
            final, method = a, "gemini only (reconciliation failed)"
            warnings.append("The two readers could not be reconciled; showing Gemini's reading.")
    else:
        final = a or b
        method = "gemini only" if a else "groq only"
        warnings.append("Only one AI reader was available for this picture, so there was no second opinion.")
    apply_disagreements(final, a, b)
    final["warnings"] = list(dict.fromkeys(final["warnings"] + warnings))
    final["method"] = method
    return final


# MARK: - HTTP API

router = APIRouter(prefix="/ai", tags=["ai"])


class PrescriptionRequest(BaseModel):
    image_base64: str = Field(min_length=1, max_length=14_000_000)
    mime_type: Literal["image/jpeg", "image/png", "image/webp"] = "image/jpeg"
    mode: Literal["prescription", "medicine_box"] = "prescription"


class MedicineOut(BaseModel):
    name: str
    dosage: str
    form: str
    timing: str
    frequency_text: str
    slots: list[str]
    as_needed: bool
    duration: str
    notes: str
    confidence: float
    needs_check: bool
    check_reason: str


class PrescriptionResponse(BaseModel):
    is_prescription: bool
    legibility: str
    doctor_name: str
    clinic: str
    date: str
    patient_name: str
    diagnosis: str
    vitals: str
    advice: str
    transcript: str
    medicines: list[MedicineOut]
    warnings: list[str]
    method: str


@router.post("/prescription", response_model=PrescriptionResponse)
async def prescription(request: PrescriptionRequest) -> PrescriptionResponse:
    if not (gemini_key() or groq_key()):
        raise HTTPException(status_code=503, detail="No AI provider is configured on the server.")
    try:
        image = base64.b64decode(request.image_base64, validate=True)
    except ValueError as error:
        raise HTTPException(status_code=422, detail="image_base64 is not valid base64") from error
    if len(image) < 1000:
        raise HTTPException(status_code=422, detail="image is too small to read")
    try:
        async with httpx.AsyncClient() as client:
            result = await read_image(client, image, request.mime_type, request.mode)
    except ProviderError as error:
        raise HTTPException(status_code=502, detail=f"The reader is unavailable right now. {error}") from error
    return PrescriptionResponse(**result)
