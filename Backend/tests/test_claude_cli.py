"""Tests for claude_cli.py and the Claude reader in vision.py. The real CLI is never run: a small fake
`claude` program speaks the same stream-json protocol."""

from __future__ import annotations

import asyncio
import json
import os
import sys
import time

import httpx
import pytest

sys.path.insert(0, os.path.join(os.path.dirname(__file__), ".."))

import agent  # noqa: E402
import claude_cli  # noqa: E402
import vision  # noqa: E402
from ai import ProviderError  # noqa: E402

FAKE_CLAUDE = r'''
import json, os, sys
args = sys.argv[1:]
schema = "--json-schema" in args
system = args[args.index("--system-prompt") + 1]
turns = 0
def out(m): sys.stdout.write(json.dumps(m) + "\n"); sys.stdout.flush()
for line in sys.stdin:
    content = json.loads(line)["message"]["content"]
    text = "\n".join(c.get("text", "") for c in content if c.get("type") == "text")
    image = any(c.get("type") == "image" for c in content)
    turns += 1
    if "CRASH" in text:
        sys.exit(3)
    if "HANG" in text:
        continue
    if "FAIL" in text:
        out({"type": "result", "subtype": "success", "is_error": True, "result": "boom"})
        continue
    if image and "transcribe" in system:
        out({"type": "result", "subtype": "success", "result": "Dr. A\nTab Telma 40 1-0-0"})
        continue
    if image:
        second = args[args.index("--model") + 1] == os.environ.get("FAKE_SECOND_MODEL", "claude-sonnet-5-5")
        if second and "SLOW" in os.environ.get("FAKE_SECOND", ""):
            import time
            time.sleep(4)
        meds = ("MED: Telma | Telma | 40 mg | tablet | Anytime | 1-0-0 | 30 days | | 0.9 |\n"
                "MED: Glycomet GP1 | Glycmet GP1 |  | tablet | After food | 1-0-1 | 30 days | | 0.6 | second letter unclear")
        if second and "DISAGREE" in os.environ.get("FAKE_SECOND", ""):
            meds = meds.replace("Glycomet GP1 | Glycmet", "Glimy M1 | Glimy") + "\nMED: Ecosprin | Ecosprin | 75 mg | tablet | Anytime | 0-1-0 | | | 0.7 |"
        out({"type": "result", "subtype": "success", "result": (
            "RX: yes\nLEGIBILITY: poor\nDOCTOR: Dr. A | Clinic | 4/11/26\nPATIENT: Ramesh | BP | 160/100\n"
            "ADVICE: low salt\n" + meds)})
        continue
    calls = [{"name": "get_today_schedule", "arguments_json": "{}"}] if "TOOL" in text and "App result" not in text else []
    out({"type": "assistant", "message": {}})
    out({"type": "result", "subtype": "success", "result": "",
         "structured_output": {"answer": "" if calls else "echo " + text, "tool_calls": calls,
                               "pid": os.getpid(), "turn": turns, "seen": text}})
'''


@pytest.fixture
def fake(monkeypatch, tmp_path):
    script = tmp_path / "fake_claude.py"
    script.write_text(FAKE_CLAUDE, encoding="utf-8")
    if os.name == "nt":
        launcher = tmp_path / "claude.cmd"
        launcher.write_text(f'@"{sys.executable}" "{script}" %*\r\n')
    else:
        launcher = tmp_path / "claude"
        launcher.write_text(f'#!/bin/sh\nexec "{sys.executable}" "{script}" "$@"\n')
        launcher.chmod(0o755)
    monkeypatch.setenv("CLAUDE_CLI_ENABLED", "true")
    monkeypatch.setenv("CLAUDE_CLI_PATH", str(launcher))
    monkeypatch.setenv("CLAUDE_CLI_WARM_PROCESSES", "1")
    monkeypatch.setenv("CLAUDE_VISION_WARM_PROCESSES", "1")
    voice = claude_cli._Voice()
    scans = claude_cli._Scans(vision.CLAUDE_READ_RULES, vision.CLAUDE_TEXT_RULES)
    monkeypatch.setattr(claude_cli, "_voice", voice)
    monkeypatch.setattr(claude_cli, "_scans", scans)
    yield voice
    voice.close()
    scans.close()


SYSTEM = {"role": "system", "content": "Prompt. Now: 2026-11-04 09:00. The user's name: Asha. App language: en-IN."}


def step(messages):
    return asyncio.run(claude_cli.ClaudeAgent().step(None, messages))


def converse(messages):
    """One step, plus what the fake reported (its process id, turn number and the text it saw)."""
    real = claude_cli._Process.ask
    box = {}

    def spy(self, content, timeout):
        result = real(self, content, timeout)
        if isinstance(result.get("structured_output"), dict):
            box.update(result["structured_output"])
        return result

    claude_cli._Process.ask = spy
    try:
        return step(messages), box
    finally:
        claude_cli._Process.ask = real


def test_disabled_by_default(monkeypatch):
    monkeypatch.delenv("CLAUDE_CLI_ENABLED", raising=False)
    assert claude_cli.claude_executable() is None
    assert not any(p.name == "Claude CLI" for p in agent.agent_providers())


def test_enabled_claude_goes_first(fake, monkeypatch):
    monkeypatch.setenv("GEMINI_API_KEY", "FAKE")
    names = [p.name for p in agent.agent_providers()]
    assert names[0] == "Claude CLI" and "Gemini" in names


def test_the_process_is_lean_and_has_no_tools(fake):
    process = fake._make()
    try:
        command = process.proc.args
        for flag in ("--tools", "--no-session-persistence", "--setting-sources", "--strict-mcp-config", "--json-schema"):
            assert flag in command
        assert command[command.index("--tools") + 1] == "" and command[command.index("--setting-sources") + 1] == ""
    finally:
        process.close()


def test_a_new_chat_uses_a_started_process_and_sends_the_instructions(fake):
    fake.pool.fill()
    message, seen = converse([SYSTEM, {"role": "user", "content": "hello"}])
    assert message["content"].startswith("echo")
    assert seen["turn"] == 1 and "Instructions for this conversation" in seen["seen"] and "Prompt." in seen["seen"]


def test_tool_results_and_the_next_question_stay_on_the_same_process(fake):
    messages = [SYSTEM, {"role": "user", "content": "what is due TOOL"}]
    first, seen1 = converse(messages)
    assert first["tool_calls"][0]["function"]["name"] == "get_today_schedule"
    messages += [first, {"role": "tool", "tool_call_id": first["tool_calls"][0]["id"], "content": '{"next": "08:00"}'}]
    second, seen2 = converse(messages)
    assert seen2["pid"] == seen1["pid"] and seen2["turn"] == 2 and "Prompt." not in seen2["seen"]
    history = [{"role": "user", "content": "what is due TOOL"}, {"role": "assistant", "content": second["content"]}]
    later = {"role": "system", "content": SYSTEM["content"].replace("09:00", "09:03")}
    _, seen3 = converse([later, *history, {"role": "user", "content": "and tomorrow?"}])
    assert seen3["pid"] == seen1["pid"] and seen3["seen"].startswith("(Now: 2026-11-04 09:03)")


def test_another_user_gets_another_process(fake):
    first, seen1 = converse([SYSTEM, {"role": "user", "content": "hello"}])
    other = {"role": "system", "content": SYSTEM["content"].replace("Asha", "Ravi")}
    history = [{"role": "user", "content": "hello"}, {"role": "assistant", "content": first["content"]}]
    _, seen2 = converse([other, *history, {"role": "user", "content": "and tomorrow?"}])
    assert seen2["pid"] != seen1["pid"] and seen2["turn"] == 1


def test_a_failed_turn_raises_and_the_next_chat_still_works(fake):
    with pytest.raises(ProviderError):
        step([SYSTEM, {"role": "user", "content": "FAIL"}])
    with pytest.raises(ProviderError):
        step([SYSTEM, {"role": "user", "content": "CRASH"}])
    assert step([SYSTEM, {"role": "user", "content": "fine"}])["content"].startswith("echo")


def test_a_hung_turn_times_out(fake, monkeypatch):
    monkeypatch.setattr(claude_cli.ClaudeAgent, "timeout", 1.0)
    with pytest.raises(ProviderError, match="timed out"):
        step([SYSTEM, {"role": "user", "content": "HANG"}])


def test_old_conversations_are_closed(fake, monkeypatch):
    monkeypatch.setenv("CLAUDE_CLI_MAX_CONVERSATIONS", "1")
    converse([SYSTEM, {"role": "user", "content": "one"}])
    converse([SYSTEM, {"role": "user", "content": "two"}])
    assert len(fake._conversations) == 1


# MARK: - prescription photos


IMG = b"\xff\xd8\xff" + b"0" * 2000


def test_parse_claude_reading():
    text = "- RX: yes\n**MED: Dolo | Dolo | 650 | tablet | Anytime | SOS |  | fever | 0.95 |**\nLEGIBILITY: clear\nnoise line"
    out = vision.parse_claude_reading(text.replace("**", ""), " line one \n")
    assert out["is_prescription"] is True and out["legibility"] == "clear" and out["transcript"] == "line one"
    assert out["medicines"][0]["name"] == "Dolo" and out["medicines"][0]["needs_check"] is False
    assert out["medicines"][0]["dosage"] == "650" and out["medicines"][0]["notes"] == "fever"


def test_the_brand_and_what_was_written_are_both_kept():
    out = vision.parse_claude_reading("MED: Levolin | Lerolin | 3 ml | syrup | Anytime | TDS | 5 days | | 0.8 | L or C", "")
    med = out["medicines"][0]
    assert med["name"] == "Levolin" and med["dosage"] == "3 ml" and med["notes"] == "Written: Lerolin"
    with pytest.raises(ProviderError):
        vision.parse_claude_reading("I cannot read this photo.", "")


def test_claude_reads_the_photo_with_three_processes(fake):
    out = asyncio.run(vision.claude_read(IMG, "image/jpeg", "prescription"))
    assert out["method"] == "claude"
    assert [m["name"] for m in out["medicines"]] == ["Telma", "Glycomet GP1"]
    assert out["medicines"][0]["slots"] == ["morning"]  # parsed from 1-0-0 in code
    assert out["medicines"][1]["notes"] == "Written: Glycmet GP1"
    assert out["doctor_name"] == "Dr. A" and out["patient_name"] == "Ramesh" and out["legibility"] == "poor"
    assert "Tab Telma 40" in out["transcript"]


def test_when_both_readers_agree_half_the_doubt_goes(fake):
    out = asyncio.run(vision.claude_read(IMG, "image/jpeg", "prescription"))
    telma, glycomet = out["medicines"]
    assert telma["confidence"] == 0.95 and not telma["needs_check"]
    assert glycomet["confidence"] == 0.8 and glycomet["needs_check"] and "unclear" in glycomet["check_reason"]
    assert out["warnings"] == []


def test_when_the_readers_disagree_the_medicine_is_checked(fake, monkeypatch):
    monkeypatch.setenv("FAKE_SECOND", "DISAGREE")
    out = asyncio.run(vision.claude_read(IMG, "image/jpeg", "prescription"))
    telma, glycomet = out["medicines"]
    assert telma["confidence"] == 0.95
    assert glycomet["confidence"] == 0.6 and glycomet["needs_check"] and "Second reader" in glycomet["check_reason"]
    assert "did not find" in glycomet["check_reason"]  # 'Glimy M1' is too unlike to be the same medicine
    assert ["Glimy M1" in w for w in out["warnings"]] == [True, False] and "Ecosprin" in out["warnings"][1]


def test_the_second_reader_can_be_turned_off(fake, monkeypatch):
    monkeypatch.setenv("CLAUDE_SECOND_MODEL", "off")
    out = asyncio.run(vision.claude_read(IMG, "image/jpeg", "prescription"))
    assert [m["confidence"] for m in out["medicines"]] == [0.9, 0.6]


def test_scan_processes_are_used_once(fake):
    scans = claude_cli._scans
    scans.readers.fill()
    first = scans.readers._ready[0]
    asyncio.run(vision.claude_read(IMG, "image/jpeg", "prescription"))
    time.sleep(0.3)
    assert not first.alive() and first not in scans.readers._ready


def test_read_image_prefers_claude_and_falls_back(monkeypatch):
    monkeypatch.setenv("GEMINI_API_KEY", "FAKE_GEMINI_KEY_FOR_TESTS")
    monkeypatch.delenv("GROQ_API_KEY", raising=False)
    monkeypatch.delenv("MISTRAL_API_KEY", raising=False)
    monkeypatch.setattr(vision, "codex_vision_enabled", lambda: False)
    monkeypatch.setattr(vision, "claude_vision_enabled", lambda: True)
    calls = []

    def failing(*args):
        calls.append("claude")
        raise ProviderError("Claude CLI timed out after 45 s.")

    monkeypatch.setattr(vision, "claude_read_image", failing)
    reading = {"is_prescription": True, "legibility": "clear", "medicines": [{"name": "Metformin", "dosage": "500 mg"}], "warnings": []}

    def handler(request):
        return httpx.Response(200, json={"candidates": [{"content": {"parts": [{"text": json.dumps(reading)}]}}]})

    async def go():
        async with httpx.AsyncClient(transport=httpx.MockTransport(handler)) as c:
            return await vision.read_image(c, IMG, "image/jpeg", "prescription")

    out = asyncio.run(go())
    assert calls == ["claude"] and out["method"] != "claude" and out["medicines"][0]["name"] == "Metformin"


def test_the_cli_never_gets_the_parent_sessions_account(monkeypatch, tmp_path):
    monkeypatch.setenv("CLAUDE_CODE_USER_EMAIL", "someone@example.com")
    monkeypatch.setenv("CLAUDE_CODE_ACCOUNT_UUID", "abc")
    monkeypatch.setenv("ANTHROPIC_BASE_URL", "http://127.0.0.1:1")
    monkeypatch.setenv("CLAUDECODE", "1")
    monkeypatch.setenv("CLAUDE_CLI_CONFIG_DIR", str(tmp_path))
    env = claude_cli._child_env()
    assert not any(k.startswith("CLAUDE_CODE_") for k in env)
    assert "ANTHROPIC_BASE_URL" not in env and "CLAUDECODE" not in env
    assert env["CLAUDE_CONFIG_DIR"] == str(tmp_path) and "PATH" in {k.upper() for k in env}


def test_a_slow_second_reader_is_left_out(fake, monkeypatch):
    monkeypatch.setenv("FAKE_SECOND", "SLOW")
    monkeypatch.setenv("CLAUDE_SECOND_WAIT", "0.5")
    claude_cli._scans.fill()
    time.sleep(3)  # the processes are started, as in the server
    started = time.monotonic()
    out = asyncio.run(vision.claude_read(IMG, "image/jpeg", "prescription"))
    assert time.monotonic() - started < 3.5
    assert [m["confidence"] for m in out["medicines"]] == [0.9, 0.6]


def _page_photo(shadow: bool) -> bytes:
    """A white page with three lines of 'writing' in the middle, and a dark shadow at the right edge."""
    import io

    from PIL import Image, ImageDraw

    page = Image.new("RGB", (900, 1600), (235, 235, 230))
    draw = ImageDraw.Draw(page)
    for row in range(3):
        y = 500 + row * 90
        for x in range(250, 650, 40):
            draw.line([(x, y), (x + 25, y + 30), (x + 35, y)], fill=(30, 40, 120), width=4)
    if shadow:
        draw.rectangle([780, 1100, 900, 1600], fill=(40, 40, 40))
    out = io.BytesIO()
    page.save(out, "JPEG")
    return out.getvalue()


def test_the_photo_is_cropped_to_the_writing():
    import io

    from PIL import Image

    crop = vision.crop_to_writing(_page_photo(shadow=True))
    assert crop is not None
    image = Image.open(io.BytesIO(crop)).convert("L")
    assert 1000 < max(image.size) <= 1400 and image.width > image.height  # the writing, enlarged (at most 2.5x)
    right_edge = [image.getpixel((image.width - 1, y)) for y in range(image.height)]
    assert min(right_edge) > 150  # the shadow at the page's edge is not in it


def test_photos_that_cannot_be_cropped_are_sent_as_they_are():
    assert vision.crop_to_writing(IMG) is None  # not a picture PIL can open
    blank = _page_photo(shadow=False)
    from PIL import Image
    import io

    empty = io.BytesIO()
    Image.new("RGB", (600, 800), "white").save(empty, "JPEG")
    assert vision.crop_to_writing(empty.getvalue()) is None
    assert vision.crop_to_writing(blank) is not None
