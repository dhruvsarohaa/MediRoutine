"""
MediRoutine voice-assistant AI proxy.

A direct port of the iOS app's GroqService, GeminiService, VoicePrompt, AssistantReply.parse and
EmergencyDetector (MediRoutine/Services/VoiceAssistant*.swift), so API keys stay on the server and
never ship inside the Flutter app. No prompt or safety-rule changes.

Endpoints (mounted by server.py)
  POST /ai/chat        -> {answer, category, is_emergency, action, language_code}
  POST /ai/transcribe  -> {text}       (audio sent as base64 JSON, so no extra multipart dependency)

Providers
  Groq first (only if GROQ_API_KEY is set), Gemini as the fallback (GEMINI_API_KEY). With no Groq key the
  server works Gemini-only, like the Swift fallback in VoiceAssistantEngine.swift:166-199.
"""

from __future__ import annotations

import base64
import json
import logging
import os
import time
from typing import Any, Literal

import httpx
from fastapi import APIRouter, HTTPException
from pydantic import BaseModel, Field

log = logging.getLogger("mediroutine.ai")

# Language codes of the app's AppLanguage enum (AppLanguage.code), same order as the app.
LANGUAGE_CODES = ["en-IN", "hi-IN", "ta-IN", "te-IN", "bn-IN", "mr-IN", "gu-IN", "kn-IN", "ml-IN", "pa-IN"]

CATEGORIES = [
    "Drug Interaction",
    "Missed Dose",
    "Diet",
    "Side Effects",
    "Cost Saving",
    "Insurance",
    "General Health",
    "Emergency",
]

MAX_HISTORY_TURNS = 8


def groq_key() -> str | None:
    return _clean_key(os.getenv("GROQ_API_KEY"))


def gemini_keys() -> list[str]:
    """Every configured Gemini key: GEMINI_API_KEYS (comma separated, one per team member's own
    project, so each has its own quota) and GEMINI_API_KEY, without duplicates."""
    keys: list[str] = []
    for raw in [*os.getenv("GEMINI_API_KEYS", "").split(","), os.getenv("GEMINI_API_KEY") or ""]:
        key = _clean_key(raw)
        if key and key not in keys:
            keys.append(key)
    return keys


def gemini_key() -> str | None:
    keys = gemini_keys()
    return keys[0] if keys else None


def mistral_key() -> str | None:
    return _clean_key(os.getenv("MISTRAL_API_KEY"))


# A key whose quota ran out (429) for a model is tried last for 10 minutes (free quotas are mostly
# daily), so the next key answers at once instead of every request waiting for the empty one to fail.
QUOTA_COOLDOWN_SECONDS = 600.0
_quota_until: dict[tuple[int, str], float] = {}


def _key_id(key: str) -> int:
    return hash(key)  # never store or log the key itself


def gemini_keys_for(model: str) -> list[str]:
    now = time.monotonic()
    keys = gemini_keys()
    fresh = [k for k in keys if _quota_until.get((_key_id(k), model), 0) <= now]
    return fresh + [k for k in keys if k not in fresh]


def mark_quota_exhausted(key: str, model: str) -> None:
    _quota_until[(_key_id(key), model)] = time.monotonic() + QUOTA_COOLDOWN_SECONDS


def _key_problem(error: Exception) -> bool:
    """Errors that belong to one key (quota, invalid, not allowed): another key may still work."""
    text = str(error)
    return "(429)" in text or "(401)" in text or "(403)" in text or ("(400)" in text and "key" in text.lower())


async def with_gemini_keys(model: str, call):
    """Runs `call(key)` with each Gemini key in turn until one is not out of quota or invalid."""
    last: Exception | None = None
    for key in gemini_keys_for(model):
        try:
            return await call(key)
        except ProviderError as error:
            last = error
            if not _key_problem(error):
                raise
            if "(429)" in str(error):
                mark_quota_exhausted(key, model)
            log.warning("gemini %s: one key failed (%s), trying the next key", model, str(error)[:80])
    raise last or ProviderError("Gemini API key is missing.")


def _clean_key(value: str | None) -> str | None:
    """None for missing, empty or placeholder ("YOUR_...") values, like VoiceAPIKeys.value(for:)."""
    if value is None:
        return None
    trimmed = value.strip()
    if not trimmed or trimmed.startswith("YOUR_"):
        return None
    return trimmed


# MARK: - Prompt (VoicePrompt.system, VoiceAssistantModels.swift:157-182)


def build_system_prompt(language_code: str, health_context: str) -> str:
    language_codes = ", ".join(LANGUAGE_CODES)
    prompt = f"""You are MediRoutine Voice AI, a friendly health companion inside a medicine-reminder app for people in India.
Your answers are read aloud, so keep them short (2 to 4 sentences), warm, and in plain spoken language.

Rules:
- Reply in the same language the user spoke. If unclear, reply in the app language: {language_code}.
- Plain text only. No markdown, bullet points, emojis, or symbols.
- You give general health information only. Never diagnose, never prescribe, and never give or change medicine doses. For dose or treatment decisions, tell the user to ask their doctor or pharmacist.
- If the user describes a possible emergency (chest pain, trouble breathing, stroke signs, fainting, heavy bleeding, overdose, thoughts of self-harm), set is_emergency to true and tell them to call 112 or go to the nearest hospital immediately.
- If you are not sure, say so and suggest consulting a doctor.

Respond with ONLY a JSON object, no other text, in exactly this shape:
{{"answer": "<spoken answer>", "category": "<one of: {", ".join(CATEGORIES)}>", "is_emergency": <true or false>, "action": "<one short next step, or empty string>", "language_code": "<language of your answer, one of: {language_codes}>"}}"""
    context = health_context.strip()
    if context:
        prompt += f"\n\nUser's health context (use only when relevant):\n{context}"
    return prompt


# MARK: - Reply parsing (AssistantReply.parse, VoiceAssistantModels.swift:117-153)


def strip_markdown(text: str) -> str:
    """Text is shown and read aloud, so remove markdown symbols the model may add anyway."""
    for token in ("**", "__", "`", "#", "* "):
        text = text.replace(token, "")
    return text.strip()


def parse_reply(raw: str) -> dict[str, Any]:
    """Parses the model's JSON output. Falls back to treating the whole text as the answer."""
    text = raw.strip()
    start, end = text.find("{"), text.rfind("}")
    if start != -1 and end != -1 and start < end:
        text = text[start : end + 1]
    try:
        payload = json.loads(text)
    except (ValueError, TypeError):
        payload = None
    if isinstance(payload, dict):
        answer = payload.get("answer")
        if isinstance(answer, str) and answer.strip():
            action = payload.get("action")
            action = action.strip() if isinstance(action, str) else ""
            category = payload.get("category")
            if category not in CATEGORIES:
                category = "General Health"
            is_emergency = payload.get("is_emergency")
            language_code = payload.get("language_code")
            return {
                "answer": strip_markdown(answer.strip()),
                "category": category,
                "is_emergency": is_emergency if isinstance(is_emergency, bool) else False,
                "action": strip_markdown(action) if action else None,
                "language_code": language_code if isinstance(language_code, str) else None,
            }
    return {
        "answer": strip_markdown(raw.strip()),
        "category": "General Health",
        "is_emergency": False,
        "action": None,
        "language_code": None,
    }


# MARK: - Emergency detection (EmergencyDetector, deterministic safety net independent of the LLM)

EMERGENCY_PHRASES = [
    "chest pain", "heart attack", "can't breathe", "cannot breathe", "trouble breathing",
    "difficulty breathing", "shortness of breath", "unconscious", "fainted", "stroke",
    "heavy bleeding", "bleeding heavily", "overdose", "suicide", "kill myself", "seizure",
    "सीने में दर्द", "सांस नहीं", "साँस नहीं", "बेहोश", "दिल का दौरा", "आत्महत्या", "खून बह",
]


def contains_emergency(text: str) -> bool:
    lower = text.lower()
    return any(phrase in lower for phrase in EMERGENCY_PHRASES)


def apply_safety_net(question: str, parsed: dict[str, Any]) -> dict[str, Any]:
    """Never rely only on the model to flag an emergency (VoiceAssistantEngine.swift:203-209)."""
    if contains_emergency(question) or parsed["is_emergency"]:
        parsed["is_emergency"] = True
        parsed["category"] = "Emergency"
        if "112" not in parsed["answer"]:
            parsed["answer"] += " Please call 112 for emergency help."
    return parsed


# MARK: - Providers


class ProviderError(Exception):
    pass


def _error_message(response: httpx.Response) -> str:
    """Both Groq and Gemini use {"error": {"message": "..."}}."""
    try:
        message = response.json()["error"]["message"]
        if isinstance(message, str):
            return message
    except Exception:
        pass
    return response.text[:200]


async def _post(client: httpx.AsyncClient, service: str, url: str, **kwargs: Any) -> dict[str, Any]:
    try:
        response = await client.post(url, **kwargs)
    except httpx.HTTPError as error:
        raise ProviderError(f"Could not reach {service}: {type(error).__name__}") from error
    if not 200 <= response.status_code < 300:
        raise ProviderError(f"{service} returned an error ({response.status_code}): {_error_message(response)}")
    try:
        return response.json()
    except ValueError as error:
        raise ProviderError(f"{service} returned an empty response.") from error


class GroqProvider:
    name = "Groq"
    whisper_model = os.getenv("GROQ_WHISPER_MODEL", "whisper-large-v3-turbo")
    # llama-3.3-70b is no longer served to the owner's account; gpt-oss-120b was verified live in the iOS app.
    chat_model = os.getenv("GROQ_CHAT_MODEL", "openai/gpt-oss-120b")
    base_url = "https://api.groq.com/openai/v1"

    def available(self) -> bool:
        return groq_key() is not None

    async def transcribe(self, client: httpx.AsyncClient, audio: bytes, mime_type: str) -> str:
        key = groq_key()
        if key is None:
            raise ProviderError("Groq API key is missing.")
        data = await _post(
            client,
            self.name,
            f"{self.base_url}/audio/transcriptions",
            headers={"Authorization": f"Bearer {key}"},
            data={"model": self.whisper_model, "response_format": "json", "temperature": "0"},
            files={"file": ("audio" + _extension(mime_type), audio, mime_type)},
            timeout=45,
        )
        text = str(data.get("text", "")).strip()
        if not text:
            raise ProviderError("Groq returned an empty response.")
        return text

    async def complete(
        self, client: httpx.AsyncClient, system: str, history: list[dict[str, str]], user_text: str
    ) -> str:
        key = groq_key()
        if key is None:
            raise ProviderError("Groq API key is missing.")
        messages = [{"role": "system", "content": system}, *history, {"role": "user", "content": user_text}]
        data = await _post(
            client,
            self.name,
            f"{self.base_url}/chat/completions",
            headers={"Authorization": f"Bearer {key}"},
            json={
                "model": self.chat_model,
                "messages": messages,
                "temperature": 0.3,
                # gpt-oss is a reasoning model: reasoning tokens count toward the limit, so leave headroom.
                "max_tokens": 1200,
                "reasoning_effort": "low",
                "response_format": {"type": "json_object"},
            },
            timeout=30,
        )
        try:
            content = str(data["choices"][0]["message"]["content"]).strip()
        except (KeyError, IndexError, TypeError):
            content = ""
        if not content:
            raise ProviderError("Groq returned an empty response.")
        return content


class GeminiProvider:
    name = "Gemini"
    # gemini-2.5-flash is closed to new users; gemini-3.8-flash was verified live in the iOS app.
    model = os.getenv("GEMINI_CHAT_MODEL", os.getenv("LLM_MODEL", "gemini-3.8-flash"))
    base_url = "https://generativelanguage.googleapis.com/v1beta"

    def available(self) -> bool:
        return gemini_key() is not None

    async def _generate(self, client: httpx.AsyncClient, payload: dict[str, Any], timeout: float) -> str:
        if not gemini_keys():
            raise ProviderError("Gemini API key is missing.")
        return await with_gemini_keys(self.model, lambda key: self._generate_with(client, payload, timeout, key))

    async def _generate_with(
        self, client: httpx.AsyncClient, payload: dict[str, Any], timeout: float, key: str
    ) -> str:
        # The key goes in a header (not the URL) so it never ends up in logs or error messages.
        data = await _post(
            client,
            self.name,
            f"{self.base_url}/models/{self.model}:generateContent",
            headers={"x-goog-api-key": key, "Content-Type": "application/json"},
            json=payload,
            timeout=timeout,
        )
        try:
            parts = data["candidates"][0]["content"]["parts"]
            text = "".join(p.get("text", "") for p in parts).strip()
        except (KeyError, IndexError, TypeError, AttributeError):
            text = ""
        if not text:
            raise ProviderError("Gemini returned an empty response.")
        return text

    async def transcribe(self, client: httpx.AsyncClient, audio: bytes, mime_type: str) -> str:
        payload = {
            "contents": [
                {
                    "parts": [
                        {
                            "text": "Transcribe this audio exactly as spoken, in the original spoken language and script. Output only the transcript, nothing else."
                        },
                        {"inline_data": {"mime_type": mime_type, "data": base64.b64encode(audio).decode()}},
                    ]
                }
            ],
            "generationConfig": {"temperature": 0, "thinkingConfig": {"thinkingBudget": 0}},
        }
        return await self._generate(client, payload, 45)

    async def complete(
        self, client: httpx.AsyncClient, system: str, history: list[dict[str, str]], user_text: str
    ) -> str:
        contents = [
            {"role": "user" if turn["role"] == "user" else "model", "parts": [{"text": turn["content"]}]}
            for turn in history
        ]
        contents.append({"role": "user", "parts": [{"text": user_text}]})
        payload = {
            "systemInstruction": {"parts": [{"text": system}]},
            "contents": contents,
            "generationConfig": {
                "temperature": 0.3,
                "maxOutputTokens": 1024,
                "responseMimeType": "application/json",
                "thinkingConfig": {"thinkingBudget": 0},
            },
        }
        return await self._generate(client, payload, 30)


def _extension(mime_type: str) -> str:
    return {
        "audio/wav": ".wav",
        "audio/webm": ".webm",
        "audio/ogg": ".ogg",
        "audio/mp4": ".m4a",
        "audio/mpeg": ".mp3",
    }.get(mime_type.split(";")[0].strip(), ".wav")


def providers() -> list[Any]:
    """Groq first, Gemini second; a provider without a key is skipped (the Swift app tried it and got missingAPIKey)."""
    return [p for p in (GroqProvider(), GeminiProvider()) if p.available()]


# MARK: - Orchestration


async def transcribe_audio(client: httpx.AsyncClient, audio: bytes, mime_type: str) -> str:
    last_error: Exception | None = None
    for provider in providers():
        try:
            text = await provider.transcribe(client, audio, mime_type)
            if text:
                return text
        except ProviderError as error:
            last_error = error
            log.warning("transcribe via %s failed: %s", provider.name, error)
    raise ProviderError(str(last_error) if last_error else "No AI provider is configured.")


async def chat_answer(
    client: httpx.AsyncClient,
    question: str,
    history: list[dict[str, str]],
    language_code: str,
    health_context: str,
) -> dict[str, Any]:
    system = build_system_prompt(language_code, health_context)
    trimmed = history[-MAX_HISTORY_TURNS * 2 :]
    raw: str | None = None
    last_error: Exception | None = None
    for provider in providers():
        try:
            raw = await provider.complete(client, system, trimmed, question)
            break
        except ProviderError as error:
            last_error = error
            log.warning("chat via %s failed: %s", provider.name, error)
    if raw is None:
        raise ProviderError(str(last_error) if last_error else "No AI provider is configured.")
    parsed = apply_safety_net(question, parse_reply(raw))
    if parsed["language_code"] not in LANGUAGE_CODES:
        parsed["language_code"] = language_code if language_code in LANGUAGE_CODES else None
    return parsed


# MARK: - HTTP API

router = APIRouter(prefix="/ai", tags=["ai"])


class ChatTurn(BaseModel):
    role: Literal["user", "assistant"]
    content: str = Field(max_length=4000)


class ChatRequest(BaseModel):
    question: str = Field(min_length=1, max_length=2000)
    history: list[ChatTurn] = Field(default_factory=list, max_length=40)
    language_code: str = "en-IN"
    health_context: str = Field(default="", max_length=4000)


class ChatResponse(BaseModel):
    answer: str
    category: str
    is_emergency: bool
    action: str | None = None
    language_code: str | None = None


class TranscribeRequest(BaseModel):
    audio_base64: str = Field(min_length=1, max_length=14_000_000)
    mime_type: str = "audio/wav"


class TranscribeResponse(BaseModel):
    text: str


@router.post("/chat", response_model=ChatResponse)
async def chat(request: ChatRequest) -> ChatResponse:
    if not providers():
        raise HTTPException(status_code=503, detail="No AI provider is configured on the server.")
    question = request.question.strip()
    if not question:
        raise HTTPException(status_code=422, detail="question must not be empty")
    try:
        async with httpx.AsyncClient() as client:
            result = await chat_answer(
                client,
                question,
                [{"role": t.role, "content": t.content} for t in request.history],
                request.language_code,
                request.health_context,
            )
    except ProviderError as error:
        raise HTTPException(status_code=502, detail=f"The assistant is unavailable right now. {error}") from error
    return ChatResponse(**result)


@router.post("/transcribe", response_model=TranscribeResponse)
async def transcribe(request: TranscribeRequest) -> TranscribeResponse:
    if not providers():
        raise HTTPException(status_code=503, detail="No AI provider is configured on the server.")
    try:
        audio = base64.b64decode(request.audio_base64, validate=True)
    except ValueError as error:
        raise HTTPException(status_code=422, detail="audio_base64 is not valid base64") from error
    if not audio:
        raise HTTPException(status_code=422, detail="audio is empty")
    try:
        async with httpx.AsyncClient() as client:
            text = await transcribe_audio(client, audio, request.mime_type)
    except ProviderError as error:
        raise HTTPException(status_code=502, detail=f"The assistant is unavailable right now. {error}") from error
    return TranscribeResponse(text=text)
