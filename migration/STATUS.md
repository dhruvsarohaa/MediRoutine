# Migration STATUS

**Current phase:** 1 (Backend contract and local run) is complete and waiting for "approved". Phase 2 has not started.
**Project root:** `C:\Users\dsaro\Downloads\xcoderzzz-perf-smoothness\xcoderzzz-perf-smoothness\`
**Branch:** `flutter-port`. `main` = `efa663b` (unmodified original). No remote.

## Phase log
| Phase | Docs | State |
|---|---|---|
| 0 Recon | `00_recon.md` | Done, committed |
| 1 Backend | `01_api_contract.md`, `01_backend_run.md`, `proposed/backend_phase1.diff` | Done, committed. Backend diff **applied** after your approval and re-verified |

## Decisions
- 2026-11-02: `git init -b main` (approved). All migration work happens on `flutter-port`.
- 2026-11-02: Phase 1 ran the backend natively (uv + Python 3.12 venv in the scratchpad, Kuzu) because Docker is not installed. Nothing under `Backend/` was created or modified.
- 2026-11-02: You approved the backend diff and it is applied. `server.py` has CORS (env `CORS_ORIGINS`, and `CORS_ORIGIN_REGEX` defaulting to any localhost/127.0.0.1 port). `.env.example` documents both. `.gitattributes` has `*.sh text eol=lf`.
- `regulations.py` and `regulations_tuned.json` will not be changed. `calibrate` was not run because it overwrites the tuned JSON.

## Key facts to carry forward
- Windows 11, Git Bash + PowerShell 5.1, git 2.55, Python 3.14.3 (plus 3.13, and uv-managed 3.12.14), uv 0.12.21, Java 27.0.1, WSL2 (`OmniRushBox`). **Docker, Flutter and the Android SDK are not installed.**
- The Swift app does **not** call the backend. It calls Gemini and Groq directly with keys from `Secrets.plist`.
- Backend: `GET /health`, `POST /add_episode`, `POST /search`. No auth. CORS was added (localhost and 127.0.0.1 on any port). It and it refuses to start without `GEMINI_API_KEY`. The 422 `detail` is a list for validation errors and a string otherwise.
- The success responses for `/add_episode` and `/search` have never been captured, because there is no real key. Treat Node and Edge fields as nullable until they are.
- Client base URLs (not yet verified): web `http://localhost:8000`, emulator `http://10.0.2.2:8000`, phone `http://<LAN IP>:8000` (needs `--host 0.0.0.0` plus a firewall rule).
- Flagged bug, not fixed: `regulations.py:338-339` logs "episode stored" even when `remember()` failed.

## Open questions
1. ~~Git~~: answered (git init done).
2. ~~Backend diff~~: approved and applied.
3. ~~Docker~~: you will install Docker Desktop (`setup_prereqs.md` §4). Firebase can't run this Python server locally; it is only a possible Phase 7 host for the web build. **Pending:** tell me when `docker --version` works, and I'll run Compose.
4. ~~Gemini key~~: you will add it to `Backend/.env` yourself. **Pending:** say "key added", and I'll re-run the `/add_episode` and `/search` 200 paths without reading `.env`.
5. ~~AI keys~~: decided 2026-11-02, **API keys must be hidden.** The Flutter app ships no Gemini or Groq keys. The AI calls the iOS app makes directly (`GeminiService.swift`, `GroqService.swift`) will go through new backend endpoints. Phase 2 specifies them from the Swift code, and I'll show the backend diff for approval before adding them.
6. ~~Flutter and Android~~: you will install them, with a **VS Code workflow** (your preference, 2026-11-02). Flutter goes in via the VS Code extension (`Dart-Code.flutter`, current stable 3.47.9 / Dart 3.13.7). You'll run on your **real Android phone** over USB, with no emulator. Android Studio is installed once only for the SDK and its bundled JDK, then not used. Phase 3 will add `flutter_app/.vscode/launch.json` run configs. Steps are in `setup_prereqs.md`.
7. **`regulations.py` "episode stored" bug:** leave it, or fix it with a diff for your review?
