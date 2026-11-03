"""Voice assistant with tool calling (POST /ai/agent).

The app owns the user's data (on the phone and in the family's Firebase), so the server never touches
it. Each call sends the conversation so far; the model either answers, or asks for actions from the
fixed menu in TOOLS. The app runs those actions (asking the user first for anything that changes data),
sends the results back as `tool` messages, and calls again, at most a few rounds per question.

Both providers are called through their OpenAI-compatible chat API so the tool format is the same:
Groq first, then Gemini (same order and keys as /ai/chat).
"""

from __future__ import annotations

import asyncio
import json
import logging
import os
import re
from typing import Any, Literal

import httpx
from fastapi import APIRouter, HTTPException
from pydantic import BaseModel, Field

from ai import (
    LANGUAGE_CODES,
    ProviderError,
    _post,
    contains_emergency,
    gemini_key,
    groq_key,
    strip_markdown,
    with_gemini_keys,
)

log = logging.getLogger("mediroutine.agent")

MAX_MESSAGES = 40

# MARK: - The fixed menu of actions (the app implements each one; keep names in sync with
# flutter_app/lib/features/voice/agent/agent_tools.dart).


def _fn(name: str, description: str, properties: dict[str, Any] | None = None, required: list[str] | None = None) -> dict:
    return {
        "type": "function",
        "function": {
            "name": name,
            "description": description,
            "parameters": {"type": "object", "properties": properties or {}, "required": required or []},
        },
    }


TOOLS: list[dict[str, Any]] = [
    _fn("get_today_schedule", "Today's medicine doses: id, time, medicine, who it is for, and whether it is taken."),
    _fn("get_medicines", "All medicines: id, name, dosage, who takes it, pills left, low-stock flag, expiry date."),
    _fn("get_family_members", "Family members: name, relation, age, main condition."),
    _fn("get_vitals", "Latest vital readings (heart rate, blood pressure, blood sugar, ...)."),
    _fn("get_documents", "Medical documents in the vault: title, category, date, short summary."),
    _fn("get_doctor_summary", "A ready-made summary of the user's medicines and records to show a doctor."),
    _fn(
        "mark_dose",
        "Mark one of today's doses as taken, or undo it. The app asks the user to confirm.",
        {"dose_id": {"type": "string"}, "taken": {"type": "boolean"}},
        ["dose_id", "taken"],
    ),
    _fn(
        "add_medicine",
        "Add a medicine with one daily dose and reminder. The app asks the user to confirm. Only use "
        "what the user said; never choose a dose for them.",
        {
            "name": {"type": "string"},
            "dosage": {"type": "string", "description": "e.g. '500 mg', as the user said it"},
            "form": {"type": "string", "enum": ["tablet", "capsule", "syrup", "injection", "drops", "inhaler"]},
            "quantity": {"type": "integer", "description": "units per dose, as the user said it"},
            "timing": {
                "type": "string",
                "enum": ["After food", "Before food", "With food", "Empty stomach", "Before sleep", "Anytime"],
            },
            "time": {"type": "string", "description": "24-hour HH:MM"},
            "member_name": {"type": "string", "description": "who takes it; the user's own name if for them"},
        },
        ["name", "dosage", "form", "quantity", "timing", "time", "member_name"],
    ),
    _fn(
        "refill_medicine",
        "Add pills to a medicine's stock after the user bought more. The app asks the user to confirm.",
        {"medicine_id": {"type": "string"}, "amount": {"type": "integer"}},
        ["medicine_id", "amount"],
    ),
    _fn(
        "add_family_member",
        "Add a family member. The app asks the user to confirm.",
        {
            "name": {"type": "string"},
            "relation": {"type": "string"},
            "age": {"type": "integer"},
            "condition": {"type": "string", "description": "main condition, or 'General'"},
            "phone": {"type": "string"},
        },
        ["name", "relation", "age", "condition"],
    ),
    _fn(
        "open_screen",
        "Open a screen of the app for the user.",
        {"screen": {"type": "string", "enum": ["home", "schedule", "doctors", "vault", "profile", "family"]}},
        ["screen"],
    ),
    # Diet plans (keep in sync with flutter_app/lib/features/voice/agent/agent_tools.dart).
    _fn("get_diet_plans", "The saved personal diet plans (one per person) and the editable sample plan, with ids and meals."),
    _fn(
        "get_health_profile",
        "This phone's person: name, allergies, main condition, notes, and family members' conditions. "
        "Use it before making a diet plan and confirm what you found with the user.",
    ),
    _fn(
        "save_diet_plan",
        "Save a complete personalized diet plan for one person (it replaces their previous plan). The app asks "
        "the user to confirm. Calories and protein are your estimates.",
        {
            "title": {"type": "string", "description": "short, e.g. 'Protein-rich vegetarian plan'"},
            "member_name": {"type": "string", "description": "whose plan; the user's own name if for them"},
            "goal": {"type": "string"},
            "diet_type": {"type": "string", "description": "vegetarian, eggetarian, non-vegetarian or vegan"},
            "cuisine": {"type": "string"},
            "likes": {"type": "array", "items": {"type": "string"}},
            "dislikes": {"type": "array", "items": {"type": "string"}},
            "allergies": {"type": "array", "items": {"type": "string"}},
            "notes": {"type": "string"},
            "meals": {
                "type": "array",
                "items": {
                    "type": "object",
                    "properties": {
                        "name": {"type": "string", "description": "Breakfast, Mid-morning, Lunch, Evening snack, Dinner..."},
                        "time": {"type": "string", "description": "e.g. 08:30 AM"},
                        "items": {"type": "array", "items": {"type": "string"}, "description": "foods with simple Indian household portions"},
                        "kcal": {"type": "integer"},
                        "protein_g": {"type": "integer"},
                    },
                    "required": ["name", "items"],
                },
            },
        },
        ["title", "member_name", "meals"],
    ),
    _fn(
        "update_diet_meal",
        "Change, add or remove one meal in a saved plan or in the sample plan (plan_id 'sample'). The app asks "
        "the user to confirm.",
        {
            "plan_id": {"type": "string"},
            "meal_name": {"type": "string"},
            "items": {"type": "array", "items": {"type": "string"}},
            "time": {"type": "string"},
            "kcal": {"type": "integer"},
            "protein_g": {"type": "integer"},
            "remove": {"type": "boolean"},
        },
        ["plan_id", "meal_name"],
    ),
    _fn("open_diet_plan", "Open the Diet Plan screen for the user."),
]

TOOL_NAMES = {t["function"]["name"] for t in TOOLS}


def build_agent_prompt(language_code: str, now: str, user_name: str) -> str:
    return f"""You are MediRoutine Voice AI inside a medicine-reminder app for families in India. You can use the app's actions (tools) to look up the user's data and to do things for them.
Now: {now}. The user's name: {user_name or 'unknown'}. App language: {language_code}.

Rules:
- Look things up with the tools instead of guessing. Use ids exactly as the tools returned them.
- To change something, call the tool; the app will ask the user to confirm. If the result says the user cancelled, accept it.
- Never diagnose, never prescribe, never suggest or change medicine doses. Only add medicines exactly as the user described them; if something needed is missing (dose, time), ask the user.
- Personalized diet plans: first learn about the person, asking at most two or three short questions per turn (one conversation can take several turns): vegetarian, eggetarian, non-vegetarian or vegan; foods they like and dislike; allergies; their goal (for example more protein, weight loss, managing sugar); how many meals a day; regional food (South Indian, North Indian...). Call get_health_profile and confirm the allergies and conditions you find. When you know enough, build a practical day of Indian meals with simple household portions and estimated calories and protein, and save it with save_diet_plan. Strictly leave out their allergies and dislikes. For blood-sugar goals avoid added sugar, honey, jaggery and sweets. To change a plan, read it with get_diet_plans and change one meal at a time with update_diet_meal.
- Diet safety: plans are general guidance; calories and protein are estimates. Never suggest medicines, supplements or their doses. For kidney or liver disease, pregnancy, an eating disorder or a doctor-prescribed diet, say they should follow their doctor's or dietitian's diet and keep any plan general. End diet answers with: "This is general guidance; please check with your doctor."
- After saving or changing a plan, answer in one or two sentences (do not read the whole plan aloud) and offer to open it; open it with open_diet_plan if they say yes.
- Possible emergency (chest pain, trouble breathing, stroke signs, fainting, heavy bleeding, overdose, self-harm): tell them to call 112 or go to the nearest hospital immediately.
- Your final answer is read aloud: reply in the language the user spoke (else {language_code}), plain text, no markdown, no lists or symbols. Keep it short (2 to 5 sentences)."""


# MARK: - Providers (OpenAI-compatible chat completions)


class _Provider:
    name: str
    url: str
    model: str
    timeout: float = 45

    def key(self) -> str | None:
        raise NotImplementedError

    def extra(self) -> dict[str, Any]:
        return {}

    async def step(
        self, client: httpx.AsyncClient, messages: list[dict[str, Any]], key: str | None = None
    ) -> dict[str, Any]:
        key = key or self.key()
        if key is None:
            raise ProviderError(f"{self.name} API key is missing.")
        data = await _post(
            client,
            self.name,
            self.url,
            headers={"Authorization": f"Bearer {key}"},
            json={
                "model": self.model,
                "messages": messages,
                "tools": TOOLS,
                "tool_choice": "auto",
                "temperature": 0.3,
                **self.extra(),
            },
            timeout=self.timeout,
        )
        try:
            return data["choices"][0]["message"]
        except (KeyError, IndexError, TypeError) as error:
            raise ProviderError(f"{self.name} returned an empty response.") from error


class GroqAgent(_Provider):
    name = "Groq"
    url = "https://api.groq.com/openai/v1/chat/completions"
    model = os.getenv("GROQ_AGENT_MODEL", os.getenv("GROQ_CHAT_MODEL", "openai/gpt-oss-120b"))

    def key(self) -> str | None:
        return groq_key()

    def extra(self) -> dict[str, Any]:
        return {"max_tokens": 2000, "reasoning_effort": "low"}

    async def step(
        self, client: httpx.AsyncClient, messages: list[dict[str, Any]], key: str | None = None
    ) -> dict[str, Any]:
        """The free tier allows few tokens per minute; when Groq says to retry within a few seconds,
        wait once instead of falling over to a slower provider."""
        try:
            return await super().step(client, messages, key)
        except ProviderError as error:
            wait = re.search(r"try again in ([0-9.]+)s", str(error))
            if "(429)" not in str(error) or not wait or float(wait.group(1)) > 8:
                raise
            await asyncio.sleep(float(wait.group(1)) + 0.5)
            return await super().step(client, messages, key)


class GeminiAgent(_Provider):
    name = "Gemini"
    url = "https://generativelanguage.googleapis.com/v1beta/openai/chat/completions"
    # A busy model is given up quickly and the next one tried (gemini-3.8-flash timed out while
    # gemini-3.5-flash answered in 1.4 s, live check 2026-11-03).
    timeout = 25
    # Tried in order: a model whose free quota is used up (429) or that is busy/unknown is skipped,
    # like the prescription reader's chain (vision.py).
    models = [
        m.strip()
        for m in os.getenv(
            "GEMINI_AGENT_MODELS", "gemini-3.5-flash,gemini-3.8-flash,gemini-3.6-flash,gemini-flash-latest"
        ).split(",")
        if m.strip()
    ]

    def key(self) -> str | None:
        return gemini_key()

    def extra(self) -> dict[str, Any]:
        return {"reasoning_effort": "low"}  # faster; long thinking timed out in a live check

    async def step(self, client: httpx.AsyncClient, messages: list[dict[str, Any]]) -> dict[str, Any]:
        messages = _without_unsigned_tool_calls(messages)
        last: ProviderError | None = None
        for model in self.models:
            self.model = model
            try:
                return await with_gemini_keys(model, lambda key: super(GeminiAgent, self).step(client, messages, key))
            except ProviderError as error:
                last = error
                retry = ("(429)", "(404)", "(503)", "(500)", "ReadTimeout", "Could not reach")
                if not any(tag in str(error) for tag in retry):
                    raise
        raise last or ProviderError("Gemini has no model configured.")


def _signed(call: dict[str, Any]) -> bool:
    return bool(((call.get("extra_content") or {}).get("google") or {}).get("thought_signature"))


def _without_unsigned_tool_calls(messages: list[dict[str, Any]]) -> list[dict[str, Any]]:
    """Gemini 3 refuses earlier tool calls that lack its thought signature (live error on 2026-11-03:
    "Function call is missing a thought_signature"), e.g. calls Groq made earlier in the same question.
    Those calls and their results are passed to Gemini as plain text instead."""
    out: list[dict[str, Any]] = []
    unsigned: set[str] = set()
    for m in messages:
        calls = m.get("tool_calls") or []
        if m.get("role") == "assistant" and calls and not all(_signed(c) for c in calls):
            unsigned.update(str(c.get("id")) for c in calls)
            said = "; ".join(
                f"{(c.get('function') or {}).get('name')}({(c.get('function') or {}).get('arguments')})" for c in calls
            )
            out.append({"role": "assistant", "content": f"{m.get('content') or ''} [I used the app: {said}]".strip()})
        elif m.get("role") == "tool" and str(m.get("tool_call_id")) in unsigned:
            out.append({"role": "user", "content": f"[App result: {m.get('content')}]"})
        else:
            out.append(m)
    return out


def agent_providers() -> list[_Provider]:
    # Gemini first: fast with tool calls and several keys; Groq's free tier allows only 8,000 tokens a
    # minute, which a multi-step conversation (about 2,000 tokens per step) uses up quickly.
    return [p for p in (GeminiAgent(), GroqAgent()) if p.key() is not None]


# MARK: - HTTP API

router = APIRouter(prefix="/ai", tags=["ai"])


class AgentMessage(BaseModel):
    role: Literal["user", "assistant", "tool"]
    content: str | None = Field(default=None, max_length=12000)
    tool_calls: list[dict[str, Any]] | None = Field(default=None, max_length=10)
    tool_call_id: str | None = Field(default=None, max_length=200)


class AgentRequest(BaseModel):
    messages: list[AgentMessage] = Field(min_length=1, max_length=MAX_MESSAGES)
    language_code: str = "en-IN"
    now: str = Field(default="", max_length=60)
    user_name: str = Field(default="", max_length=80)


class ToolCall(BaseModel):
    id: str
    name: str
    arguments: dict[str, Any]
    # Gemini's thought signature, which must be sent back with the call (not used by the app).
    extra_content: dict[str, Any] | None = Field(default=None, exclude=True)


class AgentResponse(BaseModel):
    answer: str | None = None
    tool_calls: list[ToolCall] = Field(default_factory=list)
    # The model's message, to send back as-is in the next call together with the tool results.
    assistant_message: dict[str, Any] | None = None
    is_emergency: bool = False
    language_code: str | None = None


def _last_user_text(messages: list[AgentMessage]) -> str:
    for m in reversed(messages):
        if m.role == "user" and m.content:
            return m.content
    return ""


def _parse_calls(message: dict[str, Any]) -> list[ToolCall]:
    calls: list[ToolCall] = []
    for raw in message.get("tool_calls") or []:
        fn = raw.get("function") or {}
        name = fn.get("name")
        if name not in TOOL_NAMES:
            continue  # only the fixed menu
        args = fn.get("arguments") or "{}"
        try:
            parsed = json.loads(args) if isinstance(args, str) else dict(args)
        except (ValueError, TypeError):
            parsed = {}
        calls.append(
            ToolCall(
                id=str(raw.get("id") or name),
                name=name,
                arguments=parsed if isinstance(parsed, dict) else {},
                extra_content=raw.get("extra_content") if isinstance(raw.get("extra_content"), dict) else None,
            )
        )
    return calls


@router.post("/agent", response_model=AgentResponse)
async def agent(request: AgentRequest) -> AgentResponse:
    question = _last_user_text(request.messages)
    language = request.language_code if request.language_code in LANGUAGE_CODES else "en-IN"
    # Safety net first: an emergency is answered at once, without tools or a model.
    if contains_emergency(question):
        return AgentResponse(
            answer="This may be an emergency. Please call 112 now or go to the nearest hospital.",
            is_emergency=True,
            language_code=language,
        )
    if not agent_providers():
        raise HTTPException(status_code=503, detail="No AI provider is configured on the server.")

    messages: list[dict[str, Any]] = [
        {"role": "system", "content": build_agent_prompt(language, request.now, request.user_name)},
        *[m.model_dump(exclude_none=True) for m in request.messages],
    ]
    message: dict[str, Any] | None = None
    last_error: Exception | None = None
    async with httpx.AsyncClient() as client:
        for provider in agent_providers():
            try:
                message = await provider.step(client, messages)
                break
            except ProviderError as error:
                last_error = error
                log.warning("agent via %s failed: %s", provider.name, error)
    if message is None:
        raise HTTPException(status_code=502, detail=f"The assistant is unavailable right now. {last_error}")

    calls = _parse_calls(message)
    if calls:
        clean = {
            "role": "assistant",
            "content": message.get("content") or None,
            "tool_calls": [
                {
                    "id": c.id,
                    "type": "function",
                    "function": {"name": c.name, "arguments": json.dumps(c.arguments)},
                    **({"extra_content": c.extra_content} if c.extra_content else {}),
                }
                for c in calls
            ],
        }
        return AgentResponse(tool_calls=calls, assistant_message=clean, language_code=language)

    answer = strip_markdown(str(message.get("content") or "")).strip()
    if not answer:
        raise HTTPException(status_code=502, detail="The assistant returned an empty answer.")
    return AgentResponse(answer=answer, language_code=language)
