# Migration STATUS

**S8:** Approved at `77001a5`. **S9:** Approved at `b56aaeb` (2026-11-02). **S10:** Approved at `7f3a9a6` + `f5cb87e` (owner confirmation, 2026-11-03). **S13:** Implementation and verification complete; owner approval pending. Sound follow-up: new Android channel `medicine_reminders_v2` explicitly enables sound; Android foreground callback avoids adding a second chime. `flutter analyze` is clean, arm64 debug APK build succeeded, and `adb install -r` returned Success on `D6LJYHF6RWIBXWBI`; app not launched. The previous S13 full suite was 248 passed / 1 skipped; it has not been rerun for this follow-up. No real scheduled delivery has been verified on-device yet. See `05_slice_s13_notifications.md` for behavior, wording, verification and device limits. S10 verification: analyze clean, full suite 164 passed / 1 skipped, six render cases / ten PNGs reviewed against iOS 14/16/17/18, Android and JavaScript web builds succeeded; APK installed on `D6LJYHF6RWIBXWBI`, no launch/input. See the S10 slice doc for differences and unverified source claims.

## Codex verification of S1-S7 (2026-11-02; stopped at discrepancy)

| Check | Result | Evidence |
|---|---|---|
| Initial checkout and history | VERIFIED | `flutter-port`, initially clean; S1-S7 commits present. Approved Backend-only diff: 3 files, +25/-5. |
| Dependencies and analysis | VERIFIED | `flutter pub get` succeeded; `flutter analyze`: No issues found. Flutter was invoked using its documented absolute path because it was not on this shell's PATH. |
| Test suite | VERIFIED | `flutter test`: 117 passed, 1 skipped. |
| S5 refill checklist | VERIFIED | Swift `DataStore.swift:263-275` and Flutter `app_store.dart` `refillMedicine` both add stock, renew expiry only if expired or expiring soon, and clear the low-stock alert. Notification cards call this method (`notification_center_sheet.dart:258`). The earlier handoff wording was imprecise. |
| Phase 3, S1–S4, S6–S7 source checklist | UNVERIFIED | Partially inspected implementation and tests; full independent checklist remains incomplete. Examples inspected: `app_store.dart:157`, `:218`, `:426`, `:483`; `vital_test.dart:10`; `profile_screen.dart:1256`; `main_shell.dart:55`. |
| Cross-cutting scans | UNVERIFIED | Initial scans found no Flutter Material imports or tracked secret filenames; `addVital` appears only in the store and add-vital sheet. Secret-pattern matches were limited to the three expected files, but their contents were not independently classified. |
| Web, parity, phone, backend runtime | NOT RUN | Optional checks; no phone interaction performed. |

2026-11-02: Owner directed S8 to start after the S5 discrepancy was reported. S5 behavior remains unchanged.

2026-11-02 follow-up: VERIFIED targeted evidence for S1 persistence and three Q5 tests (`test/store/app_store_test.dart:91`, `:175`, `:184`, `:206`), S2 Repeat picker (`add_medicine_sheet.dart:324`), S3 translation tests and launch flags (`i18n_test.dart:12`, `launch_options.dart:22`), S4 motion gating (`home_screen.dart:683`, `heartbeat_card.dart:81`), S6 booking and cancelled import tests (`doctors_vault_test.dart:109`, `:361`), and S7 vital boundary and simulation tests (`vital_test.dart:9`, `profile_vitals_test.dart:361`). The initial 117-pass suite ran these tests before S8 changes. UNVERIFIED: remaining detailed checklist items have not all been independently reviewed. Grep rerun found no Material imports or tracked secret filenames, only expected `addVital` sites and old-claim comments; secret-pattern hits remain restricted to the three previously recorded files.

**Current phase:** 5, S13 Notifications / reminders complete; sound follow-up installed and awaiting owner verification/approval. S8-S12 approved; S10 approved at `7f3a9a6` + `f5cb87e`.
**Project root:** `C:\Users\dsaro\Downloads\xcoderzzz-perf-smoothness\xcoderzzz-perf-smoothness\`
**Branch:** `flutter-port`. `main` = `efa663b` (unmodified original). No remote.

## Phase log
| Phase | Docs | State |
|---|---|---|
| 0 Recon | `00_recon.md` | Done |
| 1 Backend | `01_api_contract.md`, `01_backend_run.md`, `proposed/backend_phase1.diff` | Done. CORS diff applied (`f7fae10`) after approval |
| 2 Inventory/plan | `02_swift_inventory.md`, `03_port_plan.md` | Done, all questions answered |
| Setup | `setup_prereqs.md` | VS Code-only workflow, no Android Studio. Toolchain ready |
| 3 Skeleton | `04_flutter_skeleton.md`, `flutter_app/`, `.vscode/` | Analyze clean, 7/7 tests, web ✓ and phone ✓ against the backend (screenshots in `screenshots/flutter/`) |
| 4 Slice S1 | `05_slice_s1_schedule.md`, `flutter_app/lib/{models,store,features/schedule}` | Analyze clean, 31/31 tests, phone ✓ + web ✓. Fixes Q5 a/b/c in place. **Approved by you** |
| 5 Slice S2 | `05_slice_s2_add_medicine.md`, `features/schedule/add_medicine_sheet.dart`, `core/widgets/sheet_scaffold.dart` | Analyze clean, 37/37 tests, parity renders. Approved |
| 5 Slice S3 | `05_slice_s3_shell.md`, `features/{shell,language,profile}`, `core/i18n` | 51 tests, renders, web Hindi ✓. Approved |
| 5 Slice S4 | `05_slice_s4_home.md`, `features/home`, `core/theme/ecg_heartbeat.dart` | 59 tests, renders, installed on phone. Approved |
| 5 Slice S5 | `05_slice_s5_notifications.md`, `features/notifications` | 66 tests, renders, installed on phone. Approved |
| 5 Slice S6 | `05_slice_s6_doctors_vault.md`, `features/{doctors,vault}`, `models/doctor.dart` | 81 tests, renders, installed on phone. Approved |
| 5 Slice S7 | `05_slice_s7_profile_vitals.md`, `features/profile`, `models/{vital,wristband}.dart` | 117 tests, renders, installed on phone. Approved |
| 5 Slice S8 | `05_slice_s8_family.md`, `features/family` | 126 tests, renders, installed on phone. Approved at `77001a5` |
| 5 Slice S9 | `05_slice_s9_emergency_sos.md`, `features/emergency`, `core/platform/emergency_location.dart` | 147 tests, analyze clean, renders reviewed, Android/web builds and APK installation verified; approved at `b56aaeb` |
| 5 Slice S10 | `05_slice_s10_welfare_insurance_savings_diet.md`, `features/{schemes,insurance,savings,diet}` | 164 tests passed / 1 skipped, analyze clean, 10 renders reviewed plus 4 paired comparisons, Android/web builds and APK install verified; approved at `7f3a9a6` + `f5cb87e` |
| 5 Slice S13 | `05_slice_s13_notifications.md`, `core/platform/reminders*`, Notification Center, Schedule and scanner permission copy | 248 passed / 1 skipped before sound follow-up; follow-up analyze clean and arm64 APK installed; app not launched; owner verification/approval pending |
| Handoff | `HANDOFF_CODEX.md`, `/AGENTS.md` | Written for Codex: done / left / rules / commands |

## Phase 3 decisions
- **UI imports:** `package:material_ui/material_ui.dart` everywhere. This is the standalone package from the official 3.47 opt-in guidance. There are no `package:flutter/material.dart` imports.
- **App id:** `com.mediroutine.mediroutine`. Dart package: `mediroutine`.
- **Base URL:** `--dart-define API_BASE_URL`, default `http://localhost:8000` (web, and the phone via `adb reverse`). The phone over Wi-Fi uses the LAN IP.
- **Android network access:** `INTERNET` in the main manifest. Cleartext HTTP in the **debug** manifest only.
- **Packages so far:** `material_ui`, `http`, `provider`, `shared_preferences`, `intl`, `uuid`. **Assets:** Nunito fonts.
- S1: Schedule is the home screen until the app shell (S3). The Phase 3 backend-check screen stays in code and tests.
- S2: the Repeat picker is shown but never saved (exact port of Swift). Visual check uses `test/golden` parity renders at 390×844 with the real fonts.
- S1: drawn pill/capsule icons (Material has none). Font: bundled **Nunito** (SIL OFL), set app-wide (your choice), as the SF Pro Rounded stand-in.

## Decisions
- 2026-11-02: `git init -b main` (approved). All migration work happens on `flutter-port`.
- 2026-11-02: Backend runs natively (uv + Python 3.12) until Docker is installed. CORS is added in `server.py` (approved).
- 2026-11-02: **API keys are hidden.** No Gemini/Groq keys in Flutter. The AI calls move to backend endpoints (design in `03_port_plan.md` §4; the diff comes in slice S11 for approval).
- 2026-11-02: **VS Code only**: the Flutter + Dart extensions (installed, v3.146.0). **No Android Studio**: Android SDK via the command-line tools, plus JDK 21 via `flutter config --jdk-dir`. You test on a real Android phone over USB, with no emulator.
- Proposed (pending your approval): `provider` for state, the built-in `Navigator` for navigation, `http`, `shared_preferences`. The UI import style is decided in Phase 3 from the installed-version docs.
- `regulations.py` rules and `regulations_tuned.json` will not be changed. The only change made was the approved logging fix (2026-11-02).

## Key facts to carry forward
- Windows 11, Git Bash + PowerShell 5.1, git 2.55, Python 3.14.3/3.13/3.12 (uv), uv 0.12.21, Java 27.0.1 (`JAVA_HOME`), WSL2, VS Code 1.143.1.
- **Toolchain (2026-11-02, VERIFIED):**
  - **Flutter 3.47.9 / Dart 3.13.7** stable at `C:\Users\dsaro\Downloads\flutter`. It's on your user PATH; VS Code `dart.flutterSdkPath` points to it.
  - **JDK 21.0.13** at `C:\Program Files\Microsoft\jdk-21.0.13.21-hotspot`, installed by Claude at your request, and set via `flutter config --jdk-dir`. Side effect of the MSI: **machine** `JAVA_HOME` changed from JDK 11 to JDK 21, and its `bin` was added to the machine PATH. Your **user** `JAVA_HOME` (JDK 27) is unchanged and takes priority.
  - **Android cmdline-tools 22.0**, copied from your verified download (SHA-256 matches Google's) to `C:\Users\dsaro\Android\Sdk\cmdline-tools\latest`, and set via `flutter config --android-sdk`.
  - **Android SDK licenses:** all 8 accepted by you (`Sdk\licenses\`).
  - **Installed by Claude:** `platform-tools` (adb 37.0.1), `platforms;android-36`, `build-tools;36.1.0`.
  - `flutter doctor -v` now shows `[√] Android toolchain (Android SDK version 36.1.0) … All Android licenses accepted`, using JDK 21 from the Flutter config.
  - Remaining `[!] Flutter` warning: "flutter binary is not on your path". That's because Claude's shell started before the PATH change; your user PATH has `C:\Users\dsaro\Downloads\flutter\bin`. It clears after you restart the Claude app.
  - `adb devices` shows no phone connected yet.
  - Flutter 3.47.9 Android defaults: compileSdk/targetSdk 36, minSdk 24, NDK 28.2.13676358, Gradle 9.3.1, AGP 9.1.0 (`flutter_tools` sources).
  - `flutter doctor`: Chrome and Edge OK. Visual Studio is missing, which only matters for Windows desktop (out of scope).
- **Not installed:** Docker.
- Flutter stable = 3.47.9 / Dart 3.13.7 (official manifest, 2026-10-29).
- Backend: `GET /health`, `POST /add_episode`, `POST /search`. No auth, CORS for localhost, needs `GEMINI_API_KEY`. Success responses have not been captured yet (no real key).
- Swift app: 23 view files (2 unreachable: `HealthTrackerView`, `ReportsView`), one `DataStore` (~50 `@Published`, 18 `mr_*` UserDefaults keys), no third-party dependencies, and no SwiftData/CloudKit/HealthKit/StoreKit/widgets.
- ⚕️ **Health-safety findings** (`02_swift_inventory.md` §7):
  - The scanner returns canned prescriptions, possibly containing real patient data.
  - Pulse and wristband produce random vitals.
  - The SOS text over-claims what happens.
  - Several "verified safe" style claims appear in text.
  - Clinical thresholds need review.
- Known bugs (Swift ones are fixed in the Flutter port only, per Q5):
  - `markAllDosesTaken` −1 stock
  - no day rollover
  - reseed-all on any empty collection
  - `regulations.py:338-339` "episode stored": **fixed in `Backend/`** (approved diff)

## 🛑 Blocking: real patient data in the repo (2026-11-02)
You confirmed that prescriptions 2 and 3 in `MediRoutine/Services/SamplePrescriptions.swift` (`:118-277`) are **real people**. Per rule 5 I reported this and stopped any further action on it.
- **Where it is:** that file, in **all 7 commits** (`efa663b`…). `migration/03_port_plan.md` in `865ceb2` also named them; that's now redacted in the working tree. This repo has **no remote**, so nothing has been pushed by me.
- The upstream source this folder was downloaded from very likely contains it too. That's outside this repo and outside my control.
- **Options (your decision; nothing done yet):**
  - **(A)** Remove the two prescriptions from `SamplePrescriptions.swift` in a new commit. This is the approved-diff route for the Swift app, but the data **stays in git history**.
  - **(B)** Also rewrite this local, unpushed history so no commit contains them. This breaks rule 5's "never rewrite history", so it needs your explicit OK.
  - **(C)** Leave the Swift source as is; the Flutter port never includes them.
- **Update 2026-11-02:** you first chose (B), then said **"keep the old prescriptions also"** before anything ran. The rewrite was **cancelled**. History, branches and `SamplePrescriptions.swift` are unchanged (verified: 7 commits as before, no `refs/original`). The prepared script and cleaned file exist only in Claude's scratchpad.
- **Decided 2026-11-02 (your choice, after the risk was stated):** the real-patient prescriptions **are included in the Flutter port** too, as in the Swift app. Safeguards I'll apply in S12, with the exact text shown for your OK:
  - a visible "DEMO – not your prescription" label on every scan result
  - a confirm step before any import into the schedule
  - no change to the prescription contents themselves

  This also settles Q1: the scanner **is ported**, with all 6 samples (3 in `SamplePrescriptions.swift` + 3 fictional in `AIPrescriptionScannerView.swift:33-160`).

## Phase 2 answers (details in `03_port_plan.md` §7)
- Q3: no unreachable screens.
- Q5: fix the bugs in the Flutter port (markAll, day rollover, reseed).
- Q6: soften the over-claiming text.
- Q7: 19 iOS screenshots saved in `screenshots/ios/`.
- Q10: Graphiti later.
- **All Phase 2 questions answered (2026-11-02):**
  - Q1: the scanner is ported with all hard-coded samples, as in iOS.
  - Q2: pulse scanner and wristband get a **"Simulated"** label, and simulated values stay out of vitals history.
  - Q8: AI proxy as designed. The `GROQ_API_KEY` will come **later**, so the backend must work Gemini-only until then, with Groq skipped when its key is missing (same as the Swift fallback).
  - Q9: **keep** the real brand names.
  - Schedule day chips: **keep exactly** (header-only behaviour).
  - `regulations.py` bug: **fixed and applied** after your OK on the diff (`proposed/regulations_fix.diff`). Re-tested on a byte-identical copy: unreachable → "FAILED, episode not stored"; in-memory demo → "stored"; off-topic → `rejected_scope`.

## Open items
- None from Phase 2. Waiting on your Flutter SDK + JDK 21 + Android cmdline-tools install (`setup_prereqs.md`), then "approved" for Phase 3.
- **Pending from you:**
  - Install the Flutter SDK + JDK 21 + Android cmdline-tools (`setup_prereqs.md`)
  - Install Docker
  - Add `GEMINI_API_KEY` to `Backend/.env` and say "key added"

## Codex verification of S1-S7 before USB backend recovery (2026-11-28)

| Check | Result | Evidence |
|---|---|---|
| History and protected files at the S7 baseline | VERIFIED | On `flutter-port`. S1–S7 commits present. `git diff --stat efa663b f96b687 -- Backend MediRoutine MediRoutineTests MediRoutineUITests` shows the three approved Backend files only, +25/-5. The current checkout includes later slices and pre-existing local changes. |
| Dependencies, analyzer, and tests | VERIFIED | `flutter pub get --offline` succeeded. Before the USB change, `flutter analyze --no-pub` found no issues and `flutter test --no-pub` passed 310 with 1 golden test skipped on the same app source. |
| Phase 3 and S1–S3 | VERIFIED | Profile backend check (`profile_screen.dart:1260`), four launch profiles (`.vscode/launch.json:7`), Android Internet permission and debug cleartext, Q5 store fixes and persistence tests (`app_store.dart:353,382,1170`, `app_store_test.dart:102,194,209`), Repeat picker state (`add_medicine_sheet.dart:330`), dark-mode persistence (`app_store.dart:305,322`), language fallback and launch flags (`i18n_test.dart:35`, `launch_options.dart:23`). |
| S4–S7 | VERIFIED | Greeting, next dose, and motion gates (`app_store.dart:343,1028`, `heartbeat_card.dart:85`), badge and refill (`notification_center_sheet.dart:97,258`, `app_store.dart:1193`), booking, cancelled import, and summary text (`app_store.dart:1234,1245,1290`, `vault_screen.dart:141`), vital boundaries, simulation labels, and reset (`vital_test.dart:11`, `pulse_scanner_sheet.dart:251`, `wristband_sheet.dart:172`, `profile_screen.dart:1230`). Pulse and wristband code do not call `addVital`. |
| Cross-cutting scans | VERIFIED | One `http` client (`api_client.dart:4,40`), Provider/AppStore, no Flutter Material imports in app code. No tracked secret filenames or matching key patterns in Backend, Flutter, or migration. Old claim matches in app code are comments. |
| Optional runtime checks | VERIFIED / NOT RUN | Laptop and Android USB `/health` returned HTTP 200. Full browser, parity-render, phone feature, and Graphiti write/search checks NOT RUN in this pass. |
