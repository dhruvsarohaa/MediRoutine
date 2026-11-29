"""Tests for the optional Codex CLI provider in agent.py. The CLI itself is never run: `_run_codex` is replaced."""

from __future__ import annotations

import asyncio
import json
import os
import sys

import pytest

sys.path.insert(0, os.path.join(os.path.dirname(__file__), ".."))

import agent  # noqa: E402
from ai import ProviderError  # noqa: E402


def step(provider, messages):
    return asyncio.run(provider.step(None, messages))


def fake_cli(monkeypatch, reply):
    seen: list[str] = []

    def run(prompt, timeout):
        seen.append(prompt)
        if isinstance(reply, Exception):
            raise reply
        return reply if isinstance(reply, str) else json.dumps(reply)

    monkeypatch.setenv("CODEX_CLI_MODE", "exec")
    monkeypatch.setattr(agent, "_run_codex", run)
    return seen


def test_disabled_by_default(monkeypatch):
    monkeypatch.delenv("CODEX_CLI_ENABLED", raising=False)
    assert agent.codex_executable() is None
    assert agent.CodexAgent().key() is None
    assert not any(isinstance(p, agent.CodexAgent) for p in agent.agent_providers())


def test_enabled_without_the_cli_installed_is_skipped(monkeypatch):
    monkeypatch.setenv("CODEX_CLI_ENABLED", "true")
    monkeypatch.setenv("CODEX_CLI_PATH", "C:/definitely/not/here/codex.cmd")
    assert agent.codex_executable() is None
    assert agent.CodexAgent().key() is None


def test_enabled_codex_goes_first(monkeypatch, tmp_path):
    exe = tmp_path / "codex.cmd"
    exe.write_text("")
    monkeypatch.setenv("CODEX_CLI_ENABLED", "true")
    monkeypatch.setenv("CODEX_CLI_PATH", str(exe))
    monkeypatch.setenv("GEMINI_API_KEY", "FAKE")
    names = [p.name for p in agent.agent_providers()]
    assert names[0] == "Codex CLI" and "Gemini" in names


def test_plain_answer(monkeypatch):
    fake_cli(monkeypatch, {"answer": "Hello there.", "tool_calls": []})
    message = step(agent.CodexAgent(), [{"role": "system", "content": "sys"}, {"role": "user", "content": "hi"}])
    assert message == {"role": "assistant", "content": "Hello there."}


def test_tool_calls_become_openai_style_calls(monkeypatch):
    fake_cli(
        monkeypatch,
        {"answer": "", "tool_calls": [{"name": "get_today_schedule", "arguments_json": '{"day": "today"}'}]},
    )
    message = step(agent.CodexAgent(), [{"role": "user", "content": "what is due?"}])
    call = message["tool_calls"][0]
    assert call["function"]["name"] == "get_today_schedule"
    assert json.loads(call["function"]["arguments"]) == {"day": "today"}
    assert call["id"].startswith("codex_")
    # The endpoint's own parser accepts it, and drops anything outside the fixed menu.
    assert [c.name for c in agent._parse_calls(message)] == ["get_today_schedule"]


def test_unknown_tool_is_dropped_by_the_endpoint_parser(monkeypatch):
    fake_cli(monkeypatch, {"answer": "", "tool_calls": [{"name": "run_shell", "arguments_json": "{}"}]})
    message = step(agent.CodexAgent(), [{"role": "user", "content": "x"}])
    assert agent._parse_calls(message) == []


@pytest.mark.parametrize(
    "reply",
    ["not json at all", {"answer": "", "tool_calls": []}, ProviderError("Codex CLI timed out after 60 s.")],
)
def test_failures_raise_provider_error_so_the_next_provider_runs(monkeypatch, reply):
    fake_cli(monkeypatch, reply)
    with pytest.raises(ProviderError):
        step(agent.CodexAgent(), [{"role": "user", "content": "hi"}])


def test_prompt_carries_the_conversation_tools_and_safety_rules(monkeypatch):
    seen = fake_cli(monkeypatch, {"answer": "ok", "tool_calls": []})
    messages = [
        {"role": "system", "content": "SYSTEM-PROMPT"},
        {"role": "user", "content": "when is my next dose"},
        {
            "role": "assistant",
            "content": None,
            "tool_calls": [{"id": "c1", "type": "function", "function": {"name": "get_today_schedule", "arguments": "{}"}}],
        },
        {"role": "tool", "tool_call_id": "c1", "content": '{"next": "08:00"}'},
    ]
    step(agent.CodexAgent(), messages)
    prompt = seen[0]
    assert "SYSTEM-PROMPT" in prompt
    assert "User: when is my next dose" in prompt
    assert "get_today_schedule" in prompt and '{"next": "08:00"}' in prompt
    assert "Do not run commands" in prompt


def test_the_cli_is_started_read_only_in_a_scratch_folder(monkeypatch, tmp_path):
    exe = tmp_path / "codex.cmd"
    exe.write_text("")
    monkeypatch.setenv("CODEX_CLI_ENABLED", "true")
    monkeypatch.setenv("CODEX_CLI_PATH", str(exe))
    captured = {}

    class Done:
        returncode = 0
        stderr = ""

    def fake_run(command, **kwargs):
        captured["command"], captured["kwargs"] = command, kwargs
        out = command[command.index("-o") + 1]
        with open(out, "w", encoding="utf-8") as f:
            f.write('{"answer": "ok", "tool_calls": []}')
        return Done()

    monkeypatch.setattr(agent.subprocess, "run", fake_run)
    assert json.loads(agent._run_codex_exec("PROMPT", 5))["answer"] == "ok"
    command = captured["command"]
    assert command[command.index("-s") + 1] == "read-only"
    assert "--ephemeral" in command and command[-1] == "-"
    assert captured["kwargs"]["input"] == "PROMPT"
    assert os.path.basename(captured["kwargs"]["cwd"]) == "cwd"


# MARK: - the long-lived app-server

FAKE_SERVER = r'''
import json, sys
n = 0
turns = {}
def out(m): sys.stdout.write(json.dumps(m) + "\n"); sys.stdout.flush()
for line in sys.stdin:
    m = json.loads(line)
    if "id" not in m:
        continue
    method, params = m["method"], m.get("params") or {}
    if method == "initialize":
        out({"id": m["id"], "result": {"userAgent": "fake"}})
    elif method == "thread/start":
        n += 1
        out({"id": m["id"], "result": {"thread": {"id": f"t{n}"}}})
    elif method == "turn/start":
        text = params["input"][0]["text"]
        tid = params["threadId"]
        out({"id": m["id"], "result": {"turn": {"id": "u"}}})
        turns[tid] = turns.get(tid, 0) + 1
        if "CRASH" in text:
            sys.exit(3)
        if "HANG" in text:
            continue
        if "FAIL" in text:
            out({"method": "turn/completed", "params": {"threadId": tid, "turn": {"status": "failed", "error": {"message": "boom"}}}})
            continue
        calls = [{"name": "get_today_schedule", "arguments_json": "{}"}] if "TOOL" in text and "App result" not in text else []
        reply = json.dumps({"answer": "" if calls else "echo " + text, "tool_calls": calls, "thread": tid, "turn": turns[tid], "seen": text})
        out({"method": "item/completed", "params": {"threadId": tid, "item": {"type": "agentMessage", "text": "checking"}}})
        out({"method": "item/completed", "params": {"threadId": tid, "item": {"type": "agentMessage", "text": reply}}})
        out({"method": "turn/completed", "params": {"threadId": tid, "turn": {"status": "completed"}}})
    else:
        out({"id": m["id"], "result": {}})
'''


@pytest.fixture
def server(monkeypatch, tmp_path):
    script = tmp_path / "fake_codex.py"
    script.write_text(FAKE_SERVER, encoding="utf-8")
    if os.name == "nt":
        launcher = tmp_path / "codex.cmd"
        launcher.write_text(f'@"{sys.executable}" "{script}" %*\r\n')
    else:
        launcher = tmp_path / "codex"
        launcher.write_text(f'#!/bin/sh\nexec "{sys.executable}" "{script}" "$@"\n')
        launcher.chmod(0o755)
    monkeypatch.setenv("CODEX_CLI_ENABLED", "true")
    monkeypatch.setenv("CODEX_CLI_PATH", str(launcher))
    monkeypatch.delenv("CODEX_CLI_MODE", raising=False)
    fresh = agent._CodexServer()
    monkeypatch.setattr(agent, "_codex_server", fresh)
    yield fresh
    fresh.close()


def test_server_answers_and_returns_the_last_message(server):
    assert json.loads(agent._run_codex("hello", 10))["answer"] == "echo hello"


def test_server_stays_up_between_questions(server):
    agent._run_codex("one", 10)
    first = server._proc
    assert json.loads(agent._run_codex("two", 10))["answer"] == "echo two"
    assert server._proc is first and first.poll() is None


def test_server_handles_parallel_questions(server):
    from concurrent.futures import ThreadPoolExecutor

    with ThreadPoolExecutor(4) as pool:
        replies = list(pool.map(lambda w: json.loads(agent._run_codex(w, 10))["answer"], ["a", "b", "c", "d"]))
    assert replies == ["echo a", "echo b", "echo c", "echo d"]


def test_failed_turn_raises_provider_error(server):
    with pytest.raises(ProviderError):
        agent._run_codex("FAIL", 10)
    assert json.loads(agent._run_codex("fine", 10))["answer"] == "echo fine"


def test_a_hung_turn_times_out(server):
    with pytest.raises(ProviderError, match="timed out"):
        agent._run_codex("HANG", 1)


def test_a_crashed_server_is_restarted_for_the_next_question(server):
    with pytest.raises(ProviderError):
        agent._run_codex("CRASH", 10)
    assert json.loads(agent._run_codex("again", 10))["answer"] == "echo again"


def test_exec_mode_is_still_available(monkeypatch):
    monkeypatch.setenv("CODEX_CLI_MODE", "exec")
    monkeypatch.setattr(agent, "_run_codex_exec", lambda prompt, timeout: '{"answer": "x", "tool_calls": []}')
    assert agent._run_codex("p", 5) == '{"answer": "x", "tool_calls": []}'


def converse(messages):
    """One agent step through CodexAgent; returns the message and what the fake server saw."""
    seen = {}
    real = agent._CodexServer._turn

    def spy(self, thread, text, timeout):
        raw = real(self, thread, text, timeout)
        if "For now reply with answer" not in text:  # not the background priming of the next thread
            seen.update(json.loads(raw))
        return raw

    original, agent._CodexServer._turn = agent._CodexServer._turn, spy
    try:
        return step(agent.CodexAgent(), messages), seen
    finally:
        agent._CodexServer._turn = original


SYSTEM = {"role": "system", "content": "Prompt. Now: 2026-11-04 09:00. The user's name: Asha. App language: en-IN."}


def wait_for_pool(server, size):
    import time

    for _ in range(100):
        if len(server._pool) >= size:
            return
        time.sleep(0.05)
    raise AssertionError("the pool was not primed")


def test_a_new_conversation_starts_on_a_primed_thread(server, monkeypatch):
    monkeypatch.setenv("CODEX_CLI_WARM_THREADS", "1")
    agent.warm_codex()
    wait_for_pool(server, 1)
    message, seen = converse([SYSTEM, {"role": "user", "content": "hello"}])
    assert seen["turn"] == 2  # the priming turn came first
    assert "Instructions for this conversation" in seen["seen"] and "app actions you can request" not in seen["seen"]
    assert message["content"].startswith("echo")


def test_without_a_primed_thread_the_whole_prompt_is_sent(server, monkeypatch):
    monkeypatch.setenv("CODEX_CLI_WARM_THREADS", "0")
    _, seen = converse([SYSTEM, {"role": "user", "content": "hello"}])
    assert seen["turn"] == 1 and "app actions you can request" in seen["seen"]


def test_tool_results_continue_on_the_same_thread(server, monkeypatch):
    monkeypatch.setenv("CODEX_CLI_WARM_THREADS", "0")
    messages = [SYSTEM, {"role": "user", "content": "what is due TOOL"}]
    first, seen1 = converse(messages)
    assert first["tool_calls"][0]["function"]["name"] == "get_today_schedule"
    call_id = first["tool_calls"][0]["id"]
    messages += [first, {"role": "tool", "tool_call_id": call_id, "content": '{"next": "08:00"}'}]
    second, seen2 = converse(messages)
    assert seen2["thread"] == seen1["thread"] and seen2["turn"] == 2
    assert '{"next": "08:00"}' in seen2["seen"] and "Prompt." not in seen2["seen"]


def test_the_next_question_continues_the_conversation(server, monkeypatch):
    monkeypatch.setenv("CODEX_CLI_WARM_THREADS", "0")
    first, seen1 = converse([SYSTEM, {"role": "user", "content": "hello"}])
    later_system = {"role": "system", "content": SYSTEM["content"].replace("09:00", "09:02")}
    history = [{"role": "user", "content": "hello"}, {"role": "assistant", "content": first["content"]}]
    _, seen2 = converse([later_system, *history, {"role": "user", "content": "and tomorrow?"}])
    assert seen2["thread"] == seen1["thread"]
    assert seen2["seen"].startswith("(Now: 2026-11-04 09:02)") and "User: and tomorrow?" in seen2["seen"]


def test_another_user_never_continues_someone_elses_thread(server, monkeypatch):
    monkeypatch.setenv("CODEX_CLI_WARM_THREADS", "0")
    first, seen1 = converse([SYSTEM, {"role": "user", "content": "hello"}])
    other = {"role": "system", "content": SYSTEM["content"].replace("Asha", "Ravi")}
    history = [{"role": "user", "content": "hello"}, {"role": "assistant", "content": first["content"]}]
    _, seen2 = converse([other, *history, {"role": "user", "content": "and tomorrow?"}])
    assert seen2["thread"] != seen1["thread"] and seen2["turn"] == 1


def test_a_thread_is_claimed_while_it_answers(server, monkeypatch):
    monkeypatch.setenv("CODEX_CLI_WARM_THREADS", "0")
    first, seen1 = converse([SYSTEM, {"role": "user", "content": "hello"}])
    history = [SYSTEM, {"role": "user", "content": "hello"}, {"role": "assistant", "content": first["content"]}]
    _, a = converse([*history, {"role": "user", "content": "one"}])
    _, b = converse([*history, {"role": "user", "content": "two"}])  # same history again: the thread moved on
    assert a["thread"] == seen1["thread"] and b["thread"] != seen1["thread"]


def test_a_crash_forgets_the_threads(server, monkeypatch):
    monkeypatch.setenv("CODEX_CLI_WARM_THREADS", "0")
    converse([SYSTEM, {"role": "user", "content": "hello"}])
    assert server._conversations
    with pytest.raises(ProviderError):
        converse([SYSTEM, {"role": "user", "content": "CRASH"}])
    assert not server._conversations
    message, _ = converse([SYSTEM, {"role": "user", "content": "again"}])
    assert message["content"].startswith("echo")


def test_a_new_snapshot_does_not_break_the_conversation_and_is_sent_fresh(server, monkeypatch):
    monkeypatch.setenv("CODEX_CLI_WARM_THREADS", "0")
    old = {"role": "system", "content": SYSTEM["content"] + agent.snapshot_text({"today_schedule": [{"taken": False}]}, "09:00")}
    first, seen1 = converse([old, {"role": "user", "content": "hello"}])
    new = {"role": "system", "content": SYSTEM["content"] + agent.snapshot_text({"today_schedule": [{"taken": True}]}, "09:05")}
    history = [{"role": "user", "content": "hello"}, {"role": "assistant", "content": first["content"]}]
    _, seen2 = converse([new, *history, {"role": "user", "content": "anything left?"}])
    assert seen2["thread"] == seen1["thread"]
    assert '"taken":true' in seen2["seen"] and "User: anything left?" in seen2["seen"]
