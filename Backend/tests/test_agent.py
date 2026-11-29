"""Tests for agent.py (POST /ai/agent). No network, no real keys: the providers are replaced."""

from __future__ import annotations

import json
import os
import sys

import pytest
from fastapi import FastAPI
from fastapi.testclient import TestClient

sys.path.insert(0, os.path.join(os.path.dirname(__file__), ".."))

import agent  # noqa: E402
from ai import ProviderError  # noqa: E402


class FakeProvider:
    def __init__(self, replies, name="Fake"):
        self.replies = list(replies)
        self.name = name
        self.seen: list[list[dict]] = []

    def key(self):
        return "FAKE"

    async def step(self, client, messages):
        self.seen.append(messages)
        reply = self.replies.pop(0)
        if isinstance(reply, Exception):
            raise reply
        return reply


@pytest.fixture
def client():
    app = FastAPI()
    app.include_router(agent.router)
    return TestClient(app)


def use(monkeypatch, *providers):
    monkeypatch.setattr(agent, "agent_providers", lambda: list(providers))


def call(name, args, id_="c1"):
    return {"id": id_, "type": "function", "function": {"name": name, "arguments": json.dumps(args)}}


def test_tool_call_is_returned_with_message_to_echo(client, monkeypatch):
    fake = FakeProvider([{"content": None, "tool_calls": [call("get_today_schedule", {})]}])
    use(monkeypatch, fake)
    r = client.post("/ai/agent", json={"messages": [{"role": "user", "content": "what is left today?"}], "user_name": "Ayush"})
    assert r.status_code == 200
    body = r.json()
    assert body["answer"] is None
    assert body["tool_calls"] == [{"id": "c1", "name": "get_today_schedule", "arguments": {}}]
    assert body["assistant_message"]["tool_calls"][0]["function"]["name"] == "get_today_schedule"
    system = fake.seen[0][0]
    assert system["role"] == "system" and "Ayush" in system["content"]


def test_unknown_tools_are_dropped_and_answer_markdown_stripped(client, monkeypatch):
    use(monkeypatch, FakeProvider([{"content": "**Done.** All good", "tool_calls": [call("delete_everything", {})]}]))
    r = client.post("/ai/agent", json={"messages": [{"role": "user", "content": "hi"}]})
    assert r.json()["tool_calls"] == []
    assert r.json()["answer"] == "Done. All good"


def test_tool_results_are_passed_back(client, monkeypatch):
    fake = FakeProvider([{"content": "Vitamin D is marked as taken."}])
    use(monkeypatch, fake)
    messages = [
        {"role": "user", "content": "mark vitamin d"},
        {"role": "assistant", "content": None, "tool_calls": [call("mark_dose", {"dose_id": "d2", "taken": True})]},
        {"role": "tool", "tool_call_id": "c1", "content": '{"status": "done"}'},
    ]
    r = client.post("/ai/agent", json={"messages": messages})
    assert r.json()["answer"] == "Vitamin D is marked as taken."
    assert fake.seen[0][-1] == {"role": "tool", "tool_call_id": "c1", "content": '{"status": "done"}'}


def test_emergency_is_answered_without_a_model(client, monkeypatch):
    fake = FakeProvider([])
    use(monkeypatch, fake)
    r = client.post("/ai/agent", json={"messages": [{"role": "user", "content": "I have chest pain"}]})
    assert r.json()["is_emergency"] is True
    assert "112" in r.json()["answer"]
    assert fake.seen == []


def test_falls_back_to_the_next_provider(client, monkeypatch):
    use(
        monkeypatch,
        FakeProvider([ProviderError("Groq returned an error (429): limit")], "Groq"),
        FakeProvider([{"content": "From Gemini."}], "Gemini"),
    )
    r = client.post("/ai/agent", json={"messages": [{"role": "user", "content": "hello"}]})
    assert r.json()["answer"] == "From Gemini."


def test_no_provider_and_all_failing(client, monkeypatch):
    use(monkeypatch)
    assert client.post("/ai/agent", json={"messages": [{"role": "user", "content": "hi"}]}).status_code == 503
    use(monkeypatch, FakeProvider([ProviderError("down")]))
    assert client.post("/ai/agent", json={"messages": [{"role": "user", "content": "hi"}]}).status_code == 502


def test_every_tool_has_a_valid_schema():
    names = [t["function"]["name"] for t in agent.TOOLS]
    assert len(names) == len(set(names))
    for t in agent.TOOLS:
        params = t["function"]["parameters"]
        assert params["type"] == "object"
        assert set(params["required"]) <= set(params["properties"])


def test_diet_tools_are_on_the_menu_and_the_prompt_has_the_safety_rules():
    names = {t["function"]["name"] for t in agent.TOOLS}
    assert {"get_diet_plans", "get_health_profile", "save_diet_plan", "update_diet_meal", "open_diet_plan"} <= names
    prompt = agent.build_agent_prompt("en-IN", "now", "Asha")
    assert "two or three short questions" in prompt
    assert "Never suggest medicines, supplements" in prompt
    assert "estimates" in prompt


def test_a_save_diet_plan_call_is_passed_to_the_app(client, monkeypatch):
    plan = {"title": "Protein-rich vegetarian plan", "member_name": "Asha", "meals": [{"name": "Breakfast", "items": ["2 besan chilla"], "kcal": 300, "protein_g": 14}]}
    use(monkeypatch, FakeProvider([{"content": None, "tool_calls": [call("save_diet_plan", plan)]}]))
    r = client.post("/ai/agent", json={"messages": [{"role": "user", "content": "yes that is all, make it"}]})
    body = r.json()
    assert body["tool_calls"][0]["name"] == "save_diet_plan"
    assert body["tool_calls"][0]["arguments"]["meals"][0]["protein_g"] == 14


def test_gemini_gets_unsigned_earlier_tool_calls_as_text():
    msgs = [
        {"role": "user", "content": "q"},
        {"role": "assistant", "content": None, "tool_calls": [call("get_health_profile", {})]},
        {"role": "tool", "tool_call_id": "c1", "content": '{"name": "Asha"}'},
    ]
    out = agent._without_unsigned_tool_calls(msgs)
    assert "tool_calls" not in out[1] and "get_health_profile" in out[1]["content"]
    assert out[2]["role"] == "user" and "Asha" in out[2]["content"]
    signed = dict(call("get_health_profile", {}), extra_content={"google": {"thought_signature": "sig"}})
    msgs[1] = {"role": "assistant", "content": None, "tool_calls": [signed]}
    assert agent._without_unsigned_tool_calls(msgs) == msgs


def test_gemini_signature_is_kept_in_the_message_sent_back(client, monkeypatch):
    raw = dict(call("get_diet_plans", {}), extra_content={"google": {"thought_signature": "sig"}})
    use(monkeypatch, FakeProvider([{"content": None, "tool_calls": [raw]}]))
    r = client.post("/ai/agent", json={"messages": [{"role": "user", "content": "show my plan"}]})
    sent_back = r.json()["assistant_message"]["tool_calls"][0]
    assert sent_back["extra_content"] == {"google": {"thought_signature": "sig"}}



def test_the_app_snapshot_reaches_the_system_prompt(client, monkeypatch):
    fake = FakeProvider([{"content": "Amlodipine at 9 pm is still due."}])
    use(monkeypatch, fake)
    snapshot = {"today_schedule": [{"id": "d1", "time": "21:00", "medicine": "Amlodipine 5 mg", "taken": False}], "medicines": []}
    r = client.post(
        "/ai/agent",
        json={"messages": [{"role": "user", "content": "what is left today?"}], "now": "Wed 4 Nov 2026, 18:00", "snapshot": snapshot},
    )
    assert r.status_code == 200
    system = fake.seen[0][0]["content"]
    assert agent.SNAPSHOT_MARKER in system and "Amlodipine 5 mg" in system and "without calling" in system


def test_without_a_snapshot_the_prompt_is_unchanged(client, monkeypatch):
    fake = FakeProvider([{"content": "ok"}])
    use(monkeypatch, fake)
    client.post("/ai/agent", json={"messages": [{"role": "user", "content": "hi"}]})
    assert agent.SNAPSHOT_MARKER not in fake.seen[0][0]["content"]


def test_a_huge_snapshot_is_left_out():
    big = {"medicines": [{"name": "x" * 100}] * 500}
    assert agent.snapshot_text(big, "now") == ""
    assert agent.snapshot_text({"medicines": []}, "now").startswith(agent.SNAPSHOT_MARKER)
