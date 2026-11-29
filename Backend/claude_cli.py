"""
Optional answers through the Claude Code CLI on the machine hosting this server (the owner's own Claude
login), for the voice assistant and the prescription scanner. Set CLAUDE_CLI_ENABLED=true.

Each `claude -p` process runs in stream-json mode and stays up, so its start (about 5 s) happens before a
question arrives:
  - Voice: a few processes wait ready; a new chat takes one and keeps it for its follow-up steps
    (measured 2026-11-04: about 1.2-2.6 s a turn on a warm process).
  - Scans: two fresh processes read one photo at the same time (the medicines, and the full transcript),
    and are closed afterwards so no scan ever sees another one.
The processes have no tools, no MCP servers, no user settings or hooks, and keep no session on disk.
Anything that fails raises ProviderError, so the next provider (Codex, Gemini, Groq) answers instead.
"""

from __future__ import annotations

import asyncio
import atexit
import base64
import json
import logging
import os
import queue
import shutil
import subprocess
import tempfile
import threading
import time
from pathlib import Path
from typing import Any

import httpx

from agent import (
    _CODEX_REMINDER,
    _CODEX_SCHEMA,
    _calls_key,
    _codex_lines,
    _codex_message,
    _codex_rules,
    _codex_system,
    _history_key,
    _now_line,
    _Provider,
)
from ai import ProviderError, strip_markdown

log = logging.getLogger("mediroutine.claude")


def _on(name: str, default: str = "") -> bool:
    return os.getenv(name, default).strip().lower() in ("1", "true", "yes", "on")


def claude_executable() -> str | None:
    if not _on("CLAUDE_CLI_ENABLED"):
        return None
    explicit = os.getenv("CLAUDE_CLI_PATH", "").strip()
    if explicit:
        return explicit if Path(explicit).exists() else None
    found = shutil.which("claude")
    if found:
        return found
    local = Path.home() / ".local" / "bin" / "claude.exe"
    return str(local) if local.exists() else None


_scratch_dir: str | None = None


def _scratch() -> str:
    global _scratch_dir
    if _scratch_dir is None:
        _scratch_dir = tempfile.mkdtemp(prefix="mr-claude-")
    return _scratch_dir


def _child_env() -> dict[str, str]:
    """This machine's environment without any Claude Code session's own variables. A server started from
    inside a Claude Code session (desktop app or terminal) would otherwise hand the CLI that session's
    account and endpoint, and the CLI then records that account as the logged-in one in ~/.claude.json
    (it happened on 2026-11-04). CLAUDE_CLI_CONFIG_DIR gives the server its own login folder instead."""
    env = {
        k: v
        for k, v in os.environ.items()
        if not (k.startswith(("CLAUDE_CODE_", "CLAUDE_AGENT_SDK_")) or k in ("CLAUDECODE", "CLAUDE_PID", "CLAUDE_EFFORT", "ANTHROPIC_BASE_URL"))
    }
    config = os.getenv("CLAUDE_CLI_CONFIG_DIR", "").strip()
    if config:
        env["CLAUDE_CONFIG_DIR"] = config
    return env


class _Process:
    """One `claude -p` process in stream-json mode: one conversation, or one half of one scan."""

    def __init__(self, exe: str, model: str, system: str, *, schema: dict[str, Any] | None = None, effort: str = "") -> None:
        command = [
            exe, "-p", "--input-format", "stream-json", "--output-format", "stream-json", "--verbose",
            "--model", model, "--tools", "", "--no-session-persistence", "--setting-sources", "",
            "--strict-mcp-config", "--disable-slash-commands", "--system-prompt", system,
        ]  # fmt: skip
        if schema is not None:
            command += ["--json-schema", json.dumps(schema)]
        if effort:
            command += ["--effort", effort]
        try:
            self.proc = subprocess.Popen(
                command, stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, text=True,
                encoding="utf-8", errors="replace", cwd=_scratch(), env=_child_env(), creationflags=getattr(subprocess, "CREATE_NO_WINDOW", 0),
            )  # fmt: skip
        except OSError as error:
            raise ProviderError(f"Claude CLI could not start: {error}") from error
        self.results: queue.Queue[dict[str, Any] | None] = queue.Queue()
        self.made = self.used = time.monotonic()
        self.lock = threading.Lock()
        threading.Thread(target=self._read, daemon=True, name="claude-reader").start()

    def _read(self) -> None:
        assert self.proc.stdout is not None
        for line in self.proc.stdout:
            try:
                message = json.loads(line)
            except ValueError:
                continue
            if isinstance(message, dict) and message.get("type") == "result":
                self.results.put(message)
        self.results.put(None)

    def alive(self) -> bool:
        return self.proc.poll() is None

    def ask(self, content: list[dict[str, Any]], timeout: float) -> dict[str, Any]:
        """Sends one user message and returns the turn's result message. Blocking."""
        if not self.alive() or self.proc.stdin is None:
            raise ProviderError("Claude CLI process has ended.")
        line = json.dumps({"type": "user", "message": {"role": "user", "content": content}})
        try:
            self.proc.stdin.write(line + "\n")
            self.proc.stdin.flush()
        except OSError as error:
            self.close()
            raise ProviderError(f"Claude CLI write failed: {error}") from error
        try:
            result = self.results.get(timeout=timeout)
        except queue.Empty as error:
            self.close()
            raise ProviderError(f"Claude CLI timed out after {timeout:.0f} s.") from error
        if result is None:
            raise ProviderError("Claude CLI stopped.")
        if result.get("is_error") or result.get("subtype") != "success":
            raise ProviderError(f"Claude CLI failed: {str(result.get('result') or result.get('subtype'))[:200]}")
        self.used = time.monotonic()
        return result

    def close(self) -> None:
        if self.alive():
            try:
                if self.proc.stdin:
                    self.proc.stdin.close()
            except OSError:
                pass
            self.proc.terminate()


class _Pool:
    """Processes started in advance, so a question never waits for a process to start."""

    def __init__(self, make: Any, size_env: str, default_size: int) -> None:
        self._make = make
        self._size_env, self._default = size_env, default_size
        self._ready: list[_Process] = []
        self._lock = threading.Lock()

    def size(self) -> int:
        return max(0, int(os.getenv(self._size_env, str(self._default))))

    def take(self) -> _Process:
        max_age = float(os.getenv("CLAUDE_CLI_PROCESS_MAX_AGE", "1800"))
        with self._lock:
            ready = [p for p in self._ready if p.alive() and time.monotonic() - p.made < max_age]
            stale = [p for p in self._ready if p not in ready]
            self._ready = ready
            process = self._ready.pop(0) if self._ready else None
        for p in stale:
            p.close()
        if process is None:
            process = self._make()  # cold: pays the start once
        self.fill()
        return process

    def fill(self) -> None:
        with self._lock:
            missing = self.size() - len(self._ready)
        for _ in range(max(missing, 0)):
            try:
                process = self._make()
            except ProviderError as error:
                log.warning("Claude CLI could not pre-start a process: %s", error)
                return
            with self._lock:
                self._ready.append(process)

    def close(self) -> None:
        with self._lock:
            ready, self._ready = self._ready, []
        for p in ready:
            p.close()


def _need_exe() -> str:
    exe = claude_executable()
    if exe is None:
        raise ProviderError("Claude CLI is not enabled or not installed.")
    return exe


# MARK: - Voice assistant


class _Voice:
    """A conversation keeps its own process; it is found again by the same keys as the Codex threads."""

    def __init__(self) -> None:
        self.pool = _Pool(self._make, "CLAUDE_CLI_WARM_PROCESSES", 2)
        self._conversations: dict[str, _Process] = {}
        self._lock = threading.Lock()

    def _make(self) -> _Process:
        return _Process(
            _need_exe(),
            os.getenv("CLAUDE_CLI_MODEL", "claude-sonnet-5-5"),
            _codex_rules(),
            schema=_CODEX_SCHEMA,
            effort=os.getenv("CLAUDE_CLI_EFFORT", "low"),
        )

    def _expire(self) -> None:
        idle = float(os.getenv("CLAUDE_CLI_THREAD_IDLE", "1200"))
        with self._lock:
            old = [k for k, p in self._conversations.items() if time.monotonic() - p.used > idle or not p.alive()]
            stale = [self._conversations.pop(k) for k in old]
        for p in stale:
            p.close()

    def _place(self, messages: list[dict[str, Any]]) -> tuple[_Process, str]:
        self._expire()
        last = messages[-1] if messages else {}
        if last.get("role") == "tool":
            for index in range(len(messages) - 1, -1, -1):
                if messages[index].get("role") == "assistant" and messages[index].get("tool_calls"):
                    with self._lock:
                        hit = self._conversations.pop(_calls_key(messages[index]), None)
                    if hit is not None and hit.alive():
                        return hit, "\n".join(_codex_lines(messages[index + 1 :])) + f"\n\n{_CODEX_REMINDER}"
                    break
        elif last.get("role") == "user":
            with self._lock:
                hit = self._conversations.pop(_history_key(messages[:-1]), None)
            if hit is not None and hit.alive():
                return hit, _now_line(messages) + "\n".join(_codex_lines([last])) + f"\n\n{_CODEX_REMINDER}"
        conversation = "\n".join(_codex_lines(messages))
        text = f"Instructions for this conversation:\n{_codex_system(messages)}\n\nConversation so far:\n{conversation}\n\n{_CODEX_REMINDER}"
        return self.pool.take(), text

    def reply(self, messages: list[dict[str, Any]], timeout: float) -> dict[str, Any]:
        process, text = self._place(messages)
        try:
            with process.lock:
                result = process.ask([{"type": "text", "text": text}], timeout)
            data = result.get("structured_output")
            message = _codex_message(json.dumps(data) if isinstance(data, dict) else str(result.get("result") or ""))
        except ProviderError:
            process.close()
            raise
        if message.get("tool_calls"):
            key = _calls_key(message)
        else:
            key = _history_key([*messages, {"role": "assistant", "content": strip_markdown(str(message.get("content") or "")).strip()}])
        limit = max(1, int(os.getenv("CLAUDE_CLI_MAX_CONVERSATIONS", "6")))
        with self._lock:
            self._conversations[key] = process
            extra = len(self._conversations) - limit
            dropped = [self._conversations.pop(k) for k in list(self._conversations)[: max(extra, 0)]]
        for p in dropped:
            p.close()
        return message

    def close(self) -> None:
        self.pool.close()
        with self._lock:
            live, self._conversations = list(self._conversations.values()), {}
        for p in live:
            p.close()


# MARK: - Prescription photos


def _second_model() -> str:
    model = os.getenv("CLAUDE_SECOND_MODEL", "claude-sonnet-5-5").strip()
    return "" if model.lower() in ("", "0", "false", "no", "off") else model


class _Scans:
    """Single-use processes per photo, started in advance, all reading at once: the reader (Opus) reads the
    medicines, a second reader (Sonnet) reads them on its own as a check, and one more transcribes."""

    def __init__(self, read_system: str, text_system: str) -> None:
        self.read_system, self.text_system = read_system, text_system
        self.readers = _Pool(lambda: self._make(self.read_system), "CLAUDE_VISION_WARM_PROCESSES", 1)
        self.seconds = _Pool(lambda: self._make(self.read_system, _second_model()), "CLAUDE_VISION_WARM_PROCESSES", 1)
        self.writers = _Pool(lambda: self._make(self.text_system, _second_model()), "CLAUDE_VISION_WARM_PROCESSES", 1)

    def _make(self, system: str, model: str = "") -> _Process:
        return _Process(
            _need_exe(),
            model or os.getenv("CLAUDE_VISION_MODEL", "claude-opus-5-5"),
            system,
            effort=os.getenv("CLAUDE_VISION_EFFORT", "low"),
        )

    def fill(self) -> None:
        self.readers.fill()
        if _second_model():
            self.seconds.fill()
        self.writers.fill()

    def read(
        self, image: bytes, mime: str, read_task: str, text_task: str, timeout: float, page: tuple[bytes, str] | None = None
    ) -> tuple[str, str, str]:
        """(the medicines reply, the second reader's reply, the transcript) for one photo; the second reply
        and the transcript are "" when they failed, are off, or are still busy CLAUDE_SECOND_WAIT seconds
        after the reader finished. [page] is the whole photo for the transcript when [image] is a crop."""

        def picture(data: bytes, kind: str) -> dict[str, Any]:
            return {"type": "image", "source": {"type": "base64", "media_type": kind, "data": base64.b64encode(data).decode()}}

        pictures = {"read": picture(image, mime), "text": picture(*page) if page else picture(image, mime)}
        pictures["second"] = pictures["read"]
        jobs = [("read", self.readers.take(), read_task)]
        if _second_model():
            jobs.append(("second", self.seconds.take(), read_task))
        jobs.append(("text", self.writers.take(), text_task))
        out: dict[str, Any] = {}

        def run(name: str, process: _Process, task: str) -> None:
            started = time.monotonic()
            try:
                result = process.ask([pictures[name], {"type": "text", "text": task}], timeout)
                out[name] = str(result.get("result") or "")
                log.info(
                    "claude scan %s: %.1fs (waited ready %.1fs, api %.1fs, %s output tokens)",
                    name, time.monotonic() - started, started - process.made,
                    (result.get("duration_api_ms") or 0) / 1000, (result.get("usage") or {}).get("output_tokens"),
                )  # fmt: skip
            except ProviderError as error:
                out[name] = error
            finally:
                process.close()

        threads = {job[0]: threading.Thread(target=run, args=job, daemon=True) for job in jobs}
        for t in threads.values():
            t.start()
        threads["read"].join(timeout + 5)
        # The check and the transcript get a short grace after the reader; a slow one is left out (it
        # finishes and closes on its own). If the reader failed, the second reading is waited for in full.
        grace = float(os.getenv("CLAUDE_SECOND_WAIT", "2")) if isinstance(out.get("read"), str) else timeout + 5
        deadline = time.monotonic() + grace
        for name in ("second", "text"):
            if name in threads:
                threads[name].join(max(0.0, deadline - time.monotonic()))
                if threads[name].is_alive():
                    log.info("claude scan %s still busy %.1fs after the reader; left out", name, grace)
        read, second = out.get("read"), out.get("second", "")
        if not isinstance(read, str):
            if not isinstance(second, str) or not second:
                raise read if isinstance(read, ProviderError) else ProviderError("Claude CLI did not read the photo.")
            log.warning("Claude reader failed, the second reader's reading is used: %s", read)
            read, second = second, ""
        if not isinstance(second, str):
            log.warning("Claude second reader failed (the first reading is used alone): %s", second)
            second = ""
        text = out.get("text")
        if not isinstance(text, str):
            log.warning("Claude CLI transcript failed (the medicines are still used): %s", text)
            text = ""
        return read, second, text

    def close(self) -> None:
        self.readers.close()
        self.seconds.close()
        self.writers.close()


_voice = _Voice()
_scans: _Scans | None = None
_scans_lock = threading.Lock()


def _close_all() -> None:
    _voice.close()
    if _scans is not None:
        _scans.close()


atexit.register(_close_all)


def claude_vision_enabled() -> bool:
    return claude_executable() is not None and os.getenv("CLAUDE_VISION", "true").strip().lower() not in ("0", "false", "no", "off")


def setup_scans(read_system: str, text_system: str) -> None:
    """Called by vision.py with its prompts (kept there, next to the other readers' prompts)."""
    global _scans
    with _scans_lock:
        if _scans is None:
            _scans = _Scans(read_system, text_system)


def claude_read_image(
    image: bytes, mime: str, read_task: str, text_task: str, timeout: float, page: tuple[bytes, str] | None = None
) -> tuple[str, str, str]:
    if not claude_vision_enabled() or _scans is None:
        raise ProviderError("Claude CLI is not enabled for photos.")
    return _scans.read(image, mime, read_task, text_task, timeout, page)


def warm_claude() -> None:
    """Starts the ready processes in the background at server start."""
    if claude_executable() is None:
        return

    def run() -> None:
        _voice.pool.fill()
        if claude_vision_enabled() and _scans is not None:
            _scans.fill()
        log.info("Claude CLI processes are ready.")

    threading.Thread(target=run, daemon=True, name="claude-warmup").start()


class ClaudeAgent(_Provider):
    name = "Claude CLI"
    timeout = float(os.getenv("CLAUDE_CLI_TIMEOUT", "45"))

    def key(self) -> str | None:
        return "cli" if claude_executable() else None

    async def step(self, client: httpx.AsyncClient, messages: list[dict[str, Any]], key: str | None = None) -> dict[str, Any]:
        _need_exe()
        return await asyncio.to_thread(_voice.reply, messages, self.timeout)


