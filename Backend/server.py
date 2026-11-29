"""
MediRoutine memory server: a thin FastAPI wrapper around graphiti-core.

Endpoints
  GET  /health        -> engine status
  POST /add_episode   -> ingest text or JSON into the temporal knowledge graph
  POST /search        -> hybrid (BM25 + embeddings + graph traversal) search, returns facts and nodes
  POST /ai/chat       -> voice-assistant answer (Groq, then Gemini fallback), see ai.py
  POST /ai/transcribe -> speech to text for the voice assistant, see ai.py
  POST /ai/prescription -> read a prescription / medicine box photo, see vision.py

Graph database (GRAPH_DB env var)
  kuzu      (default) embedded database stored in KUZU_PATH; no Docker or separate server needed
  falkordb  FalkorDB at FALKORDB_HOST:FALKORDB_PORT (see docker-compose.yml)

LLM, embeddings and reranking use Google Gemini (GEMINI_API_KEY).
"""

from __future__ import annotations

import json
import logging
import os
from contextlib import asynccontextmanager
from datetime import datetime, timezone
from typing import Any

from dotenv import load_dotenv
from fastapi import FastAPI, HTTPException
from fastapi.middleware.cors import CORSMiddleware
from pydantic import BaseModel, Field

from agent import router as agent_router, warm_codex
from claude_cli import warm_claude
from ai import router as ai_router
from auth import firebase_auth_middleware
from vision import router as vision_router
from graphiti_core import Graphiti
from graphiti_core.cross_encoder.gemini_reranker_client import GeminiRerankerClient
from graphiti_core.edges import EntityEdge
from graphiti_core.embedder.gemini import GeminiEmbedder, GeminiEmbedderConfig
from graphiti_core.llm_client.config import LLMConfig
from graphiti_core.llm_client.gemini_client import GeminiClient
from graphiti_core.nodes import EntityNode, EpisodeType
from graphiti_core.search.search_config_recipes import COMBINED_HYBRID_SEARCH_RRF

load_dotenv()
logging.basicConfig(level=os.getenv("LOG_LEVEL", "INFO"))
log = logging.getLogger("mediroutine.memory")

GEMINI_API_KEY = os.getenv("GEMINI_API_KEY")
# Graphiti's own defaults include gemini-2.5 models, which are closed to new users, so default to the
# model the iOS app already uses. Override any of these in .env.
LLM_MODEL = os.getenv("LLM_MODEL", "gemini-3.8-flash")
LLM_SMALL_MODEL = os.getenv("LLM_SMALL_MODEL", "gemini-3.5-flash-lite")
RERANKER_MODEL = os.getenv("RERANKER_MODEL", LLM_SMALL_MODEL)
EMBEDDING_MODEL = os.getenv("EMBEDDING_MODEL", "gemini-embedding-001")
DEFAULT_GROUP_ID = os.getenv("DEFAULT_GROUP_ID", "mediroutine")
# CORS for the Flutter web app. CORS_ORIGINS is a comma-separated list of exact origins; the regex by
# default allows any localhost / 127.0.0.1 port, since `flutter run -d chrome` picks a random port.
CORS_ORIGINS = [origin.strip() for origin in os.getenv("CORS_ORIGINS", "").split(",") if origin.strip()]
CORS_ORIGIN_REGEX = os.getenv("CORS_ORIGIN_REGEX", r"^https?://(localhost|127\.0\.0\.1)(:\d+)?$")


def make_driver():
    graph_db = os.getenv("GRAPH_DB", "kuzu").lower()
    if graph_db == "falkordb":
        from graphiti_core.driver.falkordb_driver import FalkorDriver

        return FalkorDriver(
            host=os.getenv("FALKORDB_HOST", "localhost"),
            port=int(os.getenv("FALKORDB_PORT", "6379")),
            database=os.getenv("FALKORDB_DATABASE", "mediroutine"),
        )
    if graph_db == "kuzu":
        from graphiti_core.driver.kuzu_driver import KuzuDriver

        path = os.getenv("KUZU_PATH", os.path.join(os.path.dirname(__file__), "data", "mediroutine.kuzu"))
        os.makedirs(os.path.dirname(path), exist_ok=True)
        driver = KuzuDriver(db=path)
        # graphiti-core 0.31.2 reads driver._database when a group_id is passed, but KuzuDriver never sets it.
        # Kuzu is a single embedded database (clone() returns the same driver), so any name is safe here.
        if not hasattr(driver, "_database"):
            driver._database = DEFAULT_GROUP_ID
        return driver
    raise RuntimeError(f"Unsupported GRAPH_DB '{graph_db}'. Use 'kuzu' or 'falkordb'.")


def make_graphiti() -> Graphiti:
    if not GEMINI_API_KEY:
        raise RuntimeError("GEMINI_API_KEY is not set. Copy .env.example to .env and add your key.")
    llm_config = LLMConfig(api_key=GEMINI_API_KEY, model=LLM_MODEL, small_model=LLM_SMALL_MODEL)
    return Graphiti(
        graph_driver=make_driver(),
        llm_client=GeminiClient(config=llm_config),
        embedder=GeminiEmbedder(
            config=GeminiEmbedderConfig(api_key=GEMINI_API_KEY, embedding_model=EMBEDDING_MODEL)
        ),
        cross_encoder=GeminiRerankerClient(config=LLMConfig(api_key=GEMINI_API_KEY, model=RERANKER_MODEL)),
    )


@asynccontextmanager
async def lifespan(app: FastAPI):
    graphiti = make_graphiti()
    await graphiti.build_indices_and_constraints()
    app.state.graphiti = graphiti
    log.info("Graphiti ready (db=%s, llm=%s)", os.getenv("GRAPH_DB", "kuzu"), LLM_MODEL)
    warm_codex()
    warm_claude()
    try:
        yield
    finally:
        await graphiti.close()


app = FastAPI(title="MediRoutine Memory (Graphiti)", version="0.1.0", lifespan=lifespan)
app.add_middleware(
    CORSMiddleware,
    allow_origins=CORS_ORIGINS,
    allow_origin_regex=CORS_ORIGIN_REGEX or None,
    allow_methods=["GET", "POST"],
    allow_headers=["Content-Type", "Authorization"],
)
# Firebase sign-in check, on only when FIREBASE_AUTH_PROJECT is set (backend exposed through a tunnel).
app.middleware("http")(firebase_auth_middleware)


app.include_router(ai_router)
app.include_router(vision_router)
app.include_router(agent_router)


# MARK: - Request / response models


class AddEpisodeRequest(BaseModel):
    # A plain string, or any JSON object/array (stored as a JSON episode).
    content: str | dict[str, Any] | list[Any]
    name: str | None = None
    source_description: str = "MediRoutine iOS app"
    group_id: str | None = None
    # ISO-8601; defaults to now. Graphiti uses this to place facts on its timeline.
    reference_time: datetime | None = None


class AddEpisodeResponse(BaseModel):
    episode_uuid: str
    nodes: list[dict[str, Any]]
    edges: list[dict[str, Any]]


class SearchRequest(BaseModel):
    query: str = Field(min_length=1)
    group_ids: list[str] | None = None
    limit: int = Field(default=10, ge=1, le=50)


class SearchResponse(BaseModel):
    nodes: list[dict[str, Any]]
    edges: list[dict[str, Any]]


# MARK: - Serialization (drops embeddings, which are large and not useful to the client)


def node_dict(node: EntityNode) -> dict[str, Any]:
    return {
        "uuid": node.uuid,
        "name": node.name,
        "summary": node.summary,
        "labels": node.labels,
        "group_id": node.group_id,
        "created_at": node.created_at,
        "attributes": node.attributes,
    }


def edge_dict(edge: EntityEdge) -> dict[str, Any]:
    return {
        "uuid": edge.uuid,
        "name": edge.name,
        "fact": edge.fact,
        "source_node_uuid": edge.source_node_uuid,
        "target_node_uuid": edge.target_node_uuid,
        "group_id": edge.group_id,
        "created_at": edge.created_at,
        "valid_at": edge.valid_at,
        "invalid_at": edge.invalid_at,
        "expired_at": edge.expired_at,
    }


# MARK: - Endpoints


@app.get("/health")
async def health() -> dict[str, str]:
    return {"status": "ok", "graph_db": os.getenv("GRAPH_DB", "kuzu"), "llm_model": LLM_MODEL}


@app.post("/add_episode", response_model=AddEpisodeResponse)
async def add_episode(request: AddEpisodeRequest) -> AddEpisodeResponse:
    graphiti: Graphiti = app.state.graphiti
    is_json = not isinstance(request.content, str)
    body = json.dumps(request.content) if is_json else request.content
    if not body.strip():
        raise HTTPException(status_code=422, detail="content must not be empty")

    reference_time = request.reference_time or datetime.now(timezone.utc)
    try:
        result = await graphiti.add_episode(
            name=request.name or f"episode-{reference_time.isoformat()}",
            episode_body=body,
            source=EpisodeType.json if is_json else EpisodeType.text,
            source_description=request.source_description,
            reference_time=reference_time,
            group_id=request.group_id or DEFAULT_GROUP_ID,
        )
    except Exception as error:  # surface LLM / database failures to the client
        log.exception("add_episode failed")
        raise HTTPException(status_code=502, detail=f"Graphiti add_episode failed: {error}") from error

    return AddEpisodeResponse(
        episode_uuid=result.episode.uuid,
        nodes=[node_dict(n) for n in result.nodes],
        edges=[edge_dict(e) for e in result.edges],
    )


@app.post("/search", response_model=SearchResponse)
async def search(request: SearchRequest) -> SearchResponse:
    graphiti: Graphiti = app.state.graphiti
    config = COMBINED_HYBRID_SEARCH_RRF.model_copy(deep=True)
    config.limit = request.limit
    try:
        results = await graphiti.search_(
            request.query,
            config=config,
            group_ids=request.group_ids or [DEFAULT_GROUP_ID],
        )
    except Exception as error:
        log.exception("search failed")
        raise HTTPException(status_code=502, detail=f"Graphiti search failed: {error}") from error

    return SearchResponse(
        nodes=[node_dict(n) for n in results.nodes],
        edges=[edge_dict(e) for e in results.edges],
    )


if __name__ == "__main__":
    import uvicorn

    uvicorn.run(app, host=os.getenv("HOST", "127.0.0.1"), port=int(os.getenv("PORT", "8000")))
