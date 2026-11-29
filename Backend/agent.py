"""Voice assistant with tool calling (POST /ai/agent).

The app owns the user's data (on the phone and in the family's Firebase), so the server never touches
it. Each call sends the conversation so far; the model either answers, or asks for actions from the
fixed menu in TOOLS. The app runs those actions (asking the user first for anything that changes data),
sends the results back as `tool` messages, and calls again, at most a few rounds per question.

Both providers are called through their OpenAI-compatible chat API so the tool format is the same:
Gemini first, then Groq; the Codex CLI goes first when CODEX_CLI_ENABLED is set (see CodexAgent).
"""

from __future__ import annotations

import asyncio
import atexit
import hashlib
import itertools
import json
import logging
import os
import queue
import re
import shutil
import subprocess
import tempfile
import threading
import time
import uuid
from pathlib import Path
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


# The app sends today's doses and its medicine list with each question, so the most common questions
# ("what is due today?", "how many pills are left?") need one model step instead of a tool round trip.
SNAPSHOT_MARKER = "\n\nApp data right now"
MAX_SNAPSHOT_CHARS = 12000


def snapshot_text(snapshot: dict[str, Any] | None, now: str) -> str:
    """The snapshot as a system-prompt section, or "" when there is none or it is too large to send."""
    if not snapshot:
        return ""
    data = json.dumps(snapshot, ensure_ascii=False, separators=(",", ":"))
    if len(data) > MAX_SNAPSHOT_CHARS:
        return ""
    return (
        f"{SNAPSHOT_MARKER} (from the app at {now or 'this moment'}; today_schedule and medicines are what "
        "get_today_schedule and get_medicines would return): "
        f"{data}\nAnswer questions about today's doses and the medicine list from this data without calling "
        "those two tools. Use the tools for anything else and for every change."
    )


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


# MARK: - Codex CLI (optional, runs on the machine hosting this server)

# Set CODEX_CLI_ENABLED=true to answer with the `codex` command-line agent (the owner's own ChatGPT login,
# newer models than the API keys) before Groq/Gemini. It is only a text model here: it runs in an empty
# scratch folder with a read-only sandbox and is told to run nothing, and anything it fails at (not
# installed, not logged in, too slow, busy) falls through to the keyed providers.

_CODEX_SCHEMA = {
    "type": "object",
    "properties": {
        "answer": {"type": "string"},
        "tool_calls": {
            "type": "array",
            "items": {
                "type": "object",
                "properties": {"name": {"type": "string"}, "arguments_json": {"type": "string"}},
                "required": ["name", "arguments_json"],
                "additionalProperties": False,
            },
        },
    },
    "required": ["answer", "tool_calls"],
    "additionalProperties": False,
}
_codex_slots = threading.BoundedSemaphore(max(1, int(os.getenv("CODEX_CLI_MAX_PARALLEL", "2"))))
# Prescription photos have their own slot, so a long scan never holds up the voice assistant.
_codex_vision_slots = threading.BoundedSemaphore(max(1, int(os.getenv("CODEX_VISION_MAX_PARALLEL", "1"))))


def codex_executable() -> str | None:
    if os.getenv("CODEX_CLI_ENABLED", "").strip().lower() not in ("1", "true", "yes", "on"):
        return None
    explicit = os.getenv("CODEX_CLI_PATH", "").strip()
    if explicit:
        return explicit if Path(explicit).exists() else None
    found = shutil.which("codex")
    if found:
        return found
    npm = Path(os.getenv("APPDATA", "")) / "npm" / "codex.cmd"
    return str(npm) if npm.exists() else None


def _run_codex_exec(prompt: str, timeout: float) -> str:
    """Runs `codex exec` once (a fresh process, 10 s or more of startup) and returns the last message. Blocking."""
    exe = codex_executable()
    if exe is None:
        raise ProviderError("Codex CLI is not enabled or not installed.")
    if not _codex_slots.acquire(timeout=2):
        raise ProviderError("Codex CLI is busy.")
    try:
        with tempfile.TemporaryDirectory(prefix="mr-codex-") as scratch:
            work = Path(scratch)
            (work / "cwd").mkdir()
            (work / "schema.json").write_text(json.dumps(_CODEX_SCHEMA), encoding="utf-8")
            command = [
                exe, "exec", "--ephemeral", "--skip-git-repo-check", "-s", "read-only",
                "-C", str(work / "cwd"),
                "-c", f"model_reasoning_effort={os.getenv('CODEX_CLI_EFFORT', 'low')}",
                "--output-schema", str(work / "schema.json"),
                "-o", str(work / "out.json"),
            ]  # fmt: skip
            model = os.getenv("CODEX_CLI_MODEL", "").strip()
            if model:
                command += ["-m", model]
            command.append("-")  # the prompt comes from stdin
            try:
                done = subprocess.run(
                    command, input=prompt, capture_output=True, text=True, encoding="utf-8",
                    errors="replace", timeout=timeout, cwd=str(work / "cwd"),
                )  # fmt: skip
            except subprocess.TimeoutExpired as error:
                raise ProviderError(f"Codex CLI timed out after {timeout:.0f} s.") from error
            except OSError as error:
                raise ProviderError(f"Codex CLI could not start: {error}") from error
            out = work / "out.json"
            if done.returncode != 0 or not out.exists():
                raise ProviderError(f"Codex CLI failed (exit {done.returncode}): {(done.stderr or '')[-200:]}")
            return out.read_text(encoding="utf-8")
    finally:
        _codex_slots.release()


_CODEX_BASE = (
    "You answer with one short JSON object that follows the output schema. You cannot run commands; "
    "you use the app's actions by listing them in tool_calls, and the app runs them."
)
_CODEX_REMINDER = "Reply with JSON only, as described at the start."


def _codex_mode() -> str:
    return "exec" if os.getenv("CODEX_CLI_MODE", "server").strip().lower() == "exec" else "server"


def _codex_rules() -> str:
    tools = "\n".join(
        f"- {t['function']['name']}: {t['function'].get('description', '')} "
        f"Arguments (JSON schema): {json.dumps(t['function'].get('parameters', {}), separators=(',', ':'))}"
        for t in TOOLS
    )
    return f"""You are only a text model in this conversation. Do not run commands, open files or browse. You act through the app actions below: request them in tool_calls and the app runs them (it asks the user to confirm any change), so never say you cannot do something an action does.

The app actions you can request (tools):
{tools}

Reply with JSON only. To request app actions, put them in tool_calls (name, and arguments_json holding the arguments as a JSON object string) and set answer to an empty string. Otherwise leave tool_calls empty and put your final answer for the user in answer."""


def _codex_lines(messages: list[dict[str, Any]]) -> list[str]:
    lines: list[str] = []
    for m in messages:
        role, content = m.get("role"), m.get("content")
        if role == "user" and content:
            lines.append(f"User: {content}")
        elif role == "assistant":
            if content:
                lines.append(f"Assistant: {content}")
            for c in m.get("tool_calls") or []:
                fn = c.get("function") or {}
                lines.append(f"Assistant used the app action {fn.get('name')} with {fn.get('arguments')} (id {c.get('id')})")
        elif role == "tool":
            lines.append(f"App result for id {m.get('tool_call_id')}: {content}")
    return lines


def _codex_system(messages: list[dict[str, Any]]) -> str:
    return next((m.get("content") or "" for m in messages if m.get("role") == "system"), "")


def _codex_prompt(messages: list[dict[str, Any]]) -> str:
    """The whole conversation as one prompt, for a thread that has seen nothing yet."""
    return f"""{_codex_system(messages)}

{_codex_rules()}

Conversation so far:
{chr(10).join(_codex_lines(messages))}

{_CODEX_REMINDER}"""


def _codex_message(raw: str) -> dict[str, Any]:
    """The model's JSON reply as an OpenAI-style assistant message."""
    try:
        data = json.loads(raw)
        calls = data.get("tool_calls") or []
        answer = str(data.get("answer") or "")
    except (ValueError, AttributeError) as error:
        raise ProviderError("Codex CLI returned text that is not JSON.") from error
    if calls:
        return {
            "role": "assistant",
            "content": answer or None,
            "tool_calls": [
                {
                    "id": f"codex_{uuid.uuid4().hex[:8]}",
                    "type": "function",
                    "function": {"name": str(c.get("name")), "arguments": str(c.get("arguments_json") or "{}")},
                }
                for c in calls
                if isinstance(c, dict)
            ],
        }
    if not answer.strip():
        raise ProviderError("Codex CLI returned an empty answer.")
    return {"role": "assistant", "content": answer}


# A conversation stays on one Codex thread: the first turn on a new thread costs about 5 s, later turns
# on the same thread about 2 s (measured 2026-11-04 with gpt-6-luna). Threads are matched by keys that
# only that conversation can produce, so families never share a thread.


def _calls_key(message: dict[str, Any]) -> str:
    return "calls:" + ",".join(sorted(str(c.get("id")) for c in message.get("tool_calls") or []))


def _history_key(messages: list[dict[str, Any]]) -> str:
    """The spoken history (user questions and final answers) plus the system prompt without its clock.
    Between questions the app keeps only those turns, so this is what the next question arrives with."""
    system = re.sub(r"Now: .*?\. (The user's name:)", r"\1", _codex_system(messages).split(SNAPSHOT_MARKER)[0])
    parts = [system] + [
        f"{m.get('role')}:{' '.join(str(m.get('content')).split())}"
        for m in messages
        if m.get("role") in ("user", "assistant") and not m.get("tool_calls") and m.get("content")
    ]
    return "history:" + hashlib.sha256("\x1f".join(parts).encode("utf-8")).hexdigest()


def _now_line(messages: list[dict[str, Any]]) -> str:
    """The clock and the app's fresh snapshot, for a new question on a thread that saw older ones."""
    system = _codex_system(messages)
    found = re.search(r"Now: (.*?)\. The user's name:", system)
    now = f"(Now: {found.group(1)})\n" if found else ""
    _, marker, rest = system.partition(SNAPSHOT_MARKER)
    return f"{now}{marker.strip()}{rest}\n\n" if marker else now


class _CodexServer:
    """One long-lived `codex app-server` (JSON-RPC lines over stdio) that stays up between questions.

    Each conversation keeps its own ephemeral thread, and a few threads are primed in advance with the
    app's rules so a new conversation starts on a warm one. Anything that goes wrong raises
    ProviderError (the process is restarted on the next question), so the keyed providers keep working
    as the fallback.
    """

    def __init__(self) -> None:
        self._proc: subprocess.Popen[str] | None = None
        self._scratch: str | None = None
        self._ids = itertools.count(1)
        self._waiting: dict[int, queue.Queue[Any]] = {}
        self._events: dict[str, queue.Queue[Any]] = {}
        self._start_lock = threading.Lock()
        self._write_lock = threading.Lock()
        self._state_lock = threading.Lock()
        self._pool: list[tuple[str, float]] = []  # primed threads nobody uses yet
        self._conversations: dict[str, tuple[str, float]] = {}  # key -> (thread, last used)
        self._refilling = False

    # MARK: process and JSON-RPC

    def _send(self, message: dict[str, Any]) -> None:
        proc = self._proc
        if proc is None or proc.stdin is None or proc.poll() is not None:
            raise ProviderError("Codex app-server is not running.")
        try:
            with self._write_lock:
                proc.stdin.write(json.dumps({"jsonrpc": "2.0", **message}) + "\n")
                proc.stdin.flush()
        except OSError as error:
            if self._proc is proc:
                self.close()
            raise ProviderError(f"Codex app-server write failed: {error}") from error

    def _read(self, proc: subprocess.Popen[str]) -> None:
        assert proc.stdout is not None
        for line in proc.stdout:
            try:
                message = json.loads(line)
            except ValueError:
                continue
            if not isinstance(message, dict):
                continue
            if "method" in message and "id" in message:  # the server asks us for an approval: always no
                try:
                    self._send({"id": message["id"], "error": {"code": -32601, "message": "not supported"}})
                except ProviderError:
                    pass
            elif "method" in message:
                target = self._events.get(str((message.get("params") or {}).get("threadId")))
                if target is not None:
                    target.put(message)
            elif message.get("id") in self._waiting:
                self._waiting[message["id"]].put(message)
        if self._proc is proc:  # the process ended: forget it and its threads, and wake the waiters
            self._proc = None
            self._forget_threads()
            for waiter in [*self._waiting.values(), *self._events.values()]:
                waiter.put(None)

    def _call(self, method: str, params: dict[str, Any], timeout: float) -> dict[str, Any]:
        number = next(self._ids)
        reply: queue.Queue[Any] = queue.Queue()
        self._waiting[number] = reply
        try:
            self._send({"id": number, "method": method, "params": params})
            message = reply.get(timeout=max(timeout, 0.1))
        except queue.Empty as error:
            raise ProviderError(f"Codex app-server did not answer {method}.") from error
        finally:
            self._waiting.pop(number, None)
        if message is None:
            raise ProviderError("Codex app-server stopped.")
        if "error" in message:
            raise ProviderError(f"Codex app-server {method}: {(message['error'] or {}).get('message')}")
        return message.get("result") or {}

    def _ensure(self) -> None:
        with self._start_lock:
            if self._proc is not None and self._proc.poll() is None:
                return
            exe = codex_executable()
            if exe is None:
                raise ProviderError("Codex CLI is not enabled or not installed.")
            if self._scratch is None:
                self._scratch = tempfile.mkdtemp(prefix="mr-codex-")
            self._forget_threads()
            try:
                proc = subprocess.Popen(
                    [exe, "app-server"], stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL,
                    text=True, encoding="utf-8", errors="replace", cwd=self._scratch, bufsize=1,
                    creationflags=getattr(subprocess, "CREATE_NO_WINDOW", 0),
                )  # fmt: skip
            except OSError as error:
                raise ProviderError(f"Codex app-server could not start: {error}") from error
            self._proc = proc
            threading.Thread(target=self._read, args=(proc,), daemon=True, name="codex-reader").start()
            try:
                self._call("initialize", {"clientInfo": {"name": "mediroutine-backend", "version": "1"}}, 20)
                self._send({"method": "initialized"})
            except ProviderError:
                self.close()
                raise

    def close(self) -> None:
        proc, self._proc = self._proc, None
        self._forget_threads()
        if proc is not None and proc.poll() is None:
            proc.terminate()

    # MARK: threads and turns

    def _new_thread(self, model: str | None = None, base: str = _CODEX_BASE) -> str:
        self._ensure()
        params: dict[str, Any] = {
            "cwd": self._scratch, "ephemeral": True, "sandbox": "read-only", "approvalPolicy": "never",
            "baseInstructions": base, "config": {"web_search": "disabled"},
        }  # fmt: skip
        model = os.getenv("CODEX_CLI_MODEL", "").strip() if model is None else model
        if model:
            params["model"] = model
        tier = os.getenv("CODEX_CLI_SERVICE_TIER", "").strip()  # "priority" = Codex's Fast tier (uses more of the plan)
        if tier:
            params["serviceTier"] = tier
        return str(self._call("thread/start", params, 20).get("thread", {}).get("id"))

    def _drop(self, thread: str) -> None:
        try:  # free the thread; the answer does not matter
            self._send({"id": next(self._ids), "method": "thread/unsubscribe", "params": {"threadId": thread}})
        except ProviderError:
            pass

    def _forget_threads(self) -> None:
        with self._state_lock:
            self._pool.clear()
            self._conversations.clear()

    def _turn(
        self,
        thread: str,
        text: str,
        timeout: float,
        *,
        images: tuple[str, ...] = (),
        model: str | None = None,
        effort: str | None = None,
        schema: dict[str, Any] | None = _CODEX_SCHEMA,
    ) -> str:
        """Sends one turn on a thread and returns the model's last message (JSON text). Blocking."""
        deadline = time.monotonic() + timeout
        params: dict[str, Any] = {
            "threadId": thread,
            "input": [{"type": "text", "text": text}, *({"type": "localImage", "path": p} for p in images)],
            "effort": effort or os.getenv("CODEX_CLI_EFFORT", "low"),
        }
        if schema is not None:
            params["outputSchema"] = schema
        model = os.getenv("CODEX_CLI_MODEL", "").strip() if model is None else model
        if model:
            params["model"] = model
        tier = os.getenv("CODEX_CLI_SERVICE_TIER", "").strip()  # "priority" = Codex's Fast tier (uses more of the plan)
        if tier:
            params["serviceTier"] = tier
        events: queue.Queue[Any] = queue.Queue()
        self._events[thread] = events
        last: str | None = None
        try:
            self._call("turn/start", params, 20)
            while True:
                try:
                    message = events.get(timeout=max(deadline - time.monotonic(), 0.1))
                except queue.Empty as error:
                    try:
                        self._send({"id": next(self._ids), "method": "turn/interrupt", "params": {"threadId": thread}})
                    except ProviderError:
                        pass
                    raise ProviderError(f"Codex CLI timed out after {timeout:.0f} s.") from error
                if message is None:
                    raise ProviderError("Codex app-server stopped.")
                params = message.get("params") or {}
                if message.get("method") == "item/completed":
                    item = params.get("item") or {}
                    if item.get("type") == "agentMessage" and item.get("text"):
                        last = str(item["text"])
                elif message.get("method") == "turn/completed":
                    turn = params.get("turn") or {}
                    if turn.get("status") == "failed" or turn.get("error"):
                        raise ProviderError(f"Codex CLI turn failed: {str(turn.get('error'))[:200]}")
                    break
        finally:
            self._events.pop(thread, None)
        if last is None:
            raise ProviderError("Codex CLI returned no message.")
        return last

    def ask(self, prompt: str, timeout: float) -> str:
        """One self-contained prompt on a thread of its own. Blocking."""
        thread = self._new_thread()
        try:
            return self._turn(thread, prompt, timeout)
        finally:
            self._drop(thread)

    def read_image(self, image: bytes, suffix: str, prompt: str, timeout: float) -> str:
        """Shows one photo to Codex on a thread of its own and returns its reply. Blocking.
        The photo is written to the scratch folder only for this turn and deleted afterwards."""
        model = os.getenv("CODEX_VISION_MODEL", "").strip()
        thread = self._new_thread(model, "You read photos and reply with exactly the JSON the user asks for. Never run commands or tools.")
        path = Path(self._scratch or tempfile.gettempdir()) / f"scan-{uuid.uuid4().hex}{suffix}"
        try:
            path.write_bytes(image)
            effort = os.getenv("CODEX_VISION_EFFORT", "medium")
            return self._turn(thread, prompt, timeout, images=(str(path),), model=model, effort=effort, schema=None)
        finally:
            path.unlink(missing_ok=True)
            self._drop(thread)

    # MARK: warm threads and conversations

    def _pool_target(self) -> int:
        return max(0, int(os.getenv("CODEX_CLI_WARM_THREADS", "2")))

    def _max_idle(self) -> float:
        return float(os.getenv("CODEX_CLI_THREAD_IDLE", "1200"))

    def refill(self) -> None:
        """Primes threads with the app's rules in the background until the pool is full."""
        with self._state_lock:
            if self._refilling or len(self._pool) >= self._pool_target():
                return
            self._refilling = True

        def run() -> None:
            try:
                while True:
                    with self._state_lock:
                        if len(self._pool) >= self._pool_target():
                            return
                    thread = self._new_thread()
                    self._turn(thread, f"{_codex_rules()}\n\nThe conversation comes in the next message. For now reply with answer \"ready\" and no tool_calls.", 90)
                    with self._state_lock:
                        self._pool.append((thread, time.monotonic()))
            except ProviderError as error:
                log.warning("Codex CLI could not prime a thread: %s", error)
            finally:
                with self._state_lock:
                    self._refilling = False

        threading.Thread(target=run, daemon=True, name="codex-prime").start()

    def _expire(self) -> None:
        cutoff = time.monotonic() - self._max_idle()
        with self._state_lock:
            old = [k for k, (_, used) in self._conversations.items() if used < cutoff]
            stale = [self._conversations.pop(k)[0] for k in old]
            stale += [t for t, made in self._pool if made < cutoff]
            self._pool = [(t, made) for t, made in self._pool if made >= cutoff]
        for thread in stale:
            self._drop(thread)

    def _place(self, messages: list[dict[str, Any]]) -> tuple[str, str]:
        """Picks the thread for this step (claimed, so nobody else uses it meanwhile) and the text to send."""
        self._expire()
        last = messages[-1] if messages else {}
        found: str | None = None
        text = ""
        if last.get("role") == "tool":
            for index in range(len(messages) - 1, -1, -1):
                if messages[index].get("role") == "assistant" and messages[index].get("tool_calls"):
                    with self._state_lock:
                        hit = self._conversations.pop(_calls_key(messages[index]), None)
                    if hit:
                        found = hit[0]
                        text = "\n".join(_codex_lines(messages[index + 1 :]))
                    break
        elif last.get("role") == "user":
            with self._state_lock:
                hit = self._conversations.pop(_history_key(messages[:-1]), None)
            if hit:
                found = hit[0]
                text = _now_line(messages) + "\n".join(_codex_lines([last]))
        if found:
            return found, f"{text}\n\n{_CODEX_REMINDER}"
        with self._state_lock:
            primed = self._pool.pop()[0] if self._pool else None
        self.refill()
        conversation = "\n".join(_codex_lines(messages))
        if primed:
            return primed, f"Instructions for this conversation:\n{_codex_system(messages)}\n\nConversation so far:\n{conversation}\n\n{_CODEX_REMINDER}"
        return self._new_thread(), _codex_prompt(messages)

    def reply(self, messages: list[dict[str, Any]], timeout: float) -> dict[str, Any]:
        """The next assistant message of a conversation, on that conversation's thread. Blocking."""
        thread, text = self._place(messages)
        try:
            message = _codex_message(self._turn(thread, text, timeout))
        except ProviderError:
            self._drop(thread)
            raise
        if message.get("tool_calls"):
            key = _calls_key(message)
        else:
            spoken = strip_markdown(str(message.get("content") or "")).strip()
            key = _history_key([*messages, {"role": "assistant", "content": spoken}])
        with self._state_lock:
            self._conversations[key] = (thread, time.monotonic())
            extra = len(self._conversations) - 50
            dropped = [self._conversations.pop(k)[0] for k in list(self._conversations)[: max(extra, 0)]]
        for old in dropped:
            self._drop(old)
        return message


_codex_server = _CodexServer()
atexit.register(_codex_server.close)


def warm_codex() -> None:
    """Starts the app-server and primes a few threads in the background, so the first question is not a cold one."""
    if codex_executable() is None or _codex_mode() == "exec":
        return
    _codex_server.refill()


def _run_codex(prompt: str, timeout: float) -> str:
    """The model's last message (JSON text) for one self-contained prompt."""
    if _codex_mode() == "exec":
        return _run_codex_exec(prompt, timeout)
    if codex_executable() is None:
        raise ProviderError("Codex CLI is not enabled or not installed.")
    if not _codex_slots.acquire(timeout=2):
        raise ProviderError("Codex CLI is busy.")
    try:
        return _codex_server.ask(prompt, timeout)
    finally:
        _codex_slots.release()


def codex_vision_enabled() -> bool:
    """Prescription photos go to Codex when it is enabled (CODEX_VISION=false keeps the keyed readers)."""
    return (
        codex_executable() is not None
        and _codex_mode() == "server"
        and os.getenv("CODEX_VISION", "true").strip().lower() not in ("0", "false", "no", "off")
    )


def codex_read_image(image: bytes, mime: str, prompt: str, timeout: float) -> str:
    """Codex's reply (JSON text) for one photo. Blocking; raises ProviderError on any failure."""
    if not codex_vision_enabled():
        raise ProviderError("Codex CLI is not enabled for photos.")
    if not _codex_vision_slots.acquire(timeout=2):
        raise ProviderError("Codex CLI is busy reading another photo.")
    suffix = {"image/png": ".png", "image/webp": ".webp"}.get(mime, ".jpg")
    try:
        return _codex_server.read_image(image, suffix, prompt, timeout)
    finally:
        _codex_vision_slots.release()


def _codex_reply(messages: list[dict[str, Any]], timeout: float) -> dict[str, Any]:
    if _codex_mode() == "exec":
        return _codex_message(_run_codex(_codex_prompt(messages), timeout))
    if codex_executable() is None:
        raise ProviderError("Codex CLI is not enabled or not installed.")
    if not _codex_slots.acquire(timeout=2):
        raise ProviderError("Codex CLI is busy.")
    try:
        return _codex_server.reply(messages, timeout)
    finally:
        _codex_slots.release()


class CodexAgent(_Provider):
    name = "Codex CLI"
    timeout = float(os.getenv("CODEX_CLI_TIMEOUT", "60"))

    def key(self) -> str | None:
        return "cli" if codex_executable() else None

    async def step(self, client: httpx.AsyncClient, messages: list[dict[str, Any]], key: str | None = None) -> dict[str, Any]:
        return await asyncio.to_thread(_codex_reply, messages, self.timeout)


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
    # The CLIs on this machine go first when enabled (CLAUDE_CLI_ENABLED, CODEX_CLI_ENABLED); the keyed
    # providers stay as fallback.
    from claude_cli import ClaudeAgent  # imported here: claude_cli builds on this module

    return [p for p in (ClaudeAgent(), CodexAgent(), GeminiAgent(), GroqAgent()) if p.key() is not None]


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
    # Today's doses and the medicine list (see snapshot_text); optional, older apps do not send it.
    snapshot: dict[str, Any] | None = None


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
        {
            "role": "system",
            "content": build_agent_prompt(language, request.now, request.user_name)
            + snapshot_text(request.snapshot, request.now),
        },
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
