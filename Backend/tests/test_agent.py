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
