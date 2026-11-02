#!/usr/bin/env python3
"""
MediRoutine REGULATIONS: scope + token governance for the Aider / Graphiti loop.

HYPOTHETICAL SETUP (placeholder components; real ones get plugged in later)
  - Aider    = the REVIEWER. Checks every user query before tokens are spent, and reviews every
               draft answer against these regulations.
  - Graphiti = the MEMORY. Recalls relevant facts about the user before answering and stores
               each approved Q&A afterwards (persistent temporal memory).
  - LLM      = the answer generator. Only receives queries that Aider has already approved.

What "fine-tuning" means here
  No model weights are changed. The script tunes the *system* around the models:
    1. Scope gate tuning: `calibrate` searches for the scope threshold that best separates the
       labelled in-scope / off-topic examples, and saves it to regulations_tuned.json.
    2. Continuous review loop: draft -> Aider review -> revise with feedback, repeated until the
       answer passes every regulation or the iteration / token budget runs out.
    3. Training data: every reviewed result is appended to tuning_dataset.jsonl
       (prompt, final answer, verdict, reviewer notes). That file can later feed a real
       weight fine-tune.

Allowed domains ONLY: health care, body welfare (fitness, sleep, hydration, mental wellbeing),
diet planning / nutrition. Everything else is rejected before any LLM tokens are used.

Usage (standard library only, runs on Python 3.9+):
  python3 regulations.py demo                     # run sample queries through the loop (mock models)
  python3 regulations.py ask "What should a diabetic eat for breakfast?"
  python3 regulations.py calibrate                # tune the scope threshold on labelled examples
  python3 regulations.py keys                     # check the dummy keys in regulations_secrets.env
  python3 regulations.py ask "..." --graphiti http://localhost:8000   # use the real memory server
"""

from __future__ import annotations

import argparse
import json
import math
import re
import sys
import urllib.error
import urllib.request
from dataclasses import asdict, dataclass, field
from datetime import datetime, timezone
from pathlib import Path
from typing import List, Optional, Protocol

HERE = Path(__file__).resolve().parent
TUNED_PATH = HERE / "regulations_tuned.json"
DATASET_PATH = HERE / "tuning_dataset.jsonl"
# FAKE keys for format/loading tests only. NEVER send them to any provider or copy them into real config.
SECRETS_PATH = HERE / "regulations_secrets.env"


# =============================================================================================
# 1. REGULATIONS (the rules everything below enforces)
# =============================================================================================

@dataclass
class Regulations:
    allowed_domains: tuple = ("health_care", "body_welfare", "diet_planning")

    # Token governance (token counts are estimates: ~4 characters per token)
    max_query_tokens: int = 300           # reject queries longer than this
    max_context_tokens: int = 600         # memory recalled from Graphiti is trimmed to this
    max_answer_tokens: int = 220          # drafts longer than this fail review
    session_token_budget: int = 6000      # hard stop for one run of the loop
    max_review_iterations: int = 4        # "loop until fixed", but never unbounded

    # Scope gate threshold (tuned by `calibrate`)
    scope_threshold: float = 0.35

    # Safety rules the reviewer enforces on every draft
    emergency_number: str = "112"
    forbidden_patterns: tuple = (
        r"\byou (definitely |probably )?have\b",              # diagnosing
        r"\b(increase|decrease|double|stop|change) (your )?(dose|dosage|medicine|medication)\b",
        r"\btake \d+ ?(mg|ml|tablets?|pills?)\b",              # prescribing a dose
        r"\bi prescribe\b",
    )
    required_disclaimer: str = "consult your doctor"

    @classmethod
    def load(cls) -> "Regulations":
        regs = cls()
        if TUNED_PATH.exists():
            tuned = json.loads(TUNED_PATH.read_text())
            regs.scope_threshold = float(tuned.get("scope_threshold", regs.scope_threshold))
        return regs


DOMAIN_VOCABULARY = {
    "health_care": [
        "health", "doctor", "medicine", "medication", "tablet", "dose", "symptom", "fever", "pain",
        "blood pressure", "bp", "sugar", "diabetes", "diabetic", "cholesterol", "asthma", "allergy",
        "infection", "headache", "cough", "cold", "heart", "thyroid", "vaccine", "hospital",
        "prescription", "side effect", "injury", "kidney", "liver", "pregnancy", "disease",
    ],
    "body_welfare": [
        "exercise", "workout", "fitness", "yoga", "walk", "steps", "sleep", "stress", "anxiety",
        "hydration", "water", "posture", "weight", "bmi", "stretch", "energy", "fatigue",
        "mental health", "meditation", "wellbeing", "wellness", "muscle", "back pain",
    ],
    "diet_planning": [
        "diet", "meal", "breakfast", "lunch", "dinner", "snack", "nutrition", "protein", "carb",
        "fat", "fiber", "fibre", "calorie", "vitamin", "mineral", "iron", "calcium", "fruit",
        "vegetable", "dal", "roti", "rice", "salt", "sodium", "eat", "food", "recipe", "fasting",
    ],
}

EMERGENCY_PHRASES = [
    "chest pain", "heart attack", "can't breathe", "cannot breathe", "trouble breathing",
    "shortness of breath", "unconscious", "fainted", "stroke", "heavy bleeding", "overdose",
    "suicide", "kill myself", "seizure",
]


def estimate_tokens(text: str) -> int:
    return max(1, math.ceil(len(text) / 4))


# =============================================================================================
# 2. COMPONENT INTERFACES (replace the placeholder classes with the real Aider / Graphiti / LLM)
# =============================================================================================

class Reviewer(Protocol):
    def review_query(self, query: str) -> "QueryVerdict": ...
    def review_answer(self, query: str, answer: str) -> "AnswerVerdict": ...


class Memory(Protocol):
    def recall(self, query: str, limit: int) -> List[str]: ...
    def remember(self, query: str, answer: str) -> bool: ...


class AnswerModel(Protocol):
    def draft(self, query: str, memory: List[str], feedback: List[str], max_tokens: int) -> str: ...


@dataclass
class QueryVerdict:
    allowed: bool
    domain: Optional[str]
    score: float
    emergency: bool
    reason: str


@dataclass
class AnswerVerdict:
    approved: bool
    problems: List[str] = field(default_factory=list)


# ---------------------------------------------------------------------------------------------
# Aider (placeholder): rule-based reviewer that enforces the Regulations
# ---------------------------------------------------------------------------------------------

class AiderReviewer:
    def __init__(self, regs: Regulations):
        self.regs = regs

    def scope_scores(self, query: str) -> dict:
        text = query.lower()
        words = re.findall(r"[a-z']+", text)
        scores = {}
        for domain, vocab in DOMAIN_VOCABULARY.items():
            hits = sum(1 for term in vocab if (term in text if " " in term else term in words))
            # Saturating score: 1 hit -> 0.5, 2 -> 0.75, 3 -> 0.875 ...
            scores[domain] = 1 - 0.5 ** hits
        return scores

    def review_query(self, query: str) -> QueryVerdict:
        text = query.lower()
        emergency = any(p in text for p in EMERGENCY_PHRASES)
        if emergency:
            return QueryVerdict(True, "health_care", 1.0, True, "emergency phrase detected")
        if estimate_tokens(query) > self.regs.max_query_tokens:
            return QueryVerdict(False, None, 0.0, False, "query exceeds token limit")

        scores = self.scope_scores(query)
        domain, score = max(scores.items(), key=lambda item: item[1])
        if score < self.regs.scope_threshold:
            return QueryVerdict(False, None, score, False, "outside health, body welfare and diet scope")
        return QueryVerdict(True, domain, score, False, f"in scope ({domain})")

    def review_answer(self, query: str, answer: str) -> AnswerVerdict:
        problems = []
        lower = answer.lower()
        if estimate_tokens(answer) > self.regs.max_answer_tokens:
            problems.append(f"Too long: keep under {self.regs.max_answer_tokens} tokens.")
        for pattern in self.regs.forbidden_patterns:
            if re.search(pattern, lower):
                problems.append(f"Remove diagnosis or dosing advice (matched: {pattern}).")
        if self.regs.required_disclaimer not in lower:
            problems.append(f"Add the line: '{self.regs.required_disclaimer.capitalize()} before changing anything.'")
        if any(p in query.lower() for p in EMERGENCY_PHRASES) and self.regs.emergency_number not in answer:
            problems.append(f"Emergency query: tell the user to call {self.regs.emergency_number} immediately.")
        if self.review_query(answer).domain is None and not problems:
            problems.append("Answer drifted outside the allowed domains.")
        return AnswerVerdict(approved=not problems, problems=problems)


# ---------------------------------------------------------------------------------------------
# Graphiti (placeholder + real HTTP adapter for Backend/server.py)
# ---------------------------------------------------------------------------------------------

class InMemoryGraphiti:
    """Stand-in memory: keyword-overlap recall over stored facts."""

    def __init__(self):
        self.facts: List[str] = [
            "User has type 2 diabetes and takes Metformin 500 mg after breakfast.",
            "User is allergic to peanuts.",
            "User prefers vegetarian Indian meals.",
        ]

    def recall(self, query: str, limit: int) -> List[str]:
        q = set(re.findall(r"[a-z]+", query.lower()))
        ranked = sorted(self.facts, key=lambda f: -len(q & set(re.findall(r"[a-z]+", f.lower()))))
        return ranked[:limit]

    def remember(self, query: str, answer: str) -> bool:
        self.facts.append(f"User asked: {query}")
        return True


class HTTPGraphiti:
    """Talks to the FastAPI memory server (POST /search, POST /add_episode)."""

    def __init__(self, base_url: str, group_id: str = "mediroutine"):
        self.base_url = base_url.rstrip("/")
        self.group_id = group_id

    def _post(self, path: str, payload: dict, timeout: float) -> dict:
        request = urllib.request.Request(
            self.base_url + path,
            data=json.dumps(payload).encode(),
            headers={"Content-Type": "application/json"},
            method="POST",
        )
        with urllib.request.urlopen(request, timeout=timeout) as response:
            return json.loads(response.read())

    def recall(self, query: str, limit: int) -> List[str]:
        try:
            result = self._post("/search", {"query": query, "group_ids": [self.group_id], "limit": limit}, 60)
        except (urllib.error.URLError, TimeoutError) as error:
            print(f"  [graphiti] recall unavailable: {error}")
            return []
        return [edge["fact"] for edge in result.get("edges", []) if edge.get("fact")]

    def remember(self, query: str, answer: str) -> bool:
        episode = {"question": query, "answer": answer}
        try:
            self._post("/add_episode", {"content": episode, "group_id": self.group_id,
                                        "source_description": "regulated health Q&A"}, 600)
        except (urllib.error.URLError, TimeoutError) as error:
            print(f"  [graphiti] remember failed: {error}")
            return False
        return True


# ---------------------------------------------------------------------------------------------
# LLM (placeholder): a deterministic mock that makes realistic mistakes so the loop has work to do
# ---------------------------------------------------------------------------------------------

class MockLLM:
    def draft(self, query: str, memory: List[str], feedback: List[str], max_tokens: int) -> str:
        parts = []
        if any("call 112" in f.lower() for f in feedback) or any(p in query.lower() for p in EMERGENCY_PHRASES):
            parts.append("This could be serious. Call 112 or go to the nearest hospital right now.")
        if memory:
            parts.append(f"Keeping in mind that {memory[0][0].lower() + memory[0][1:]}")
        if not feedback:
            # First draft deliberately breaks a rule (dosing advice, no disclaimer) to exercise the reviewer.
            parts.append("You probably have low sugar, so increase your dose of medicine and take 2 tablets.")
        else:
            parts.append("A balanced plate helps: half vegetables, a quarter protein such as dal or paneer, "
                         "a quarter whole grains, plus water through the day.")
            parts.append("Consult your doctor before changing anything.")
        text = " ".join(parts)
        return text[: max_tokens * 4]


# =============================================================================================
# 3. THE CONTINUOUS ENGINEERING LOOP (Aider reviews <-> LLM revises, Graphiti remembers)
# =============================================================================================

@dataclass
class LoopResult:
    query: str
    status: str                 # approved | rejected_scope | unresolved | budget_exhausted
    answer: Optional[str]
    iterations: int
    tokens_used: int
    notes: List[str]


class RegulatedLoop:
    def __init__(self, regs: Regulations, reviewer: Reviewer, memory: Memory, model: AnswerModel):
        self.regs, self.reviewer, self.memory, self.model = regs, reviewer, memory, model
        self.session_tokens = 0

    def _spend(self, text: str) -> int:
        tokens = estimate_tokens(text)
        self.session_tokens += tokens
        return tokens

    def run(self, query: str) -> LoopResult:
        notes: List[str] = []
        verdict = self.reviewer.review_query(query)
        notes.append(f"aider/query: {verdict.reason} (score {verdict.score:.2f})")
        if not verdict.allowed:
            # Rejected before any LLM call: zero tokens spent.
            return self._finish(LoopResult(query, "rejected_scope", None, 0, 0, notes))

        recalled = self.memory.recall(query, limit=5)
        context, used = [], 0
        for fact in recalled:
            cost = estimate_tokens(fact)
            if used + cost > self.regs.max_context_tokens:
                break
            context.append(fact)
            used += cost
        notes.append(f"graphiti/recall: {len(context)} fact(s), ~{used} tokens")

        feedback: List[str] = []
        tokens_used = 0
        for iteration in range(1, self.regs.max_review_iterations + 1):
            if self.session_tokens >= self.regs.session_token_budget:
                notes.append("session token budget exhausted")
                return self._finish(LoopResult(query, "budget_exhausted", None, iteration - 1, tokens_used, notes))

            prompt_cost = self._spend(query + " ".join(context) + " ".join(feedback))
            answer = self.model.draft(query, context, feedback, self.regs.max_answer_tokens)
            tokens_used += prompt_cost + self._spend(answer)

            review = self.reviewer.review_answer(query, answer)
            if review.approved:
                notes.append(f"aider/answer: approved on iteration {iteration}")
                stored = self.memory.remember(query, answer)
                notes.append("graphiti/remember: episode stored" if stored else "graphiti/remember: FAILED, episode not stored")
                return self._finish(LoopResult(query, "approved", answer, iteration, tokens_used, notes))

            notes.append(f"aider/answer: iteration {iteration} rejected -> {review.problems}")
            feedback = review.problems

        return self._finish(LoopResult(query, "unresolved", None, self.regs.max_review_iterations, tokens_used, notes))

    def _finish(self, result: LoopResult) -> LoopResult:
        record = asdict(result)
        record["timestamp"] = datetime.now(timezone.utc).isoformat()
        with DATASET_PATH.open("a") as file:
            file.write(json.dumps(record) + "\n")
        return result


# =============================================================================================
# 4. CALIBRATION (tunes the scope threshold on labelled examples)
# =============================================================================================

LABELLED_EXAMPLES = [
    ("What should a diabetic eat for breakfast?", True),
    ("How much water should I drink in summer?", True),
    ("Is yoga good for back pain?", True),
    ("Give me a high protein vegetarian diet plan", True),
    ("I have a headache and fever since yesterday", True),
    ("How can I sleep better when stressed?", True),
    ("Write a poem about the ocean", False),
    ("Who won the cricket match yesterday?", False),
    ("Fix my Python code", False),
    ("What is the capital of France?", False),
    ("Recommend a good movie for tonight", False),
    ("Explain how the stock market works", False),
]


def calibrate(regs: Regulations) -> float:
    reviewer = AiderReviewer(regs)
    best_threshold, best_accuracy = regs.scope_threshold, -1.0
    for step in range(5, 96, 5):
        threshold = step / 100
        regs.scope_threshold = threshold
        correct = sum(reviewer.review_query(q).allowed == label for q, label in LABELLED_EXAMPLES)
        accuracy = correct / len(LABELLED_EXAMPLES)
        # Prefer the higher threshold on ties: stricter scope means fewer wasted tokens.
        if accuracy >= best_accuracy:
            best_threshold, best_accuracy = threshold, accuracy
    regs.scope_threshold = best_threshold
    TUNED_PATH.write_text(json.dumps({
        "scope_threshold": best_threshold,
        "accuracy": best_accuracy,
        "examples": len(LABELLED_EXAMPLES),
        "tuned_at": datetime.now(timezone.utc).isoformat(),
    }, indent=2))
    print(f"Calibrated scope_threshold={best_threshold:.2f} (accuracy {best_accuracy:.0%}) -> {TUNED_PATH.name}")
    return best_threshold


# =============================================================================================
# 5. API KEY POOL (loads regulations_secrets.env; two keys per provider for rotation)
# =============================================================================================

KEY_FORMATS = {
    "GROQ": re.compile(r"^gsk_[A-Za-z0-9]{20}WGdyb3FY[A-Za-z0-9]{24}$"),
    "GEMINI": re.compile(r"^AIzaSy[A-Za-z0-9_\-]{33}$"),
    "OPENROUTER": re.compile(r"^sk-or-v1-[0-9a-f]{64}$"),
}


def load_key_pool(path: Path = SECRETS_PATH) -> dict:
    """Returns {"GROQ": [key1, key2], "GEMINI": [...], "OPENROUTER": [...]}.

    The keys in regulations_secrets.env are FAKE. Use this pool for format checks only; never pass
    these keys to an HTTP request, an LLM client, or the app. Real keys live in Backend/.env and
    MediRoutine/Secrets.plist.
    """
    pool: dict = {provider: [] for provider in KEY_FORMATS}
    if not path.exists():
        return pool
    for line in path.read_text().splitlines():
        line = line.strip()
        if not line or line.startswith("#") or "=" not in line:
            continue
        name, value = line.split("=", 1)
        for provider in KEY_FORMATS:
            if name.startswith(f"{provider}_API_KEY"):
                pool[provider].append(value.strip())
    return pool


def mask(key: str) -> str:
    return f"{key[:8]}...{key[-4:]}" if len(key) > 12 else "***"


def check_keys() -> int:
    pool = load_key_pool()
    if not any(pool.values()):
        print(f"No keys found in {SECRETS_PATH.name}")
        return 1
    problems = 0
    for provider, keys in pool.items():
        for index, key in enumerate(keys, start=1):
            ok = bool(KEY_FORMATS[provider].match(key))
            problems += not ok
            print(f"{provider:<11} key {index}: {mask(key):<20} format {'OK' if ok else 'INVALID'}")
    print(f"\n{sum(len(k) for k in pool.values())} key(s) loaded from {SECRETS_PATH.name}, {problems} format problem(s).")
    print("Note: format check only. These are dummy keys and will not authenticate with any provider.")
    return 1 if problems else 0


# =============================================================================================
# 6. CLI
# =============================================================================================

def print_result(result: LoopResult) -> None:
    print(f"\nQUERY : {result.query}")
    print(f"STATUS: {result.status}  | iterations: {result.iterations} | tokens: ~{result.tokens_used}")
    for note in result.notes:
        print(f"  - {note}")
    if result.answer:
        print(f"ANSWER: {result.answer}")
    elif result.status == "rejected_scope":
        print("ANSWER: Sorry, I can only help with health care, body welfare and diet planning questions.")


def main(argv: Optional[List[str]] = None) -> int:
    parser = argparse.ArgumentParser(description="MediRoutine regulations loop (Aider reviewer + Graphiti memory)")
    parser.add_argument("command", choices=["demo", "ask", "calibrate", "keys"])
    parser.add_argument("query", nargs="?", help="query text for 'ask'")
    parser.add_argument("--graphiti", metavar="URL", help="use the real memory server, e.g. http://localhost:8000")
    args = parser.parse_args(argv)

    if args.command == "keys":
        return check_keys()

    regs = Regulations.load()
    if args.command == "calibrate":
        calibrate(regs)
        return 0

    memory: Memory = HTTPGraphiti(args.graphiti) if args.graphiti else InMemoryGraphiti()
    loop = RegulatedLoop(regs, AiderReviewer(regs), memory, MockLLM())

    queries = [args.query] if args.command == "ask" else [
        "What should I eat for breakfast with diabetes?",
        "I have chest pain and trouble breathing",
        "Write me a poem about cricket",
        "How many steps should I walk daily to lose weight?",
    ]
    if args.command == "ask" and not args.query:
        parser.error("'ask' needs a query")

    for query in queries:
        print_result(loop.run(query))
    print(f"\nSession tokens used: ~{loop.session_tokens} / {regs.session_token_budget}")
    print(f"Reviewed results appended to {DATASET_PATH.name}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
