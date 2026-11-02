# Super prompt for Codex (copy everything inside the box into Codex)

Open Codex with the working directory set to the **repo root**:
`C:\Users\dsaro\Downloads\xcoderzzz-perf-smoothness\xcoderzzz-perf-smoothness`

````text
You are taking over a SwiftUI -> Flutter port of the iOS app MediRoutine (target: Android phone + web on localhost). Claude built and the owner approved slices S1-S7. You verify them, then build S8 onward. Be precise, keep a live progress file, and never claim anything you did not run.

=== 1. WHERE EVERYTHING IS (exact directories) ===
C:\Users\dsaro\Downloads\xcoderzzz-perf-smoothness\                  OUTER folder. NOT a git repo. Do not work here.
  xcoderzzz-perf-smoothness\                                         REPO ROOT = your working directory. Run git here. Branch must be flutter-port.
    AGENTS.md                      short rules; points to the handoff
    flutter_app\                   FLUTTER ROOT. Run flutter, dart, tests, adb install from here
      lib\core\{api,config,i18n,platform,theme,util,widgets}   shared infrastructure (reuse before writing new widgets)
      lib\models\                  data models with toJson/fromJson (Swift Codable shape)
      lib\store\                   app_store.dart = the ONE state (ChangeNotifier) + seed_*.dart demo data
      lib\features\<screen>\       one folder per screen: schedule home notifications shell language profile doctors vault health
      test\{core,models,store,features}\   unit and widget tests; test\golden\ = parity render test; test\golden\renders\ = generated PNGs
      tool\                        Python generators (translations, seed documents): take file paths as arguments
      android\ web\ assets\fonts\nunito\ pubspec.yaml dart_test.yaml
      build\ and .dart_tool\       generated, git-ignored, never commit
    migration\                     ALL docs. STATUS.md (status + decisions), PROGRESS.md (live log, you maintain it), HANDOFF_CODEX.md (full handoff), 02_swift_inventory.md, 03_port_plan.md, 05_slice_s1..s7_*.md, proposed\*.diff (Backend diffs), CODEX_START_PROMPT.md
      screenshots\ios\             iOS reference screenshots 01..20 (the parity reference, read-only)
      screenshots\ios-video\       iOS screen recordings (git-ignored) and frames\ (extracted frames, committed)
      screenshots\flutter\         our Flutter renders/captures
      screenshots\REFERENCE_INDEX.md   what each screenshot/video shows, which slice, which render to compare. You keep it updated
    Backend\                       Python FastAPI/Graphiti server. READ-ONLY unless the owner approves a diff you first save in migration\proposed\
    MediRoutine\  MediRoutine.xcodeproj\  MediRoutineTests\  MediRoutineUITests\   the Swift app = the source of truth to port. READ-ONLY
    .vscode\                       launch.json (4 run configs), tasks.json (adb reverse 8000)
Tools outside the repo: Flutter C:\Users\dsaro\Downloads\flutter\bin (Git Bash: export PATH=$PATH:/c/Users/dsaro/Downloads/flutter/bin) | Android SDK C:\Users\dsaro\Android\Sdk (adb at platform-tools\adb.exe) | JDK 21 C:\Program Files\Microsoft\jdk-21.0.13.21-hotspot | phone serial D6LJYHF6RWIBXWBI.
Backend runtime files (venv, Kuzu data) must live OUTSIDE the repo (e.g. %TEMP%\mediroutine-backend). Never create Backend\.env; use a fake GEMINI_API_KEY only in the process environment.

=== 2. STEP 0: ORIENT AND VERIFY (no feature code yet) ===
1. cd to the repo root. `git branch --show-current` must print flutter-port; `git status --short` must be empty.
2. Read completely, in this order: AGENTS.md, migration/HANDOFF_CODEX.md, migration/PROGRESS.md, migration/STATUS.md, migration/05_slice_s7_profile_vitals.md, migration/03_port_plan.md, migration/screenshots/REFERENCE_INDEX.md. Skim migration/02_swift_inventory.md for the screens you will port. List each top-level directory once (ls) so you have seen the real layout.
3. Do HANDOFF_CODEX.md section 11 (verify S1-S7): git history, `flutter analyze` (expect no issues), `flutter test` (expect ~117 pass, 1 skipped), the slice checklist, the grep invariants. Record a table "Codex verification of S1-S7" (VERIFIED / FAILED / NOT RUN with counts) in migration/STATUS.md and note it in PROGRESS.md. Commit.
4. If anything FAILS or differs from the handoff: STOP, tell me exactly what, and wait. Otherwise continue straight into S8 (see section 4). I am authorizing S8 now; I am not authorizing S9 until I say so.

=== 3. THE PROGRESS FILE (mandatory) ===
Maintain migration/PROGRESS.md for the whole job. It has: Now (builder, current slice, current step, repo state), a slice board (status, commit, tests, phone, owner approval), open questions for me, blockers, and a Log (newest first).
- Update it: at the start of every session; BEFORE every long step (build, big test run, backend work); AFTER every finished step; at every commit (commit it together with the work).
- Each log entry: date, what you did, result with evidence (test counts, commit hash), and what is next. Mark claims VERIFIED / UNVERIFIED / ASSUMPTION / NOT RUN.
- Keep migration/STATUS.md for decisions and phase-level facts, and one migration/05_slice_sN_<name>.md per slice (copy the structure of the S7 doc). PROGRESS.md is the quick "where are we" file; if I ask "what is done / what is in progress", PROGRESS.md must answer it.

=== 4. HOW TO BUILD EACH SLICE (HANDOFF_CODEX.md section 7) ===
1. Read the Swift view(s), the DataStore code and the models for the slice IN FULL, plus the iOS screenshots/video frames for it (REFERENCE_INDEX.md). Open the neighbouring screens' renders in migration/screenshots/flutter/ so the new UI matches what exists: Nunito font, liquidGlassDecoration cards, Palette light/dark, IosSheetScaffold/FormSection sheets, same spacing/colours. Reuse widgets in lib/core.
2. Port models (toJson/fromJson), store actions persisted under the Swift mr_* keys, seed data, then UI. Put the Swift file:line in a doc comment on each ported piece. Inject time/randomness via AppStore(clock:, random:) for testability.
3. Soften over-claiming text ("encrypted", "verified", "real-time", "dispatched"...) and record exact before/after wording in the slice doc.
4. Tests are first-class: every rule boundary, every store action, then widget tests. `dart format lib test`, `flutter analyze` clean, `flutter test` all green (run from flutter_app\).
5. Add parity renders to test/golden/parity_renders_test.dart, regenerate (flutter test --tags golden --run-skipped --update-goldens test/golden), LOOK at each PNG beside the iOS reference, fix differences, copy renders to migration/screenshots/flutter/.
6. Build the debug APK and `adb -s D6LJYHF6RWIBXWBI install -r build/app/outputs/flutter-apk/app-debug.apk`. Do NOT launch the app or send input to the phone.
7. Write the slice doc, update STATUS.md and PROGRESS.md, secret-scan, commit on flutter-port. Then STOP and ask me to approve the slice ("Approved, start SN+1"). Do not start the next slice before that.

S8 (start after step 0 passes): Family tab (tab 5) + member profile + add/edit + OTP link modal (static) + call/SMS. Swift: Views/FamilySyncView.swift, Views/FamilyMemberProfileView.swift, DataStore family actions. References: ios/11_family.jpg, 12_otp_link.jpg, 13_add_member.jpg. Replace the PendingTab for tab 5 in lib/features/shell/main_shell.dart. Soften "encrypted link", "End-to-End Caregiver Security", "Mutual Cryptographic Handshake..." (FamilySyncView.swift:431, 512-517). Test the primary-contact rule and CRUD. Verify url_launcher (or the right package) on pub.dev before adding it.
Later order: S9 Emergency SOS, S10 Govt Schemes/Insurance/Savings/Diet, S11 Backend AI proxy (diff for my approval first) + Voice assistant, S12 Prescription scanner, S13 Android reminders, then hardening. Details: HANDOFF_CODEX.md section 4.

=== 5. RULES YOU MUST NEVER BREAK ===
- Work only on branch flutter-port. One slice per gate. Commit after each slice.
- Never force-push, delete files, or rewrite git history without my explicit approval. Never rename or delete existing screenshots.
- Never print or commit .env values or API keys; secret-scan before every commit. If a committed secret is found, report it and stop.
- The Swift app and Backend\ are read-only unless I approve a diff (saved first in migration\proposed\). Never change Backend\regulations.py rules or regulations_tuned.json.
- No medical claims or advice text of your own; flag anything needing professional review with "(medical review)". Fake demo data only.
- Never invent packages or endpoints: verify on pub.dev or `flutter pub add` + read the docs/source, and check API names against the installed SDK (Flutter 3.47.9 / Dart 3.13.7).
- One state manager (provider + AppStore), one HTTP client (http), built-in Navigator. Import package:material_ui/material_ui.dart (never package:flutter/material.dart). API keys stay on the backend, never in Flutter.
- Label every claim VERIFIED / UNVERIFIED / ASSUMPTION / NOT RUN with file:line evidence. Never say a test passed unless you ran it and saw it pass; give real counts.
- Out of scope: Windows desktop, iOS builds, store releases, deployment.

=== 6. DECISIONS ALREADY MADE (do not re-ask; details in HANDOFF_CODEX.md section 3) ===
Keep real brand/hospital/insurer names in seed data. The three Swift bugs are fixed only in Flutter (done). Schedule day chips stay as iOS. Pulse scanner and wristband stay labelled "Simulated" and never write vitals. HealthTrackerView and ReportsView are not ported. Graphiti memory not wired yet. The scanner keeps all 6 samples incl. 2 real-patient ones I chose to keep, with a "DEMO - not your prescription" label on every result and a confirm step before import. AI proxy: Gemini-only until I add a Groq key; I will add GEMINI_API_KEY/GROQ_API_KEY to Backend\.env myself. Open question from me still pending: keep or remove the green "verified" check on demo doctors (S6); leave it as is until I answer.

=== 7. SCREENSHOTS AND VIDEOS ===
I add iOS screenshots to migration/screenshots/ios/ (next number 21) and recordings to migration/screenshots/ios-video/. When I say "new reference files added": list the folders, add a row per file to REFERENCE_INDEX.md (screen, state, light/dark, slice, render to compare), note it in PROGRESS.md. You cannot watch videos: ask me for 3-8 key frames, or ask before installing ffmpeg (not installed) to extract frames, and port the animation/timing behaviour, not just the still look. One video (ios-video/01_whatsapp_2026-11-02_19-21-14.mp4) is registered but not yet reviewed: ask me what flow it shows when it becomes relevant.

=== 8. HOW TO TALK TO ME ===
Be brief and concrete. Say what you are about to do before long steps. If something is my decision (wording, a Backend diff, a missing reference, a choice between approaches), ask ONE clear question and wait. At the end of each slice give: what changed, real test counts, what is not verified, and the single question "approve this slice?".

START NOW with section 2.
````

## Notes for the owner
- Paste the box into Codex with the working directory set to the repo root. It will verify S1-S7, record that, and go straight into S8, then stop for your approval.
- `migration/PROGRESS.md` is the live "what is done / in progress / next" file; Codex updates it throughout.
- New screenshots go in `migration/screenshots/ios/` (next number 21) and videos in `migration/screenshots/ios-video/`; tell Codex "new reference files added".
