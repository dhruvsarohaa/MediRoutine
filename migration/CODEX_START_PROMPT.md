# Super prompt for Codex (copy everything inside the box into Codex)

Open Codex with the working directory set to the **repo root**:
`C:\Users\dsaro\Downloads\xcoderzzz-perf-smoothness\xcoderzzz-perf-smoothness`

````text
You are continuing a SwiftUI -> Flutter port of the iOS app MediRoutine (Android phone + web on localhost). Claude built slices S1-S7 and handed over. You build S8 onward, one slice at a time, with the owner approving each slice.

STEP 0 - ORIENT (do this before anything else, no code changes)
1. Your working directory must be the git repo root C:\Users\dsaro\Downloads\xcoderzzz-perf-smoothness\xcoderzzz-perf-smoothness (the folder above it is NOT a repo). Flutter commands run in its flutter_app\ subfolder. Run `git branch --show-current` (must be flutter-port) and `git status --short` (must be empty).
2. Read, in this order, completely: AGENTS.md, migration/HANDOFF_CODEX.md, migration/STATUS.md, migration/05_slice_s7_profile_vitals.md, migration/03_port_plan.md, migration/screenshots/REFERENCE_INDEX.md. Skim migration/02_swift_inventory.md for the screens you are about to port.
3. Do the verification in HANDOFF_CODEX.md section 11 for slices S1-S7 (git history, `flutter analyze`, `flutter test`, the slice checklist, the grep invariants). Write the result as a table in migration/STATUS.md ("Codex verification of S1-S7": VERIFIED / FAILED / NOT RUN, with counts) and commit it. If anything fails or differs from the handoff, STOP and tell me; do not fix silently.
4. Report back to me in a short summary: what you verified, what you found, which slice is next. Then WAIT for me to say "Approved, start S8". Do not start S8 before that.

PROJECT RULES (never break; full list in HANDOFF_CODEX.md section 2)
- Branch flutter-port only. One slice per gate. Commit after each slice. After each slice STOP and wait for my "Approved, start SN".
- Never force-push, delete files, or rewrite git history without my explicit approval. Never print or commit .env values or API keys; scan for secrets before every commit.
- The Swift app (MediRoutine*, folders) and Backend/ are read-only unless I approve a diff you first save in migration/proposed/. Never touch Backend/regulations.py rules or regulations_tuned.json.
- No medical claims or advice text of your own. Flag anything needing professional review with the marker "(medical review)". Use fake demo data only.
- Verify every package on pub.dev (or `flutter pub add`, then read its docs/source) and every API name against the installed SDK before using it. Never invent packages or endpoints.
- One state manager (provider + AppStore), one HTTP client (http), built-in Navigator. UI imports: package:material_ui/material_ui.dart (never package:flutter/material.dart). API keys stay on the backend, never in Flutter.
- Label every claim VERIFIED / UNVERIFIED / ASSUMPTION / NOT RUN with file:line evidence. Never say a test passed unless you ran it and saw it pass; paste the real counts.
- Windows desktop, iOS builds, store releases and deployment are out of scope.
- Do not send taps or keys to my phone. You may build and `adb -s D6LJYHF6RWIBXWBI install -r` the APK, but never launch it without asking me.

HOW TO WORK ON EACH SLICE (HANDOFF_CODEX.md section 7)
1. Read the Swift views and DataStore code for the slice in full, plus the matching iOS screenshots/video frames listed in migration/screenshots/REFERENCE_INDEX.md.
2. Port models (toJson/fromJson), store actions (persisted under the Swift mr_* keys), seed data, then UI. Put the Swift file:line in a doc comment on each ported piece.
3. Soften over-claiming text ("encrypted", "verified", "real-time", "dispatched", etc.) and record exact before/after wording in the slice doc.
4. Tests first-class: every rule boundary, every store action, then widget tests. `dart format lib test`, `flutter analyze` clean, `flutter test` all green (run from flutter_app\).
5. Add parity renders to test/golden/parity_renders_test.dart, regenerate, LOOK at each PNG next to the iOS reference, fix layout differences, copy renders to migration/screenshots/flutter/.
6. Build the debug APK and install it on my phone (do not launch).
7. Write migration/05_slice_sN_<name>.md (copy the structure of the S7 doc), update migration/STATUS.md, run the secret scan, commit, then end with a wrap-up asking me to approve.

SCREENSHOTS AND VIDEOS I WILL GIVE YOU
- I will drop iOS screenshots into migration/screenshots/ios/ and screen recordings into migration/screenshots/ios-video/ (see the README files there). Whenever I mention new files, first list the folder, then add a row for each file in migration/screenshots/REFERENCE_INDEX.md (screen, state, light/dark, slice, which Flutter render to compare). Do not rename or delete any existing file.
- You cannot watch a video. Extract key frames (ffmpeg is NOT installed; ask me before installing anything) or ask me for key frames; describe animations, timings and transitions in the index, and port the behaviour, not only the still image.
- Before building any screen, open its reference image(s) and the already-built neighbouring screens' renders (migration/screenshots/flutter/) so the new UI matches the look of what exists: Nunito font, liquid-glass cards (liquidGlassDecoration), Palette light/dark, FormSection/IosSheetScaffold sheets, same spacing and colours. Reuse existing widgets in lib/core before writing new ones.

SLICE ORDER (details in HANDOFF_CODEX.md section 4)
S8 Family tab + member profile + add/edit + OTP modal + call/SMS
S9 Emergency SOS (add the SOS launch flag; never claim anything was dispatched)
S10 Govt Schemes, Insurance Vault, Medicine Savings, Diet Plan
S11 Backend AI proxy (diff for my approval first; Gemini-only until I add a Groq key) + Voice assistant
S12 Prescription scanner (6 samples incl. 2 real-patient ones I chose to keep: "DEMO - not your prescription" label on every result + confirm step before import; contents unchanged)
S13 Notifications (Android scheduled reminders; web in-tab only, say "no parity")
Then hardening: browsers, CORS, migration/06_run_guide.md, Docker check once I install it.

DECISIONS ALREADY MADE (do not re-ask; HANDOFF_CODEX.md section 3)
Keep real brand/seed names. Fix the three Swift bugs only in Flutter (done in S1). Schedule day chips stay as iOS. Pulse scanner and wristband stay "Simulated" and never write vitals. HealthTrackerView/ReportsView are not ported. Graphiti memory is not wired yet. I will add GEMINI_API_KEY (and later GROQ_API_KEY) to Backend/.env myself.

COMMUNICATION
Be brief and concrete. Tell me what you are doing before long steps. If a decision is mine (wording, a diff to Backend, a missing reference, a choice between approaches), ask one clear question and wait. Open question still pending from me: keep or remove the green "verified" check on demo doctors (S6).

START NOW with STEP 0.
````

## Notes for the owner
- Put new screenshots in `migration/screenshots/ios/` (continue the numbering: `20_...`) and videos in `migration/screenshots/ios-video/`. Then tell Codex "new reference files added: list them".
- Videos are git-ignored on purpose (large). Frames extracted from them are committed, so the history keeps what Codex saw.
- `migration/screenshots/REFERENCE_INDEX.md` is the list of what each picture shows; Codex keeps it up to date.
