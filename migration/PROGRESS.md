# PROGRESS (live log, kept by whoever is building)

**Rule:** update this file at the start of every work session, before every long step (build, big test run), after every finished step, and at every commit. Commit it together with the work. Newest log entries go at the top of the Log. Keep entries short and factual (what, result, evidence such as test counts). Never write a claim you did not check; use VERIFIED / UNVERIFIED / ASSUMPTION / NOT RUN.

## Now
- **Builder:** Codex (took over from Claude after S7)
- **Current slice:** S13 Notifications / reminders (authorized; WIP `352a480`, verified work now in progress)
- **Current step:** S13 implementation complete; owner approval pending. VERIFIED final format/analyze/test, web build, debug APK build, exact-source `adb install -r` Success on `D6LJYHF6RWIBXWBI`, staged whitespace check and secret scan. App not launched.
- **State of the repo:** VERIFIED branch `flutter-port`, initial HEAD `352a480`; initial working tree clean. All S13 files are staged together for the single slice commit.

## Slice board
| Slice | Scope | Status | Commit | Tests | Phone | Owner approval |
|---|---|---|---|---|---|---|
| Phase 3 | Skeleton + /health screen | done | `0c374de` | 7 | installed | yes |
| S1 | Schedule + store + persistence (+ Q5 fixes) | done | `3dafc68` | 31 | installed | yes |
| S2 | Add Medicine sheet | done | `cc81cb0` | 37 | - | yes |
| S3 | Shell, dock, i18n, language sheet | done | `bfc74a8` | 51 | installed | yes |
| S4 | Home dashboard | done | `adbd14d` | 59 | installed | yes |
| S5 | Notification Center | done | `f56ac7e` | 66 | installed | yes |
| S6 | Doctors + Vault | done | `14f3e83` | 81 | installed | yes |
| S7 | Profile, vitals, simulated pulse + wearable | done | `f96b687` | 117 | installed | yes |
| S8 | Family + member profile + OTP | approved | `77001a5` | 126 passed, 1 skipped | reinstalled, not launched | yes |
| S9 | Emergency SOS | approved | `b56aaeb` | 147 passed, 1 skipped | installed, not launched | yes |
| S10 | Govt Schemes, Insurance, Savings, Diet | approved | `7f3a9a6` + `f5cb87e` | 164 passed, 1 skipped | reinstalled, not launched | yes |
| S11 | Backend AI proxy + Voice assistant | approved | `984dba7` | 195 + 22 pytest | installed, not launched | yes |
| S12 | Prescription scanner (real reader; demo samples removed) | approved | `20535a3` | 226 + 56 pytest | installed, not launched | yes |
| S13 | Notifications (Android reminders) | awaiting owner approval | this S13 slice commit | 248 passed, 1 skipped | reinstalled, not launched | pending |
| Hardening | Browsers, CORS, run guide, Docker | not started | | | | |

## Open questions for the owner
1. Keep or remove the green "verified" check next to each demo doctor (S6)?
2. Owner to add `GEMINI_API_KEY` (later `GROQ_API_KEY`) to `Backend/.env`; install Docker.
3. The owner's video `migration/screenshots/ios-video/01_whatsapp_2026-11-02_19-21-14.mp4` is not reviewed: what flow does it show?

## Blockers
- None currently identified.

## Log (newest first)
- 2026-11-03 (Claude): Independent review of Codex's S13 (408395f). VERIFIED by Claude: branch flutter-port, tree clean, diff 352a480..408395f = 21 files, all under flutter_app/ and migration/ (no Backend/Swift changes, no deletions); Gradle desugaring + manifest (RECEIVE_BOOT_COMPLETED, SCHEDULE_EXACT_ALARM, 3 receivers) match the plugin README; flutter analyze clean; flutter test 248 passed / 1 skipped (own run); no key values in tracked files. Code read: reminder service, store hooks, main.dart wiring, permission-once logic. NOT RUN by anyone: real notification delivery, permission prompts, actions, reboot, Doze on the phone. Minor note: the Android foreground check polls plugin status every 20 s while the app runs.
- 2026-11-03 (Codex): S13 implementation complete, owner approval pending. VERIFIED final format, analyze clean, full suite 248 passed / 1 skipped, web/APK builds, exact APK install Success on `D6LJYHF6RWIBXWBI` (not launched), staged diff clean and secret scan clear. This is the single S13 slice commit.
- 2026-11-03 (Codex): VERIFIED staged `git diff --check` clean; secret scan found no secret-like values/files in staged diff. Exact-source APK built successfully (27.6s); latest `adb install -r` is still waiting despite ADB reporting the phone connected. App not launched. Waiting for install response before commit.
- 2026-11-03 (Codex): VERIFIED exact-source web build succeeded (95.7s) with API_BASE_URL define; three flutter_tts 4.2.5 Wasm dry-run warnings remain. Building exact APK candidate next.
- 2026-11-03 (Codex): VERIFIED final `flutter test --reporter compact`: 248 passed, 1 skipped (41s), after wording and permission-check ordering corrections. Rebuilding final web/APK and reinstalling the exact source now.
- 2026-11-03 (Codex): VERIFIED final `dart format lib test`: 111 files, 0 changes; `flutter analyze`: No issues found (6.9s). Starting final full test run after scanner permission copy and Android foreground monitor fixes.
- 2026-11-03 (Codex): During final review, corrected scanner import permission copy to describe the permission requirement rather than promise a system prompt after every import. Android foreground monitor now checks current notification permission/time-zone readiness before consuming a due reminder. Final format/analyze/test/build/install rerun pending.
- 2026-11-03 (Codex): VERIFIED final debug APK built with JDK 21.0.13; `adb install -r` returned `Success` on `D6LJYHF6RWIBXWBI`. App not launched and no input sent. Full suite 248 passed / 1 skipped, analyze clean, final web build succeeded. Slice doc, final scans and commit remain.
- 2026-11-03 (Codex): VERIFIED final-source web build succeeded (79.8s) with API_BASE_URL define. Three optional Wasm dry-run warnings remain in flutter_tts 4.2.5; standard JavaScript build succeeded. Rebuilding debug APK for final install.
- 2026-11-03 (Codex): VERIFIED final `flutter test --reporter compact`: 248 passed, 1 skipped (58s), after one-time permission request and scanner copy change. `flutter analyze`: clean. Rebuilding web/APK and reinstalling this final source next.
- 2026-11-03 (Codex): VERIFIED final `flutter analyze`: No issues found (26.4s). Starting full suite after the one-time permission request hook and scanner confirmation copy change.
- 2026-11-03 (Codex): VERIFIED final targeted `test/store/reminder_actions_test.dart`: 7 passed, including one-time permission request for the first scheduled add, no permission for stock-only SOS medicine, and persisted Taken action. Running analyze/full suite on this final code before rebuilding/reinstalling.
- 2026-11-03 (Codex): VERIFIED final-source `flutter build web --dart-define API_BASE_URL=http://localhost:8000` succeeded (91.7s); optional Wasm dry-run still warns on three upstream flutter_tts 4.2.5 JS interop casts. Building final debug APK for reinstall.
- 2026-11-03 (Codex): VERIFIED final-source `flutter analyze`: No issues found (114.3s); full `flutter test --reporter compact`: 247 passed, 1 skipped (1:19). The web prompt foreground handling and status-card heading were changed after the first builds/install; rebuilding final web/APK and reinstalling next.
- 2026-11-03 (Codex): VERIFIED debug APK built with Android SDK `C:\Users\dsaro\Android\Sdk` and JDK 21.0.13; first Java 27 attempt failed, process-local JDK 21 retry succeeded. ADB saw `D6LJYHF6RWIBXWBI`; `adb install -r build/app/outputs/flutter-apk/app-debug.apk` returned `Success`. App not launched and no input sent. S13 docs/scans/commit remain.
- 2026-11-03 (Codex): APK build FAILED at Gradle semantic analysis: Java class-file major 71 (Java 27) is unsupported by Gradle 9.3.1. The repository's documented JDK 21 is being selected process-locally for a retry; no project build config was changed for this issue.
- 2026-11-03 (Codex): VERIFIED `flutter build web --dart-define API_BASE_URL=http://localhost:8000` succeeded. It emitted three flutter_tts 4.2.5 warnings in Flutter's optional Wasm dry-run; JavaScript output built to `build/web`. Building Android debug APK next.
- 2026-11-03 (Codex): VERIFIED full `flutter test --reporter compact`: 245 passed, 1 skipped; `flutter analyze`: No issues found. Starting the web compile check.
- 2026-11-03 (Codex): VERIFIED S13 targeted rerun: 30 tests passed across reminder core/store, web prompt, Notification Center and Schedule widgets; added no-medicine/stock-only and persisted Taken cases are included. `flutter analyze`: No issues found. Beginning full-suite run.
- 2026-11-03 (Codex): VERIFIED S13 starting state: branch `flutter-port`, HEAD `352a480`, clean before mandated formatting. Read AGENTS, handoff, progress/status, S11/S12 slice docs and all eight WIP paths. `dart format lib test` formatted four S13 files; `flutter analyze` clean; baseline `flutter test --reporter compact` 226 passed / 1 skipped. Beginning completion of Android setup and app/UI wiring.
- 2026-11-03 (Claude): S13 started and PAUSED mid-way at the owner's request: Codex continues from migration/CODEX_CONTINUE_S13.md, Claude reviews afterwards. Uncommitted-then-WIP-committed: reminder service layer (reminders.dart, reminders_android.dart, reminders_web.dart), packages flutter_local_notifications 22.3.3 / timezone 0.11.2 / flutter_timezone 5.1.1, store reminder methods (+142 lines). NOT RUN: format, analyze, tests, Android gradle/manifest setup, wiring in main.dart, UI, in-app alert, phone install. Nothing of S13 is verified.
- 2026-11-03 (Claude): Owner approved S12 (20535a3). Starting S13 notifications.
- 2026-11-03 (Claude): S12 built as a REAL reader at the owner's request (all demo/sample data removed from the Flutter app). New Backend/vision.py (`POST /ai/prescription`: Gemini + Groq readers, Gemini reconciliation, deterministic dose slots, disagreement flags, model fallback) applied on the owner's direct request (diff in migration/proposed/backend_vision.diff). VERIFIED: pytest 56 passed, flutter analyze clean, flutter test 226 passed / 1 skipped, APK installed. Real-key test on 4 synthetic handwriting-font pages OK; real handwriting accuracy NOT RUN (owner will test). S12 awaiting owner test and approval.
- 2026-11-03 (Claude): Owner approved S11 (984dba7). Starting S12 prescription scanner.
- 2026-11-03 (Claude): S11 Flutter voice assistant built. VERIFIED: flutter analyze clean, flutter test 195 passed / 1 skipped, pytest 22 passed, APK + web builds OK, APK installed on the phone with `adb reverse 8000` (not launched). Real keys (Backend/.env, git-ignored): /ai/chat answered in all 10 languages, Hindi chest-pain flagged Emergency, /ai/transcribe returned the exact English sentence. Fixed a Latin-1 decoding bug in ApiClient. NOT RUN: mic, speech output and language voices on the phone. S11 awaiting owner phone check and approval.
- 2026-11-03 (Claude): Owner approved the Backend AI proxy diff; APPLIED via `git apply` (Backend/ai.py, tests/test_ai.py new; server.py, requirements.txt, .env.example edited). VERIFIED 22 pytest tests pass in the real Backend folder. Real provider calls NOT RUN (no keys). Next: Flutter voice assistant.
- 2026-11-03 (Claude): Owner approved S10 (7f3a9a6 + f5cb87e) and started S11. Wrote the Backend AI proxy as migration/proposed/backend_ai_proxy.diff (ai.py with /ai/chat + /ai/transcribe, server.py include_router, httpx in requirements, .env.example, tests/test_ai.py). VERIFIED in a scratch copy: 22 pytest tests pass (no network, fake keys), server imports with the router, `git apply --check` OK. NOT APPLIED: Backend/ is untouched until the owner approves. Real Groq/Gemini calls NOT RUN (no keys). Next: Flutter voice assistant against this contract.
- 2026-11-03 (Claude): Took over from Codex (tokens exhausted). Independently re-ran S10 state: analyze clean; full suite had 1 FAILURE (schedule_screen_test 'shows the seeded doses'), not 164 clean as claimed. Cause: dose_row_card.dart used the real clock for isExpiringSoon while the test pins 2026-10-27, so it broke on 2026-11-03. Fixed to use store.now; full suite now VERIFIED 164 passed / 1 skipped, analyze clean. S10 owner approval still pending.
- 2026-11-02 (Codex): VERIFIED staged review: 49 files, zero credential-pattern hits, zero sensitive filenames, zero Swift/Backend changes; `git diff --cached --check` clean. Owner also confirmed the phone installation. S10 ready for its single commit on flutter-port; awaiting approval before S11.
- 2026-11-02 (Codex): VERIFIED Android debug and JavaScript web builds succeeded; `adb -s D6LJYHF6RWIBXWBI install -r` returned Success. No launch/input. Ten renders copied; four paired comparisons inspected. S10 doc, STATUS and reference index updated; preparing staged secret scan and one slice commit. Existing flutter_tts Kotlin/Wasm build warnings remain.
- 2026-11-02 (Codex): VERIFIED final S10 format clean, analyze clean, full suite 164 passed / 1 skipped and 6 golden cases passed (10 renders). Fixed a 4px carousel overflow exposed by the full run. Building Android/web next; APK will be installed without launching.
- 2026-11-02 (Codex): VERIFIED targeted suite 26 passed and 6 S10 golden tests passed. Inspected all 8 initial renders; tightened review-label spacing and insurance rows, added detailed price/meal renders and refined insurance card decoration. Full checks and phone build remain.
- 2026-11-02 (Codex): Implemented S10 screens in order: schemes (2 targeted tests pass), insurance, savings, diet. Home entries wired. Added policy persistence/notification actions, source-data generator and explicit review labels. Starting arithmetic, persistence and widget tests before parity renders.
- 2026-11-02 (Codex): Owner approved S9 at `b56aaeb` and authorized S10. Four-screen slice source review started; one commit at the end.
- 2026-11-02 (Codex): VERIFIED corrected S9 APK reinstall returned Success; no app launch/input. Final full tests 147 passed / 1 skipped and analyze clean. Preparing secret scan and commit on flutter-port; S10 remains gated.
- 2026-11-02 (Codex): VERIFIED final permission-status correction: analyze clean, full suite 147 passed / 1 skipped. Rebuilding Android/web and reinstalling the corrected APK; render UI unchanged.
- 2026-11-02 (Codex): Final review corrected undetermined permission to unavailable rather than denied. Strengthened exact-state assertions; rerunning checks/builds and reinstalling final correction before commit.
- 2026-11-02 (Codex): VERIFIED S9 debug APK reinstall returned Success; no app launch/input. Full tests 147 passed / 1 skipped; analyze clean; three renders inspected and copied; Android/web builds successful. Slice doc and STATUS updated. Preparing secret scan and slice commit, then waiting for owner approval.
- 2026-11-02 (Codex): VERIFIED full test suite 147 passed / 1 skipped; analyze clean. Debug APK built; web build with SOS=true and NO_SPLASH=true succeeded (existing flutter_tts Wasm dry-run warnings). Copying reviewed renders and installing APK without launch.
- 2026-11-02 (Codex): VERIFIED nine SOS widget tests pass (including foreground cancellation), ten state/location/SMS tests passed in targeted run. Full run initially exposed a test scroll-settling issue; corrected and rerunning full checks before builds.
- 2026-11-02 (Codex): S9 SOS/countdown/Medical Info renders generated and visually inspected; reference comparison shows the same hierarchy with softened copy and an unavailable location state. Targeted tests exposed test-helper/scroll-finder issues, now corrected; preparing full analysis/tests and Android/web builds.
- 2026-11-02 (Codex): S9 first pass implemented: pure countdown state machine, injected foreground location adapter, SOS/medical/contact sheets, Home/Profile entry points and SOS launch option. Geolocator resolved to 14.0.1; verified installed API signatures. Analyze and targeted tests in progress.
- 2026-11-02 (Codex): Owner approved S8 at `77001a5` and authorized S9. Read EmergencyHelpView and LocationService in full; S9 source/reference review in progress.
- 2026-11-02 (Codex): VERIFIED latest debug APK build and `adb -s D6LJYHF6RWIBXWBI install -r` returned Success; no launch/input. Format/analyze clean; 126 tests passed / 1 skipped. Sheet revision ready for secret scan and commit, then owner review.
- 2026-11-02 (Codex): VERIFIED format clean, analyze clean, full tests 126 passed / 1 skipped. Copying inspected S8 renders and building debug APK before USB reinstall.
- 2026-11-02 (Codex): VERIFIED seven Family widget tests and S8 render generation pass. Inspected OTP/Add Member next to iOS 12/13: borderless fields, popup chevrons, mono section labels, equal-half toggle and bullet security card present. Starting format/analyze/full tests before APK build.
- 2026-11-02 (Codex): Implemented dense borderless sheet inputs, popup relationship pickers, mono headers and OTP demo/security layout. Added Add/Edit and OTP style regression tests; running checks and renders.
- 2026-11-02 (Codex): Owner rejected S8 sheet input styling; replacing floating-label fields and dropdowns with dense borderless fields and app-styled popup pickers. Tests, renders and reinstall pending.
- 2026-11-02 (Codex): VERIFIED S8 restyle full tests 124 passed / 1 skipped, analyze clean, debug APK rebuilt and `adb install -r` returned Success. App not launched; owner review pending. Preparing restyle commit.
- 2026-11-02 (Codex): VERIFIED S8 restyle analyze clean and full tests 124 passed, 1 skipped. Building APK for reinstall; owner review pending.
- 2026-11-02 (Codex): S8 styled controls and regenerated Family, OTP and Add Member renders inspected against iOS references; header overlap corrected. Running full checks and rebuilding before reinstall.
- 2026-11-02 (Codex): Replaced S8 stock buttons and list tiles with app-styled pill, circle and row controls; checks and render comparison in progress.
- 2026-11-02 (Codex): Owner rejected S8 header styling. Reworking all S8 controls and parity; grep inventory reported to owner. S1–S7 controls remain unchanged.
- 2026-11-02 (Codex): S8 committed as `5c71924` after staged secret-pattern scan; awaiting owner review.
- 2026-11-02 (Codex): VERIFIED S8 debug APK installation returned Success; no launch. Slice documentation records profile audit and visual differences. Preparing secret scan and commit.
- 2026-11-02 (Codex): VERIFIED analyze clean and full test suite 124 passed, 1 skipped. Building debug APK for requested phone install; profile checklist and slice documentation remain.
- 2026-11-02 (Codex): VERIFIED five Family interaction tests; regenerated and inspected S8 renders. OTP and Add Member now use grouped sections and six OTP boxes; spacing and typography remain approximate. Running full checks next.
- 2026-11-02 (Codex): Reworked Add Member grouping and validation and OTP controls; targeted tests and updated renders pending.
- 2026-11-02 (Codex): VERIFIED rebuilt debug APK and `adb -s D6LJYHF6RWIBXWBI install -r` returned Success; app not launched. Reviewed existing S8 renders against iOS references: OTP/Add Member require visual parity fixes; invalid form input currently gives no feedback. S8 remains incomplete.
- 2026-11-02 (Codex): Owner requested reinstall and UI/UX check; building current S8 work in progress for USB installation. Visual parity fixes remain outstanding.
- 2026-11-02 (Codex): VERIFIED `dart format lib test`, `flutter analyze` clean, `flutter test` 123 passed and 1 skipped. S8 four renders generated and inspected; OTP and Add Member need parity fixes. No S8 commit or latest APK install.
- 2026-11-02 (Codex): VERIFIED four Family interaction tests and S8 render generation pass. Inspected four renders: OTP and Add Member visibly diverge from iOS references; profile has no provided screenshot. Full suite and parity fixes remain. Formatting completed; running checks next.
- 2026-11-02 (Codex): VERIFIED four Family interaction tests pass, including mocked call/SMS, CRUD and OTP. Generating S8 parity renders next.
- 2026-11-02 (Codex): Added Family interaction tests and an injectable launcher for test isolation; targeted test run in progress. S8 remains incomplete.
- 2026-11-02 (Codex): Added editable demo OTP and relation selection; VERIFIED `flutter analyze` clean. Tests and phone install for this latest change NOT RUN.
- 2026-11-02 (Codex): Corrected S5 handoff and verification; checked additional S1–S7 evidence and grep invariants. Remaining detailed checklist and S8 completion remain in progress; see STATUS.
- 2026-11-02 (Codex): VERIFIED Swift refill logic is conditional as in Flutter; corrected S5 checklist and withdrew the earlier failure. Completing remaining verification and S8.
- 2026-11-02 (Codex): VERIFIED `adb -s D6LJYHF6RWIBXWBI install -r` returned Success for the debug APK. App was not launched. S8 remains incomplete.
- 2026-11-02 (Codex): VERIFIED debug APK build succeeded with process-local Android SDK and JDK paths. ADB listed no devices; installation NOT RUN. Awaiting USB debugging connection.
- 2026-11-02 (Codex): Owner requested reinstall on USB phone. Debug build and installation NOT YET RUN; S8 remains incomplete.
- 2026-11-02 (Codex): Full suite FAILED (117 passed, 2 failed, 1 skipped) due to Family layout assertions; added a Material ancestor and reduced header padding. VERIFIED targeted Home/Profile rerun: 32 passed. Full suite after that fix NOT RUN; S8 remains incomplete and uncommitted.
- 2026-11-02 (Codex): VERIFIED `flutter analyze` clean after S8 first-pass UI. Full test suite and visual comparison NOT RUN for this pass.
- 2026-11-02 (Codex): Added first-pass Family screen, member profile, forms, static OTP demo and URL launcher 6.3.3 (pub.dev verified). UI and integration NOT YET VERIFIED; next format and analyze.
- 2026-11-02 (Codex): VERIFIED S8 targeted store tests: 2 passed after initializing the test binding. Family UI, full suite, renders and phone install NOT RUN.
- 2026-11-02 (Codex): S8 started: reviewed Family screenshots and Swift family/contact actions; added store CRUD and primary-contact rule. Tests added but NOT RUN; UI, parity and phone checks NOT RUN.
- 2026-11-02 (Codex): Owner directed start of S8 following the S5 discrepancy report. S8 source and reference review in progress; no S5 behavior changed.
- 2026-11-02 (Codex): VERIFIED `flutter analyze` clean and `flutter test` 117 passed, 1 skipped. FAILED S5 checklist: conditional expiry renewal in `flutter_app/lib/store/app_store.dart:448`; stopped before S8 as requested. Remaining checklist and runtime checks NOT RUN / UNVERIFIED.
- 2026-11-02 (Codex): VERIFIED initial branch `flutter-port` and clean working tree. S1-S7 verification in progress; next run Flutter checks and checklist.
- 2026-11-02 (Claude): S7 approved by the owner; handoff, AGENTS.md, start prompt and reference index written; new reference image `20_scanner_import_all_partial.jpg` and a video registered. Next: Codex verifies S1-S7, then S8.
