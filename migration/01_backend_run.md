# Phase 1: Running the backend locally

Date: 2026-11-02. Host: Windows 11, Git Bash. **No files under `Backend/` were created or changed.** The venv, Kuzu data, and logs all lived in Claude's scratchpad.

## 1. What was run

| Mode | Status | Why |
|---|---|---|
| Docker Compose (`docker compose up --build`) | **NOT RUN** | Docker is not installed on Windows or in WSL (see `00_recon.md` §2) |
| `run.sh` | **NOT RUN** | POSIX script that uses `.venv/bin/uvicorn` (`run.sh:9`). That path does not exist on native Windows |
| Native venv, Python 3.12 + uvicorn (the `run.sh` equivalent) | **RUN** | Matches the Dockerfile's `python:3.12-slim` (`Dockerfile:1`) |

### Install (VERIFIED, ran cleanly)
```bash
uv venv --python 3.12 venv312
uv pip install --python venv312/Scripts/python.exe -r Backend/requirements.txt
```
Resolved versions: `graphiti-core 0.31.2`, `fastapi 0.162.0`, `uvicorn 0.54.0`, `kuzu 0.11.3`, `falkordb 1.8.1`, `google-genai 2.34.0`, `python-dotenv 1.2.4`, `pydantic 2.14.2`.

### Test A: no `GEMINI_API_KEY` (as shipped, no `.env`). VERIFIED
```
  File ".../Backend\server.py", line 78, in make_graphiti
    raise RuntimeError("GEMINI_API_KEY is not set. Copy .env.example to .env and add your key.")
ERROR:    Application startup failed. Exiting.
```

### Test B: fake placeholder key in the process env only (no `.env` written). VERIFIED
```bash
GEMINI_API_KEY=FAKE_PLACEHOLDER_NOT_A_REAL_KEY KUZU_PATH=<scratch>/data/b.kuzu \
  venv312/Scripts/uvicorn.exe server:app --app-dir Backend --host 127.0.0.1 --port 8000
```
```
INFO:mediroutine.memory:Graphiti ready (db=kuzu, llm=gemini-3.8-flash)
INFO:     Application startup complete.
INFO:     Uvicorn running on http://127.0.0.1:8000 (Press CTRL+C to quit)
```
Kuzu index creation works offline. Startup does not validate the key.

## 2. Smoke test results (curl, all VERIFIED live, fake demo data only)

| Request | Status | Body (trimmed) |
|---|---|---|
| `GET /health` | 200 | `{"status":"ok","graph_db":"kuzu","llm_model":"gemini-3.8-flash"}` |
| `GET /health` with `Origin: http://localhost:5000` | 200 | same, **no `access-control-allow-origin` header** |
| `OPTIONS /search` (CORS preflight) | **405** | `{"detail":"Method Not Allowed"}` |
| `POST /add_episode` text `"Demo user Test Person takes DemoMed 1 tablet after breakfast."` | 502 | `{"detail":"Graphiti add_episode failed: "}` |
| `POST /add_episode` JSON `{"demo":true,"medicine":"DemoMed"}`, `group_id:"demo"` | 502 | same |
| `POST /add_episode` `{"content":"   "}` | 422 | `{"detail":"content must not be empty"}` |
| `POST /add_episode` `{}` | 422 | `Field required` at `body.content` |
| `POST /search` `{"query":"DemoMed","limit":5}` | 502 | `Graphiti search failed: 400 INVALID_ARGUMENT ... API key not valid` |
| `POST /search` `{"query":""}` | 422 | `string_too_short` |
| `POST /search` `{"query":"x","limit":51}` | 422 | `less_than_equal`, `le: 50` |
| `GET /nope` | 404 | `{"detail":"Not Found"}` |
| `GET /docs` | 200 | Swagger UI |

Server log for the 502s (VERIFIED): `POST https://generativelanguage.googleapis.com/v1beta/models/gemini-3.8-flash:generateContent "HTTP/1.1 400 Bad Request"`, then `API_KEY_INVALID`, then `Max retries (2) exceeded`.

**Exit criterion:** every endpoint was called successfully at least once (each route received the request and returned its coded response), **but** the success (200) paths of `/add_episode` and `/search` are **NOT RUN** because there is no real Gemini key. To finish, put your key in `Backend/.env` yourself and run the commands in §4.

## 3. `regulations.py` client against the server. VERIFIED

I ran a copy in the scratchpad so `tuning_dataset.jsonl` was not written into `Backend/`:
```
python -I regulations.py ask "What should a diabetic eat for breakfast?" --graphiti http://127.0.0.1:8000
  [graphiti] recall unavailable: HTTP Error 502: Bad Gateway
  [graphiti] remember failed: HTTP Error 502: Bad Gateway
STATUS: approved  | iterations: 2 | tokens: ~177
  - graphiti/remember: episode stored
```
- **Flag (not fixed, rule 7):** the loop logs `"graphiti/remember: episode stored"` (`regulations.py:338-339`) even when `remember()` has just failed. `remember()` swallows the error and prints it (`:253-257`). The notes, and therefore `tuning_dataset.jsonl`, can claim a store that never happened. Fixing this is your call.
- `regulations.py keys` printed `No keys found in regulations_secrets.env` (exit 1) because that git-ignored file is not in the download.
- I did **not** run `calibrate`, because it overwrites `regulations_tuned.json` (`regulations.py:387`). The current tuned value is `scope_threshold: 0.5`, `accuracy: 1.0`, 12 examples.

## 4. How you run it (commands for you, not yet run end to end)

**Native Windows (Git Bash), Kuzu, no Docker.** VERIFIED with a fake key, and the 200 paths are UNVERIFIED:
```bash
cd Backend
cp .env.example .env          # then edit .env and paste your GEMINI_API_KEY (don't share it)
uv venv --python 3.12 .venv
uv pip install --python .venv/Scripts/python.exe -r requirements.txt
.venv/Scripts/uvicorn.exe server:app --host 127.0.0.1 --port 8000
```
Then test:
```bash
curl -s http://127.0.0.1:8000/health
curl -s -X POST http://127.0.0.1:8000/add_episode -H "Content-Type: application/json" -d '{"content":"Demo user takes DemoMed after breakfast.","group_id":"demo"}'
curl -s -X POST http://127.0.0.1:8000/search -H "Content-Type: application/json" -d '{"query":"DemoMed","group_ids":["demo"]}'
```

**Docker Compose: NOT RUN.** After installing Docker Desktop with the WSL2 backend:
```bash
cd Backend
cp .env.example .env          # add GEMINI_API_KEY; compose overrides GRAPH_DB=falkordb itself (docker-compose.yml:21-24)
docker compose up --build
```
ASSUMPTION: compose fails if `Backend/.env` does not exist (`env_file: .env`, `docker-compose.yml:20`). The API listens on `0.0.0.0:8000` inside the container (`Dockerfile:9`), published as `8000:8000`. The FalkorDB UI is at `http://localhost:3000` (`docker-compose.yml:9-10`). `falkordb/falkordb:latest` is unpinned (`:7`).

## 5. Backend changes: APPLIED 2026-11-02 after your approval

You approved this with "Yes, apply it". It was applied with `git apply migration/proposed/backend_phase1.diff` (`Backend/server.py` +12 lines, `Backend/.env.example` +5 lines, new `.gitattributes`). I re-tested the **real** `Backend/server.py` on port 8000 with a fake key set only in the process (VERIFIED):
- Preflight from `http://localhost:5000`: 200, `access-control-allow-origin: http://localhost:5000`
- `POST /search {"query":""}` from `http://127.0.0.1:61234`: 422 **with** `access-control-allow-origin`, so web clients can read error bodies
- Preflight from `https://evil.example`: `Disallowed CORS origin`, HTTP 400
- `GET /health` without an Origin: 200, unchanged

The original proposal and scratch-copy test follow.

The full diff is in [`proposed/backend_phase1.diff`](proposed/backend_phase1.diff). It was applied to a **scratch copy** and tested there:

1. **Configurable CORS** (`server.py`, +12 lines). `CORS_ORIGINS` is a comma list of exact origins. `CORS_ORIGIN_REGEX` defaults to `^https?://(localhost|127\.0\.0\.1)(:\d+)?$` so that any local Flutter web port works. Only `GET` and `POST`, only the `Content-Type` header, no credentials. Live test of the patched copy on port 8001 (VERIFIED):
   - Preflight from `http://localhost:5000`: **200**, `access-control-allow-origin: http://localhost:5000`, `allow-methods: GET, POST`
   - `GET /health` from `http://127.0.0.1:61234`: **200**, `access-control-allow-origin: http://127.0.0.1:61234`
   - Preflight from `https://evil.example`: **400 `Disallowed CORS origin`**
   - `GET /health` without an Origin: **200**, unchanged
2. **`.env.example`**: documents the two new CORS vars, commented out.
3. **`.gitattributes`** (new, repo root): `*.sh text eol=lf`. Your global `core.autocrlf=true` would otherwise check `run.sh` out with CRLF in a fresh clone, and bash cannot run that (ASSUMPTION, not tested). This only affects `.sh` files.

**Not proposed, on purpose:**
- **A health endpoint:** `/health` already exists (`server.py:168`).
- **Host binding:** Docker already binds `0.0.0.0` (`Dockerfile:9`). For native runs, the bind address is a command-line choice (`--host 0.0.0.0`), so no code change is needed. Access from each client:
  - Web (Chrome on this PC) → `http://localhost:8000`. Works with `127.0.0.1` binding. UNVERIFIED until Phase 3.
  - Android emulator → `http://10.0.2.2:8000`, which maps to the host's loopback, so `127.0.0.1` binding should work (ASSUMPTION, Phase 3).
  - Real phone → `http://<PC LAN IP>:8000`. Needs `--host 0.0.0.0` plus a Windows Firewall inbound rule for port 8000. UNVERIFIED.
- **Startup without a key:** making `/health` work without `GEMINI_API_KEY` would change startup behaviour. Not proposed unless you want it.

## 6. Observations for later phases

- **502 detail leaks upstream error text** (Google's error JSON) to the client (`server.py:193, 215`). The key itself was not included. That's fine locally; worth tightening before Phase 7.
- **No auth on any route.** Phase 7 must address this.
- `source_description` defaults to `"MediRoutine iOS app"` (`server.py:112`). The Flutter client can send its own value without any backend change.
