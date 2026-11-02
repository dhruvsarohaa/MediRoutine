# AGENTS.md

This repo holds the original SwiftUI app **MediRoutine** (`MediRoutine/`), its Python backend (`Backend/`), and an in-progress **Flutter port** (`flutter_app/`) with all migration documents in `migration/`.

**Start here:** read `migration/HANDOFF_CODEX.md` (what is done, what is left, rules, commands), then `migration/STATUS.md`.

**Working directories (the folder is nested twice):** `C:\Users\dsaro\Downloads\xcoderzzz-perf-smoothness\` is NOT a git repo. The **repo root** is `C:\Users\dsaro\Downloads\xcoderzzz-perf-smoothness\xcoderzzz-perf-smoothness\` (run `git` here). The **Flutter root** is `...\xcoderzzz-perf-smoothness\flutter_app\` (run `flutter`, `dart`, tests and `adb install` here). Docs are in `migration\`. Flutter SDK: `C:\Users\dsaro\Downloads\flutter`; Android SDK: `C:\Users\dsaro\Android\Sdk`. Full table in `migration/HANDOFF_CODEX.md` §1a.

UI references: screenshots in `migration/screenshots/ios/`, videos in `migration/screenshots/ios-video/`, index of what each shows in `migration/screenshots/REFERENCE_INDEX.md` (keep it updated; never rename or delete references). Start prompt: `migration/CODEX_START_PROMPT.md`.

Live progress: keep `migration/PROGRESS.md` current (what is done, in progress, next, blockers, log) at every step and commit.

Hard rules (full list in the handoff, §2):
- Work only on branch `flutter-port`. One slice per gate; wait for the owner's "approved" before the next slice.
- Never force-push, delete files, or rewrite git history without the owner's explicit approval.
- Never print or commit `.env` values or API keys; scan for secrets before every commit.
- Do not edit the Swift app or `Backend/` except with a diff the owner approves (`migration/proposed/`).
- Do not change medication/regulation rules (`Backend/regulations.py`, `regulations_tuned.json`). No medical claims; flag ⚕️ items.
- Verify packages and endpoints before using them. One state manager (`provider` + `AppStore`), one HTTP client (`http`), built-in `Navigator`.
- Label claims VERIFIED / UNVERIFIED / ASSUMPTION / NOT RUN, with file:line evidence.

**Before any new code:** do the verification of slices S1-S7 in `migration/HANDOFF_CODEX.md` §11 and record the result in `migration/STATUS.md`.

Quick check: from `flutter_app/` run `flutter analyze` and `flutter test` (both must be clean before any commit).
