# Phase 1: Backend API contract

Source: `Backend/server.py` (226 lines, read in full), cross-checked against the live `/openapi.json`. The server's paths were `{'/health': ['get'], '/add_episode': ['post'], '/search': ['post']}`, captured on 2026-11-02.
Labels: **VERIFIED** (read in code or seen in output), **UNVERIFIED**, **ASSUMPTION**.

## Summary

| # | Method | Path | Code | Auth | Live result (fake key) |
|---|---|---|---|---|---|
| 1 | GET | `/health` | `server.py:168-170` | none | **200**, VERIFIED |
| 2 | POST | `/add_episode` | `server.py:173-199` | none | **502** (Gemini rejected the fake key). Validation paths returned **422**, VERIFIED |
| 3 | POST | `/search` | `server.py:202-220` | none | **502** (Gemini rejected the fake key). Validation paths returned **422**, VERIFIED |
| auto | GET | `/docs`, `/openapi.json` | FastAPI defaults, `server.py:102` | none | **200**, VERIFIED |

- **Auth:** none. The code has no auth dependency, header check, or API key on any route (VERIFIED, `server.py:168-220`). Anyone who can reach the port can read and write the memory graph. This is fine for localhost. It must be fixed before any non-local deployment (Phase 7).
- **CORS:** none. `CORSMiddleware` is not used anywhere in `server.py`. Live test: a browser preflight `OPTIONS /search` with `Origin: http://localhost:5000` returned **405 Method Not Allowed** with no `access-control-*` headers, and `GET /health` with an `Origin` header returned no `access-control-allow-origin` (VERIFIED). **Update 2026-11-02:** CORS was added after your approval. Env `CORS_ORIGINS` sets exact origins, and `CORS_ORIGIN_REGEX` defaults to any `localhost` or `127.0.0.1` port. Methods are `GET` and `POST`, the only allowed header is `Content-Type`, and credentials are not allowed. Re-verified live (see `01_backend_run.md` §5).
- **Startup dependency:** the server fails to start, so even `/health` is unavailable, when `GEMINI_API_KEY` is unset (`server.py:77-78`, called from the lifespan at `:92`). Live result: `RuntimeError: GEMINI_API_KEY is not set...` followed by `Application startup failed. Exiting.` (VERIFIED). The key's *validity* is not checked at startup. With a fake key the server started and `/health` returned 200 (VERIFIED).
- **Content type:** JSON in, JSON out (FastAPI and Pydantic models).

## 1. `GET /health`

`server.py:168-170`

Response 200, VERIFIED live:
```json
{"status":"ok","graph_db":"kuzu","llm_model":"gemini-3.8-flash"}
```
| Field | Type | Source |
|---|---|---|
| `status` | string, always `"ok"` | literal, `:170` |
| `graph_db` | string | env `GRAPH_DB`, default `"kuzu"`, `:170` |
| `llm_model` | string | env `LLM_MODEL`, default `"gemini-3.8-flash"`, `:45` |

Note: `/health` does not touch the database or Gemini. It only proves the process is up and startup finished.

## 2. `POST /add_episode`

`server.py:173-199`. Request model `AddEpisodeRequest`, `:108-115`:

| Field | Type | Required | Default | Notes |
|---|---|---|---|---|
| `content` | string, or JSON object, or JSON array | **yes** | — | A non-string value is `json.dumps`'d and stored as a JSON episode (`:176-177, 186`) |
| `name` | string or null | no | `"episode-<reference_time ISO>"` (`:184`) | |
| `source_description` | string | no | `"MediRoutine iOS app"` (`:112`) | |
| `group_id` | string or null | no | env `DEFAULT_GROUP_ID`, default `"mediroutine"` (`:49, 189`) | Namespaces the memory |
| `reference_time` | ISO-8601 datetime or null | no | now, UTC (`:181`) | |

Response model `AddEpisodeResponse`, `:118-121`: `{"episode_uuid": str, "nodes": [Node], "edges": [Edge]}`. Node and Edge shapes are below.

Errors (all VERIFIED live except where noted):
| Case | Status | Body seen |
|---|---|---|
| `content` is blank or whitespace (`:178-179`) | 422 | `{"detail":"content must not be empty"}` |
| `content` missing (Pydantic) | 422 | `{"detail":[{"type":"missing","loc":["body","content"],"msg":"Field required","input":{}}]}` |
| Gemini or DB failure (`:191-193`) | 502 | `{"detail":"Graphiti add_episode failed: "}`. The message was **empty** here because graphiti raised a bare `Exception` after 2 retries. The server log shows the root cause was `400 INVALID_ARGUMENT ... API_KEY_INVALID` |
| Success | 200 | **UNVERIFIED**: needs a real `GEMINI_API_KEY` |

## 3. `POST /search`

`server.py:202-220`. Request model `SearchRequest`, `:124-127`:

| Field | Type | Required | Default | Constraint |
|---|---|---|---|---|
| `query` | string | **yes** | — | `min_length=1` |
| `group_ids` | string[] or null | no | `[DEFAULT_GROUP_ID]` (`:211`) | |
| `limit` | int | no | 10 | `1 ≤ limit ≤ 50` |

The search uses `COMBINED_HYBRID_SEARCH_RRF` (BM25 + embeddings + graph traversal) with `limit` applied (`:205-206`).
Response model `SearchResponse`, `:130-132`: `{"nodes": [Node], "edges": [Edge]}`.

Errors (VERIFIED live):
| Case | Status | Body seen |
|---|---|---|
| `query: ""` | 422 | `{"detail":[{"type":"string_too_short","loc":["body","query"],...,"ctx":{"min_length":1}}]}` |
| `limit: 51` | 422 | `{"detail":[{"type":"less_than_equal","loc":["body","limit"],...,"ctx":{"le":50}}]}` |
| Gemini failure | 502 | `{"detail":"Graphiti search failed: 400 INVALID_ARGUMENT. {'error': {'code': 400, 'message': 'API key not valid. ...'}}"}` (the key itself is **not** echoed) |
| Success | 200 | **UNVERIFIED**: needs a real key |

## 4. Shared shapes

**Node** (`node_dict`, `server.py:138-147`): `uuid`, `name`, `summary`, `labels`, `group_id`, `created_at`, `attributes`.
**Edge** (`edge_dict`, `server.py:150-162`): `uuid`, `name`, `fact`, `source_node_uuid`, `target_node_uuid`, `group_id`, `created_at`, `valid_at`, `invalid_at`, `expired_at`.
- Embeddings are deliberately dropped (`:135`).
- The exact JSON types are **UNVERIFIED** because no successful call was made. ASSUMPTION: FastAPI serializes the datetimes as ISO-8601 strings, `valid_at`, `invalid_at` and `expired_at` can be `null`, `labels` is a string list, and `attributes` is an object. The Dart models in Phase 4 and 5 must treat these as nullable until a real response is captured.
- **Validation error shape:** FastAPI returns `detail` as a **list** for model-validation 422s, but a **string** for the hand-raised 422 and 502 (VERIFIED above). The Dart client must handle both.

## 5. Environment variables (all VERIFIED in code)

| Var | Default | Used at | Notes |
|---|---|---|---|
| `GEMINI_API_KEY` | none, **required** | `server.py:42, 77-86` | Secret. Never commit or print it |
| `LLM_MODEL` | `gemini-3.8-flash` | `:45` | |
| `LLM_SMALL_MODEL` | `gemini-3.5-flash-lite` | `:46` | |
| `RERANKER_MODEL` | = `LLM_SMALL_MODEL` | `:47` | |
| `EMBEDDING_MODEL` | `gemini-embedding-001` | `:48` | |
| `DEFAULT_GROUP_ID` | `mediroutine` | `:49` | |
| `GRAPH_DB` | `kuzu` | `:53, 95, 170` | `kuzu` or `falkordb`; anything else raises at startup (`:73`) |
| `KUZU_PATH` | `Backend/data/mediroutine.kuzu` | `:65` | Directory is created if missing (`:66`) |
| `FALKORDB_HOST` / `FALKORDB_PORT` / `FALKORDB_DATABASE` | `localhost` / `6379` / `mediroutine` | `:58-60` | `FALKORDB_DATABASE` is not in `.env.example` |
| `LOG_LEVEL` | `INFO` | `:39` | Not in `.env.example` |
| `HOST` / `PORT` | `127.0.0.1` / `8000` | `:226` | Only used by `python server.py`, **not** by uvicorn CLI, `run.sh` or Docker |

`load_dotenv()` (`:38`) reads `.env`. The Dockerfile does not copy `.env`. Compose injects it via `env_file: .env` (`docker-compose.yml:20`).

## 6. Who calls this API today

- **The iOS app: never** (VERIFIED in Phase 0. There are no backend URLs in `MediRoutine/`).
- **`Backend/regulations.py`** has an optional client, `HTTPGraphiti` (`regulations.py:226-257`). It calls `POST /search` with `{"query", "group_ids", "limit"}` and reads `edges[].fact` (`:245-249`). It calls `POST /add_episode` with `{"content": {"question","answer"}, "group_id", "source_description": "regulated health Q&A"}` (`:252-255`). Both match the contract above (VERIFIED live: it received the 502s and degraded gracefully).
