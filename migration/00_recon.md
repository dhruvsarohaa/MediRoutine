# Phase 0: Recon (read-only)

Date: 2026-11-02. No project files were changed in this phase. Only `migration/` was created.

Labels: **VERIFIED** = read in a file or seen in command output. **UNVERIFIED** = not checked. **ASSUMPTION** = my inference.

## 1. Folder layout

- VERIFIED: The project lives one level down, in `C:\Users\dsaro\Downloads\xcoderzzz-perf-smoothness\xcoderzzz-perf-smoothness\`. The outer folder contains only this inner folder. This looks like an extracted GitHub zip of a branch named `perf-smoothness`, but that is an ASSUMPTION.
- VERIFIED: 64 files in total. Contents match what you described:
  - `MediRoutine/`: `MediRoutineApp.swift`, `Models/Models.swift`, `ViewModels/DataStore.swift`, 13 files in `Services/`, 23 files in `Views/`, `Assets.xcassets`, `MediRoutine.entitlements`
  - `MediRoutine.xcodeproj/`, `MediRoutineTests/` (2 files), `MediRoutineUITests/` (3 files), `PERF_LOG.md`
  - `Backend/`: `server.py` (226 lines), `regulations.py` (499 lines), `regulations_tuned.json`, `requirements.txt`, `Dockerfile`, `docker-compose.yml`, `run.sh`, `.env.example`, `.gitignore`
- VERIFIED: There is **no README** anywhere in the folder. I searched with `find . -iname 'readme*'` and got no results.
- VERIFIED: There is no `Backend/.env`, no `MediRoutine/Secrets.plist`, and no `Backend/regulations_secrets.env`. All three are git-ignored, so they were not part of the download.

## 2. OS and tools

| Tool | Result | Status |
|---|---|---|
| OS | Windows 11 Home Single Language, `Microsoft Windows [Version 10.0.26300.9818]`, x86_64 | VERIFIED |
| Shell | Git Bash (MINGW64) and PowerShell 5.1 | VERIFIED |
| git | `git version 2.55.0.windows.5` | VERIFIED |
| Python | `Python 3.14.3` (plus the `py` launcher) | VERIFIED |
| Java | `java version "27.0.1" 2026-10-20`, `JAVA_HOME=C:\Program Files\Java\jdk-27.0.1` | VERIFIED |
| WSL | WSL 2, one distro `OmniRushBox` (stopped), kernel `6.18.33.2-microsoft-standard-WSL2` | VERIFIED |
| Docker | **Not found** on the Windows PATH, not in `C:\Program Files\Docker\Docker`, and not inside the `OmniRushBox` WSL distro | VERIFIED |
| Flutter / Dart | **Not found** on PATH or in common folders (`C:\flutter`, `C:\src\flutter`, `C:\tools\flutter`, `~\flutter`, `~\development\flutter`) | VERIFIED |
| Android SDK / adb / sdkmanager | **Not found**. `ANDROID_HOME` is not set and `%LOCALAPPDATA%\Android\Sdk` does not exist | VERIFIED |
| Android Studio | **Not found** in `C:\Program Files\Android\Android Studio` | VERIFIED. It could be installed somewhere else (UNVERIFIED). |

Risks:
- ASSUMPTION: Java 27 is probably newer than the JDK that the current Android Gradle Plugin supports. Android Studio ships its own JBR, and Flutter can be pointed at it with `flutter config --jdk-dir`. I will check this against the docs in Phase 3 instead of guessing.
- `run.sh` is POSIX sh and uses `.venv/bin/uvicorn` (`Backend/run.sh:9`). That path does not exist on native Windows, where it would be `.venv\Scripts\`. The script binds to `127.0.0.1` (`Backend/run.sh:9`). VERIFIED.

## 3. Git

- VERIFIED: `git status` returned `fatal: not a git repository (or any of the parent directories): .git`. No `.git` directory exists in either the outer or inner folder.
- With your approval I ran `git init -b main`. The original files were committed unmodified as `efa663b` on `main`. Junk files and secret files were excluded by `.gitignore`, and the staged secret scan found no matches. I then created the `flutter-port` branch, and these docs are committed there. VERIFIED.

## 4. README and PERF_LOG.md

- README: not found.
- `PERF_LOG.md` (VERIFIED, read in full) records a performance pass on branch `perf/smoothness` (`PERF_LOG.md:3`) with a "zero visual change" rule (`PERF_LOG.md:4`). Facts that matter for the port:
  - The UI is 100% SwiftUI. UIKit appears only in bridges: the image picker, the share sheet, haptics, and `UIApplication` (`PERF_LOG.md:9-10`).
  - There is no real OCR. "Scanning" is a simulated animation plus an optional Gemini/Groq call (`PERF_LOG.md:11`).
  - A single `DataStore: ObservableObject` holds about 50 `@Published` properties. 13 collections are saved to `UserDefaults` as JSON in `didSet` (`PERF_LOG.md:15-17`).
  - The root has a custom tab dock: Home, Schedule, Doctors, Vault, Profile, Family. A splash screen runs first (`PERF_LOG.md:35`).
  - There are 12 root sheets and many nested flows (`PERF_LOG.md:37-39`). Phase 2 will use this as a starting checklist and verify each item in code.
  - The measurement and iteration sections are empty (`PERF_LOG.md:50-54`).

## 5. Early architecture findings (preview for Phases 1 and 2)

- VERIFIED: **The Swift app never calls the Python backend.** A search of `MediRoutine/` and `MediRoutineTests/` for `localhost`, `127.0.0.1`, `:8000`, `add_episode`, `/search`, and `/health` found nothing. The app's only network calls go directly to `https://generativelanguage.googleapis.com/v1beta` (`MediRoutine/Services/GeminiService.swift:15`) and `https://api.groq.com/openai/v1` (`MediRoutine/Services/GroqService.swift:15`).
- VERIFIED: The Swift app reads `GROQ_API_KEY` and `GEMINI_API_KEY` from a bundled `Secrets.plist` (`MediRoutine/Services/VoiceAssistantModels.swift:39-57`). In Flutter web, any key shipped to the client can be read by anyone who opens the page. This needs a decision (see questions).
- VERIFIED: The backend has 3 routes: `GET /health` (`Backend/server.py:168`), `POST /add_episode` (`:173`), and `POST /search` (`:202`). A health endpoint already exists. `CORSMiddleware` does not appear in `server.py`, so the backend sends no CORS headers (ASSUMPTION until tested in Phase 1).
- VERIFIED: Startup builds Graphiti with `GEMINI_API_KEY` (`Backend/server.py:42, 79-86`). A real Gemini key is probably needed for the server to start and for `/add_episode` and `/search` to work (ASSUMPTION, to be tested in Phase 1).
- VERIFIED: `regulations.py` is a standalone CLI. `server.py` does not import it, and the `Dockerfile` copies only `server.py`. It reads `regulations_secrets.env` (`Backend/regulations.py:51`), which is documented as containing fake keys (`:411`) and is missing from the download.
- VERIFIED: `docker-compose.yml` uses `falkordb/falkordb:latest`, which is not pinned. That is noted here and left unchanged.

## 6. Secrets and junk scan

Scan command (output redacted): `grep -rInE` for Google (`AIza…`), Groq (`gsk_…`), OpenAI (`sk-…`), GitHub (`ghp_…`), AWS (`AKIA…`), and PEM private-key patterns, followed by a keyword scan for `api_key|secret|token|password|bearer`.

- VERIFIED: **No secret values were found.** The pattern scan returned no matches. Every keyword match was either code that reads a key from env or plist, documentation, a test fixture value (`"g-key"` in `MediRoutineTests/VoiceAssistantTests.swift:181`), or a fake appointment token string (`MediRoutine/ViewModels/DataStore.swift:1190`).
- VERIFIED: `Backend/.env.example` holds only placeholders (`GEMINI_API_KEY=YOUR_GEMINI_API_KEY`, line 2).
- Junk files that are present and covered by `.gitignore`, so they would not be tracked if a repo were created (VERIFIED):
  - `./.DS_Store`, `./MediRoutine/.DS_Store`
  - `MediRoutine.xcodeproj/project.xcworkspace/xcuserdata/devrajchahar.xcuserdatad/UserInterfaceState.xcuserstate`
  - `MediRoutine.xcodeproj/xcuserdata/devrajchahar.xcuserdatad/…/xcschememanagement.plist`
- `.gitignore` (root) covers Xcode junk and `MediRoutine/Secrets.plist` (lines 1-12). `Backend/.gitignore` covers `.env`, `.venv/`, `data/`, `__pycache__/`, `tuning_dataset.jsonl`, and `regulations_secrets.env` (lines 1-6). VERIFIED.
- The root `.gitignore` has no Flutter entries yet. Flutter's `create` command writes its own `flutter_app/.gitignore`. I will confirm that in Phase 3.
- "Tracked files" could not be checked because there is no repository.

## 7. Blockers for later phases

| Need | For phase | State |
|---|---|---|
| Git repo plus `flutter-port` branch | All (commits) | Missing, needs your decision |
| Docker Desktop (or Docker Engine in WSL) | 1 | Not installed |
| Real `GEMINI_API_KEY` in `Backend/.env` | 1 (server start, `/add_episode`, `/search`) | Not present |
| Flutter SDK | 3 | Not installed |
| Android SDK, emulator or phone | 3 | Not installed |
