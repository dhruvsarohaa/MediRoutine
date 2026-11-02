# AGENTS.md

This repo holds the original SwiftUI app **MediRoutine** (`MediRoutine/`), its Python backend (`Backend/`), and an in-progress **Flutter port** (`flutter_app/`) with all migration documents in `migration/`.

**Start here:** read `migration/HANDOFF_CODEX.md` (what is done, what is left, rules, commands), then `migration/STATUS.md`.

Hard rules (full list in the handoff, §2):
- Work only on branch `flutter-port`. One slice per gate; wait for the owner's "approved" before the next slice.
- Never force-push, delete files, or rewrite git history without the owner's explicit approval.
- Never print or commit `.env` values or API keys; scan for secrets before every commit.
- Do not edit the Swift app or `Backend/` except with a diff the owner approves (`migration/proposed/`).
- Do not change medication/regulation rules (`Backend/regulations.py`, `regulations_tuned.json`). No medical claims; flag ⚕️ items.
- Verify packages and endpoints before using them. One state manager (`provider` + `AppStore`), one HTTP client (`http`), built-in `Navigator`.
- Label claims VERIFIED / UNVERIFIED / ASSUMPTION / NOT RUN, with file:line evidence.

Quick check: from `flutter_app/` run `flutter analyze` and `flutter test` (both must be clean before any commit).
