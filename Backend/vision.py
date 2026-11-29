"""
MediRoutine prescription reader (vision).

Reads a photo of a doctor's prescription (or a medicine box / strip) with two independent AI readers,
then reconciles them. API keys stay on the server.

  POST /ai/prescription -> structured prescription (see ReadResponse)

Pipeline (with the Codex CLI enabled, Codex reads the photo alone and the steps below are its fallback)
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
import io
import json
import logging
import os
import re
import time
from typing import Any, Literal

import httpx
from fastapi import APIRouter, HTTPException
from pydantic import BaseModel, Field

from agent import codex_read_image, codex_vision_enabled
from claude_cli import claude_read_image, claude_vision_enabled, setup_scans
from ai import ProviderError, _post, gemini_key, gemini_keys, groq_key, mistral_key, with_gemini_keys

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
GEMINI_THINKING_BUDGET = int(os.getenv("VISION_GEMINI_THINKING", "0"))
# Third reader, asked only when Gemini and Groq disagree or one of them fails. Verified on the owner's
# Mistral plan on 2026-11-03: both accept images; mistral-large-4 allows 50 requests/minute and
# ministral-14b 30 (mistral-medium and mistral-small are 0 on this plan).
MISTRAL_MODELS = [
    m.strip()
    for m in os.getenv("VISION_MISTRAL_MODELS", "mistral-large-4,ministral-14b-latest").split(",")
    if m.strip()
]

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


def reconcile_prompt(
    mode: str, a: dict[str, Any] | None, b: dict[str, Any] | None, c: dict[str, Any] | None = None
) -> str:
    readers = [(n, r) for n, r in (("A (Gemini)", a), ("B (Groq)", b), ("C (Mistral)", c)) if r]
    count = {2: "Two", 3: "Three"}.get(len(readers), "Independent")
    majority = (
        " When two of the three readers agree and the image does not clearly show otherwise, prefer them."
        if len(readers) == 3
        else ""
    )
    return (
        f"{read_prompt(mode)}\n\n{count} independent readers already read this same image. "
        "Look at the image again yourself, line by line, and decide for each field which reading is right "
        "(or give a better one). Where the readers disagree and you cannot be sure from the image, "
        "set needs_check to true and mention the readings in check_reason. Do not drop a medicine that any "
        f"reader found unless you can clearly see it is not on the page.{majority}\n\n"
        + "\n\n".join(f"READER {n}:\n{json.dumps(r, ensure_ascii=False)}" for n, r in readers)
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


async def gemini_read(
    client: httpx.AsyncClient, image: bytes, mime: str, prompt: str, model: str, key: str | None = None
) -> dict[str, Any]:
    key = key or gemini_key()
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
        "generationConfig": {
            "temperature": 0,
            "maxOutputTokens": 8192,
            "responseMimeType": "application/json",
            # Thinking off: measured 4.4-5.5 s instead of 13.9 s on the same page with the same result
            # (2026-11-03). Groq and Mistral still cross-check the reading.
            "thinkingConfig": {"thinkingBudget": GEMINI_THINKING_BUDGET},
        },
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
    """Try each configured Gemini model with every key (a key out of quota hands over to the next one
    at once); a busy model is retried once, then the next model is used."""
    last: Exception | None = None
    for model in GEMINI_MODELS:
        for attempt in range(2):
            try:
                return await with_gemini_keys(
                    model, lambda key: gemini_read(client, image, mime, prompt, model, key)
                )
            except ProviderError as error:
                last = error
                log.warning("gemini %s attempt %d failed: %s", model, attempt + 1, error)
                if "(429)" in str(error) or not any(tag in str(error) for tag in _RETRYABLE):
                    break  # every key is out of quota for this model, or not a capacity problem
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
            if attempt == 0 and "(429)" in str(error) and wait and float(wait.group(1)) <= 5:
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


def _mistral_body(model: str, prompt: str, image: bytes, mime: str) -> dict[str, Any]:
    return {
        "model": model,
        "temperature": 0,
        # mistral-large-4 refuses greedy sampling unless top_p is exactly 1 (live error 3054, 2026-11-03).
        "top_p": 1,
        "max_tokens": 4000,
        "response_format": {"type": "json_object"},
        "messages": [
            {
                "role": "user",
                "content": [
                    {"type": "text", "text": prompt},
                    {"type": "image_url", "image_url": f"data:{mime};base64,{base64.b64encode(image).decode()}"},
                ],
            }
        ],
    }


async def mistral_read(client: httpx.AsyncClient, image: bytes, mime: str, prompt: str) -> dict[str, Any]:
    """The third reader (Mistral chat with an image, JSON answer); tries each Mistral model in turn.
    The free tier allows about one request per second, so a rate limit is waited out once."""
    key = mistral_key()
    if key is None:
        raise ProviderError("Mistral API key is missing.")
    last: Exception | None = None
    for model in MISTRAL_MODELS:
        data = None
        for attempt in range(2):
            try:
                data = await _post(
                    client,
                    "Mistral",
                    "https://api.mistral.ai/v1/chat/completions",
                    headers={"Authorization": f"Bearer {key}"},
                    json=_mistral_body(model, prompt, image, mime),
                    timeout=90,
                )
                break
            except ProviderError as error:
                last = error
                log.warning("mistral %s attempt %d failed: %s", model, attempt + 1, error)
                if attempt == 0 and "(429)" in str(error):
                    await asyncio.sleep(2)
                    continue
                break
        if data is None:
            continue
        try:
            content = data["choices"][0]["message"]["content"]
        except (KeyError, IndexError, TypeError):
            content = ""
        if isinstance(content, list):  # content chunks
            content = "".join(str(c.get("text", "")) for c in content if isinstance(c, dict))
        if str(content).strip():
            return _loads(str(content))
        last = ProviderError("Mistral returned an empty response.")
    raise last or ProviderError("No Mistral model is configured.")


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


def _agrees(reading: dict[str, Any], med: dict[str, Any]) -> tuple[bool, str | None]:
    """Whether one reader read [med] the same way (name and strength); otherwise what it read."""
    match = next((x for x in reading["medicines"] if _same_name(x["name"], med["name"], 0.7)), None)
    if match is None:
        return False, "did not find this medicine"
    if not _same_name(match["name"], med["name"], 0.9):
        return False, f"read the name as '{match['name']}'"
    if match["dosage"] and med["dosage"] and not _dose_same(match["dosage"], med["dosage"]):
        return False, f"read the strength as '{match['dosage']}'"
    return True, None


def readings_disagree(a: dict[str, Any], b: dict[str, Any]) -> bool:
    """True when the two readers found different medicines, names or strengths."""
    if len(a["medicines"]) != len(b["medicines"]):
        return True
    return any(not _agrees(b, m)[0] for m in a["medicines"]) or any(not _agrees(a, m)[0] for m in b["medicines"])


def apply_disagreements(
    final: dict[str, Any],
    a: dict[str, Any] | None,
    b: dict[str, Any] | None,
    c: dict[str, Any] | None = None,
) -> None:
    """Mark medicines the independent readers do not agree on. With two readers any disagreement is
    marked; with three, a medicine that at least two readers read the same way is accepted (the other
    reading is still noted)."""
    readers = [(n, r) for n, r in (("Gemini", a), ("Groq", b), ("Mistral", c)) if r]
    if len(readers) < 2:
        return
    for med in final["medicines"]:
        notes: list[str] = []
        agree = 0
        for label, reading in readers:
            ok, note = _agrees(reading, med)
            if ok:
                agree += 1
            else:
                notes.append(f"{label} {note}")
        if not notes:
            continue
        settled = len(readers) == 3 and agree >= 2
        if not settled:
            med["needs_check"] = True
        med["check_reason"] = (med["check_reason"] + " " + "; ".join(notes) + ".").strip()
    finals = final["medicines"]
    for label, reading in readers:
        for x in reading["medicines"]:
            if not any(_same_name(x["name"], f["name"], 0.7) for f in finals):
                final["warnings"].append(f"{label} also read a medicine '{x['name']}' that is not in the final list. Check the picture.")


# MARK: - Orchestration


def majority_merge(
    a: dict[str, Any] | None, b: dict[str, Any] | None, c: dict[str, Any] | None
) -> dict[str, Any] | None:
    """With three readings: Gemini's (or Mistral's) reading when at least two readers agree on every
    medicine it lists and no medicine found by the other two is missing from it. None when some
    medicine has no majority, so an extra look at the image is needed."""
    readers = [r for r in (a, b, c) if r]
    if len(readers) < 3:
        return None
    base = a or c  # Groq's compact reading has no transcript or details
    if base is None:
        return None
    for med in base["medicines"]:
        if sum(1 for r in readers if _agrees(r, med)[0]) < 2:
            return None
    others = [r for r in readers if r is not base]
    for x in others[0]["medicines"]:
        if _agrees(others[1], x)[0] and not _agrees(base, x)[0]:
            return None  # the other two both found a medicine the base reading lacks
    return {**base, "medicines": [dict(m) for m in base["medicines"]], "warnings": list(base["warnings"])}


# How long one scan may wait (seconds), measured live on 2026-11-03: Gemini answers in about 7-9 s,
# Groq in 1-2 s (much longer when its per-minute limit is hit), Mistral in 17-29 s.
PRIMARY_DEADLINE = float(os.getenv("VISION_PRIMARY_DEADLINE", "40"))  # the main (Gemini) reading
SECOND_OPINION_GRACE = float(os.getenv("VISION_SECOND_OPINION_GRACE", "3"))  # extra wait after it
ALONE_DEADLINE = float(os.getenv("VISION_ALONE_DEADLINE", "30"))  # Gemini unavailable


# The Codex CLI on the server machine (the owner's ChatGPT login, newer vision models) reads alone when it
# is enabled: it handles difficult handwriting better than the keyed readers, which often disagreed on it.
CODEX_VISION_TIMEOUT = float(os.getenv("CODEX_VISION_TIMEOUT", "70"))  # + the keyed fallback stays under the app's 150 s


async def codex_read(image: bytes, mime: str, mode: str) -> dict[str, Any]:
    started = time.monotonic()
    final = clean_reading(_loads(await asyncio.to_thread(codex_read_image, image, mime, read_prompt(mode), CODEX_VISION_TIMEOUT)))
    final["method"] = "codex"
    log.info("prescription read in %.1fs (codex)", time.monotonic() - started)
    return final


# The Claude CLI reads with two processes at once (the medicines, and the transcript) in a compact line
# format: the reply length is what takes the time (2026-11-04, warm Sonnet: 8.6 s as JSON with the
# transcript, 5.7 s as lines without it), and the transcript then costs no extra wait.
CLAUDE_READ_RULES = """You read photos of Indian medical prescriptions and medicine packs, including difficult doctor handwriting.
Read like an experienced Indian pharmacist: first make out the letters, then name the medicine sold in India that
they spell, using the rest of the prescription (the form, a dose in ml, the other medicines, the complaint) to decide.
For example 'Augmentn 625' is Augmentin 625, 'Azithrl' is Azithral, 'Pan 4o' is Pan 40. Write the brand as it is
sold, and what the handwriting literally shows in the "as written" field.
Never add what is not written: the strength field holds the strength or dose written (650 mg, 3 ml, 1 tab), else
the brand's strength only if it has just one. A dose in ml is a syrup, often for a child: never assume an adult
tablet strength.
Several medicines can share one line (for example 'Dolo / Meftal-Spas SOS'): give each its own MED line.
Confidence is your honest chance that you named the right medicine and read what is written for it correctly: 0.9
or more when the letters and the rest of the prescription point to one real brand, lower when two brands could
fit or a written number is unclear. Something the doctor did not write does not lower it: leave that field empty.
When below 0.9, give the reason (at most 10 words) in the last field and name the other brand
that could fit; leave it empty otherwise. Completely unreadable: [illegible]. Abbreviations: Tab=tablet, Cap=capsule, Syp=syrup, Inj=injection, gtt=drops;
OD, BD, TDS, QID, HS, SOS and 1-0-1 are frequencies; pc=After food, ac=Before food, HS=Before sleep.
Output only the requested lines, no markdown, no other text."""

CLAUDE_TEXT_RULES = """You transcribe photos of medical prescriptions and medicine packs. Copy every line of text exactly as
written, top to bottom, one per line, including printed headers. Write [illegible] for an unreadable word.
Output only the lines, no markdown, no other text."""

_CLAUDE_MED_LINE = """MED: medicine | as written | strength | form | timing | frequency as written | duration | notes | confidence 0-1 | reason to check
(one MED line per medicine; notes at most 6 words, only what the doctor wrote for it; form: tablet/capsule/syrup/injection/drops/inhaler/other; timing: After food/Before food/
With food/Empty stomach/Before sleep/Anytime)"""


def claude_read_task(mode: str) -> str:
    if mode == "medicine_box":
        return f"""Read this medicine box / strip / bottle label. Reply with exactly these lines:
RX: yes or no (no if this is not a medicine pack)
LEGIBILITY: clear or partly_unclear or poor
{_CLAUDE_MED_LINE}
Put manufacturer, batch, expiry date and MRP in notes; timing Anytime; leave frequency and duration empty."""
    return f"""Read this doctor's prescription. Reply with exactly these lines (leave a field empty if it is absent):
RX: yes or no (no if the picture is not a prescription)
LEGIBILITY: clear or partly_unclear or poor
DOCTOR: name | clinic | date
PATIENT: name | diagnosis or complaint | vitals
ADVICE: advice as written
{_CLAUDE_MED_LINE}"""


CLAUDE_TEXT_TASK = "Write every line of text in this photo."
CLAUDE_VISION_TIMEOUT = float(os.getenv("CLAUDE_VISION_TIMEOUT", "45"))
setup_scans(CLAUDE_READ_RULES, CLAUDE_TEXT_RULES)


def _letters(text: str) -> str:
    return "".join(c for c in text.lower() if c.isalnum())


def parse_claude_reading(text: str, transcript: str) -> dict[str, Any]:
    """The compact lines as the same dict the other readers return (before clean_reading)."""
    out: dict[str, Any] = {"medicines": [], "warnings": [], "transcript": transcript.strip()}
    seen_any = False
    for raw in text.splitlines():
        line = raw.strip().lstrip("-* ").strip()
        tag, _, rest = line.partition(":")
        tag = tag.strip().upper()
        fields = [f.strip() for f in rest.split("|")]
        if tag == "RX":
            out["is_prescription"] = not rest.strip().lower().startswith("no")
        elif tag == "LEGIBILITY":
            out["legibility"] = rest.strip().lower()
        elif tag == "DOCTOR":
            out["doctor_name"], out["clinic"], out["date"] = (fields + ["", "", ""])[:3]
        elif tag == "PATIENT":
            out["patient_name"], out["diagnosis"], out["vitals"] = (fields + ["", "", ""])[:3]
        elif tag == "ADVICE":
            out["advice"] = rest.strip()
        elif tag == "MED":
            name, written, dosage, form, timing, freq, duration, notes, confidence, reason = (fields + [""] * 10)[:10]
            if written and _letters(written) != _letters(name):  # the brand differs from the letters: show both
                notes = f"Written: {written}" + (f"; {notes}" if notes else "")
            try:
                sure = float(confidence)
            except ValueError:
                sure = 0.5
            out["medicines"].append({
                "name": name, "dosage": dosage, "form": form.lower(), "timing": timing, "frequency_text": freq,
                "slots": [], "as_needed": False, "duration": duration, "notes": notes, "confidence": sure,
                "needs_check": bool(reason), "check_reason": reason,
            })  # fmt: skip
        else:
            continue
        seen_any = True
    if not seen_any:
        raise ProviderError("The Claude reader returned no readable lines.")
    return out


def _closest(meds: list[dict[str, Any]], name: str) -> tuple[dict[str, Any] | None, float]:
    """The medicine whose name is most like [name], and how alike they are (0-1)."""
    key = _name_key(name) or _norm(name)
    scored = [(m, difflib.SequenceMatcher(None, key, _name_key(m["name"]) or _norm(m["name"])).ratio()) for m in meds]
    return max(scored, key=lambda x: x[1], default=(None, 0.0))


def apply_second_reading(final: dict[str, Any], second: dict[str, Any]) -> None:
    """The second reader read the photo on its own. Where it read the same medicine and dose, half of the
    remaining doubt goes (two different models rarely make the same misreading); where it read something
    else, that is noted and the medicine stays to be checked. A medicine only it found becomes a warning."""
    paired: list[int] = []
    for med in final["medicines"]:
        other, alike = _closest([m for m in second["medicines"] if id(m) not in paired], med["name"])
        if other is not None and alike >= 0.6:
            paired.append(id(other))
        if other is not None and alike >= 0.9 and (not other["dosage"] or not med["dosage"] or _dose_same(other["dosage"], med["dosage"])):
            sure = max(med["confidence"], other["confidence"])
            med["confidence"] = round(sure + (1 - sure) / 2, 2)
            med["needs_check"] = med["confidence"] < 0.9
            continue
        med["needs_check"] = True
        if other is None or alike < 0.6:
            note = "did not find this medicine"
        elif alike < 0.9:
            note = f"read the name as '{other['name']}'"
        else:
            note = f"read the strength as '{other['dosage']}'"
        med["check_reason"] = f"{med['check_reason']} Second reader {note}.".strip()
    for other in second["medicines"]:
        if id(other) not in paired:
            final["warnings"].append(f"The second reader also read a medicine '{other['name']}'. Check that none is missing.")


def _ink_blobs(ink: list[list[bool]], w: int, h: int) -> list[tuple[int, list[int], bool]]:
    """Groups of touching ink pixels: (pixel count, [left, top, right, bottom], touches the photo's edge)."""
    seen = [[False] * w for _ in range(h)]
    out = []
    for sy in range(h):
        for sx in range(w):
            if not ink[sy][sx] or seen[sy][sx]:
                continue
            stack, count, edge, box = [(sx, sy)], 0, False, [sx, sy, sx, sy]
            seen[sy][sx] = True
            while stack:
                x, y = stack.pop()
                count += 1
                box = [min(box[0], x), min(box[1], y), max(box[2], x), max(box[3], y)]
                edge = edge or x in (0, w - 1) or y in (0, h - 1)
                for nx, ny in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
                    if 0 <= nx < w and 0 <= ny < h and ink[ny][nx] and not seen[ny][nx]:
                        seen[ny][nx] = True
                        stack.append((nx, ny))
            out.append((count, box, edge))
    return out


def _box_gap(a: list[int], b: list[int]) -> int:
    return max(max(0, max(a[0], b[0]) - min(a[2], b[2])), max(0, max(a[1], b[1]) - min(a[3], b[3])))


def crop_to_writing(image: bytes, long_side: int = 1400) -> bytes | None:
    """The part of the photo with the writing, enlarged, as JPEG; None when cropping would not help.
    On a hard handwritten prescription (2026-11-04) the letters came out twice as big, Sonnet then read a
    name it had misread, and Opus answered 1-2 s sooner (the empty paper is not sent)."""
    from PIL import Image, ImageChops, ImageFilter, ImageOps

    try:
        photo = ImageOps.exif_transpose(Image.open(io.BytesIO(image))).convert("RGB")
    except Exception:  # not a picture PIL can open: send it as it is
        return None
    gray = ImageOps.grayscale(photo)
    step = max(1, max(gray.size) // 320)  # found on a ~320 px copy
    small = gray.resize((max(1, gray.width // step), max(1, gray.height // step)))
    # Ink is darker than the paper around it; thickened so a word's strokes join up.
    dark = ImageChops.subtract(small.filter(ImageFilter.GaussianBlur(12)), small).filter(ImageFilter.MaxFilter(5))
    w, h = small.size
    pixels = dark.load()
    ink = [[pixels[x, y] > 22 for x in range(w)] for y in range(h)]
    # Blobs touching the photo's edge (keyboard, table, a hand's shadow) are not writing. Blobs lying close
    # together form groups; groups much smaller than the biggest (specks, a shadow piece) are dropped.
    blobs = [(n, box) for n, box, edge in _ink_blobs(ink, w, h) if not edge and n >= 3]
    near = max(4, max(w, h) // 10)
    groups: list[list[tuple[int, list[int]]]] = []
    for blob in sorted(blobs, key=lambda b: (b[1][1], b[1][0])):
        joined = [g for g in groups if any(_box_gap(blob[1], other[1]) <= near for other in g)]
        groups = [g for g in groups if all(g is not j for j in joined)] + [[blob] + [b for g in joined for b in g]]
    if not groups:
        return None
    biggest = max(sum(n for n, _ in g) for g in groups)
    kept = [box for g in groups if sum(n for n, _ in g) >= 0.15 * biggest for _, box in g]
    pad = max(2, max(w, h) // 30)
    left, top = max(0, min(b[0] for b in kept) - pad) * step, max(0, min(b[1] for b in kept) - pad) * step
    right = min(w, max(b[2] for b in kept) + pad + 1) * step
    bottom = min(h, max(b[3] for b in kept) + pad + 1) * step
    if (right - left) * (bottom - top) > 0.8 * photo.width * photo.height:
        return None
    part = photo.crop((left, top, right, bottom))
    scale = min(2.5, long_side / max(part.size))
    if scale > 1:
        part = part.resize((round(part.width * scale), round(part.height * scale)), Image.Resampling.LANCZOS)
    out = io.BytesIO()
    ImageOps.autocontrast(part, cutoff=1).save(out, "JPEG", quality=90)
    return out.getvalue()


async def claude_read(image: bytes, mime: str, mode: str) -> dict[str, Any]:
    started = time.monotonic()
    crop = await asyncio.to_thread(crop_to_writing, image) if mode == "prescription" else None
    read, second, transcript = await asyncio.to_thread(
        claude_read_image, crop or image, "image/jpeg" if crop else mime, claude_read_task(mode), CLAUDE_TEXT_TASK,
        CLAUDE_VISION_TIMEOUT, (image, mime) if crop else None,
    )  # fmt: skip
    final = clean_reading(parse_claude_reading(read, transcript))
    if second:
        try:
            apply_second_reading(final, clean_reading(parse_claude_reading(second, "")))
        except ProviderError as error:
            log.warning("Claude second reading unusable (the first reading is used alone): %s", error)
    final["method"] = "claude"
    log.info("prescription read in %.1fs (claude%s)", time.monotonic() - started, ", cropped" if crop else "")
    return final


async def read_image(client: httpx.AsyncClient, image: bytes, mime: str, mode: str) -> dict[str, Any]:
    """The Claude CLI alone when enabled (see claude_read), else Codex alone (codex_read); if the CLI
    readers fail, the keyed readers below.

    Gemini, Groq and Mistral read at the same time. Gemini's detailed reading leads; the first other
    reader that agrees with it is the second opinion, so a slow or rate-limited reader never holds the
    scan up. When they disagree, the third reading (if it arrives in time) settles it by majority;
    anything still unsure is marked for the user to check. No extra re-read pass."""
    if claude_vision_enabled():
        try:
            return await claude_read(image, mime, mode)
        except ProviderError as error:
            log.warning("Claude reader failed, trying the next reader: %s", error)
    if codex_vision_enabled():
        try:
            return await codex_read(image, mime, mode)
        except ProviderError as error:
            log.warning("Codex reader failed, using the keyed readers: %s", error)
    prompt = read_prompt(mode)
    results = {}
    errors: list[str] = []
    started = time.monotonic()

    async def run(name: str, coro):
        t0 = time.monotonic()
        try:
            results[name] = clean_reading(await coro)
            log.info("vision reader %s answered in %.1fs", name, time.monotonic() - t0)
        except ProviderError as error:
            errors.append(str(error))
            log.warning("vision reader %s failed after %.1fs: %s", name, time.monotonic() - t0, error)

    tasks: dict[str, asyncio.Task] = {}
    if gemini_keys():
        tasks["gemini"] = asyncio.create_task(run("gemini", gemini_read_any(client, image, mime, prompt)))
    if groq_key():
        tasks["groq"] = asyncio.create_task(run("groq", groq_read(client, image, mime, prompt)))
    if mistral_key():
        tasks["mistral"] = asyncio.create_task(run("mistral", mistral_read(client, image, mime, prompt)))

    def agreeing_pair() -> tuple[str, str] | None:
        names = [n for n in ("gemini", "mistral", "groq") if n in results]
        for i, x in enumerate(names):
            for y in names[i + 1 :]:
                if not readings_disagree(results[x], results[y]):
                    return x, y
        return None

    try:
        # 1. Wait for the main reading (others keep running meanwhile).
        if "gemini" in tasks:
            await asyncio.wait([tasks["gemini"]], timeout=PRIMARY_DEADLINE)
        lead_ok = "gemini" in results
        # 2. Then only a short wait for a second opinion, stopping at the first one that agrees.
        until = time.monotonic() + (SECOND_OPINION_GRACE if lead_ok else ALONE_DEADLINE)
        while agreeing_pair() is None:
            others = [t for n, t in tasks.items() if n != "gemini" and not t.done()]
            left = until - time.monotonic()
            if not others or left <= 0:
                break
            await asyncio.wait(others, timeout=left, return_when=asyncio.FIRST_COMPLETED)
    finally:
        pending = [t for t in tasks.values() if not t.done()]
        for t in pending:
            t.cancel()
        if pending:
            await asyncio.gather(*pending, return_exceptions=True)

    pair = agreeing_pair()
    a, b, c = results.get("gemini"), results.get("groq"), results.get("mistral")
    readers = [r for r in (a, b, c) if r]
    if not readers:
        raise ProviderError(errors[0] if errors else "No AI reader answered in time. Please try again.")

    warnings: list[str] = []
    final = None
    if pair is not None and "gemini" in pair:
        # The usual case: Gemini's detailed reading, confirmed by a second reader.
        final, method = a, f"two readers agree ({' + '.join(pair)})"
    elif len(readers) == 3:
        final = majority_merge(a, b, c)
        method = "three readers, majority"
    elif pair is not None:
        # Gemini unavailable: the two other readers agree.
        final = c or b
        method = f"two readers agree ({' + '.join(pair)})"
    if final is None and len(readers) >= 2:
        final = a or c or b
        method = f"{len(readers)} readers disagree (marked for checking)"
        warnings.append("The AI readers did not agree on everything. Check the marked medicines against the paper.")
    if final is None:
        final = readers[0]
        method = "gemini only" if a else ("groq only" if b else "mistral only")
        warnings.append("Only one AI reader answered in time, so there was no second opinion. Check the medicines.")
    apply_disagreements(final, a, b, c)
    final["warnings"] = list(dict.fromkeys(final["warnings"] + warnings))
    final["method"] = method
    log.info("prescription read in %.1fs (%s)", time.monotonic() - started, method)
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
    if not (claude_vision_enabled() or codex_vision_enabled() or gemini_keys() or groq_key() or mistral_key()):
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
