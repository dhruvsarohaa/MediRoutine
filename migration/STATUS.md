# Migration STATUS

**Current phase:** 0 (Recon) is complete and waiting for "approved". Phase 1 has not started.
**Project root:** `C:\Users\dsaro\Downloads\xcoderzzz-perf-smoothness\xcoderzzz-perf-smoothness\`
**Branch:** `flutter-port`. The repo was created with `git init` on 2026-11-02, with your approval. `main` = `efa663b`, an unmodified snapshot of the original project.

## Phase log
| Phase | Doc | State |
|---|---|---|
| 0 Recon | `00_recon.md` | Done, committed on `flutter-port` |

## Decisions
- 2026-11-02: `git init -b main`. The original code was committed untouched on `main`, and all migration work happens on `flutter-port`. There is no remote.
- Line endings: `core.autocrlf=true` (global). Git warns that LF will become CRLF in the working copy. This could break `run.sh` and the Docker build in a fresh Windows clone (ASSUMPTION). If that happens in Phase 1, I may propose a `.gitattributes` file.
- I will not modify the Swift app or backend without showing the diff first.

## Key facts to carry forward
- Windows 11, Git Bash plus PowerShell 5.1, git 2.55, Python 3.14.3, Java 27.0.1, WSL2 (distro `OmniRushBox`). Docker, Flutter, and the Android SDK are **not installed**.
- The Swift app does **not** call the backend. It calls Gemini and Groq directly, using keys from `Secrets.plist`.
- The backend has `GET /health`, `POST /add_episode`, and `POST /search`, has no CORS middleware, and needs `GEMINI_API_KEY`.
- `regulations.py` is a standalone CLI that `server.py` does not use. Do not modify the rules.

## Open questions (asked at the end of Phase 0)
1. ~~Git~~: answered. `git init` was approved and done.
2. Docker: will you install Docker Desktop (WSL2 backend), or should Phase 1 run the backend natively in a Python venv?
3. Gemini key: can you put a real `GEMINI_API_KEY` in `Backend/.env` yourself? I will never read it back or print it.
4. AI keys in Flutter: should the AI calls go through the backend, or should keys stay on the client like the iOS app?
5. Flutter and Android: will you install the Flutter SDK and Android Studio before Phase 3, or do you want step-by-step commands from me?
