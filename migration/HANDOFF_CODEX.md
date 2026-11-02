# Handoff for Codex: MediRoutine SwiftUI → Flutter port

Written 2026-11-02 by Claude (Sonnet 5.5) at the end of slice S7, because the owner is moving the work to Codex to save tokens. Read this file first, then `migration/STATUS.md`. Everything here is checked against the repo at commit time; claims carry the same labels the owner asked for: **VERIFIED** (I ran it / read the code), **UNVERIFIED**, **ASSUMPTION**, **NOT RUN**.

---

## 1. What this project is

The owner has an iOS app, **MediRoutine** (SwiftUI, in `MediRoutine/`), plus a small Python FastAPI/Graphiti backend (`Backend/`). The goal is a **Flutter port** (Android phone + web on localhost) that looks and behaves like the iOS app, matched against 19 iOS screenshots in `migration/screenshots/ios/`.

- Repo root: `C:\Users\dsaro\Downloads\xcoderzzz-perf-smoothness\xcoderzzz-perf-smoothness\` (git repo, **no remote**).
- Work happens **only on branch `flutter-port`**. `main` (`efa663b`) is the untouched original.
- The Flutter app is in `flutter_app/` (package name `mediroutine`, Android id `com.mediroutine.mediroutine`).
- Docs and evidence are in `migration/`.

The owner reviews and approves **one slice at a time**. They answer in chat with phrases like "Approved, start S8". Do not start a new slice without that.

## 2. Rules you must keep (from the owner's original mission)

1. **Stop at each gate and wait** for the owner's "approved". One slice (UI + state + models + tests) per gate.
2. **Label claims** VERIFIED / UNVERIFIED / ASSUMPTION / NOT RUN with file:line evidence in the docs.
3. **Never invent packages or endpoints.** Verify a package on pub.dev (or `flutter pub add`, then read its source/docs) before using it. Verify Flutter API names against the installed SDK.
4. **Keep `migration/STATUS.md` updated** and write one `migration/05_slice_sN_*.md` per slice (template: `05_slice_s7_profile_vitals.md`).
5. **Git:** commit after each slice on `flutter-port`. **Never force-push, delete files, or rewrite history without the owner's explicit approval.** (I once deleted two generated PNGs by accident and restored them from git; don't do that.) Never print or commit `.env` values. **Scan for secrets before every commit.** If a committed secret is ever found, report it and stop.
6. **Swift app and `Backend/` stay untouched** except diffs the owner approves. Show the diff first (`migration/proposed/*.diff`).
7. **Do not change medication/regulation rules** (`Backend/regulations.py` rules, `regulations_tuned.json`). Make no medical claims. Flag anything needing professional review with ⚕️. Use fake demo data.
8. **One state manager** (`provider` + `AppStore`), **one HTTP client** (`http`), built-in `Navigator`. No new state/routing/HTTP packages.
9. **API keys stay on the backend.** Never put a Gemini/Groq key in Flutter.
10. Out of scope: Windows desktop build, iOS build, store releases, deployment. Phase 7 (extras) only if the owner asks.
11. The owner uses **VS Code only** (no Android Studio). They test on a real Android phone over USB and on web (localhost).
12. When a slice changes user-visible wording, show **before/after** text in the slice doc (owner decision Q6: soften over-claiming text, e.g. "encrypted", "verified", "real-time").

## 3. Decisions already made by the owner (do not re-ask)

| Topic | Decision |
|---|---|
| Brand names / seed data | Keep real brand, hospital, insurer names and helplines as in Swift (fake patient/demo data otherwise) |
| Swift bugs | Fixed **in Flutter only**: (a) `markAllDosesTaken` stock −1 quirk, (b) day rollover (`mr_lastScheduleDate`), (c) reseed only collections never saved. Done in S1 with tests |
| `regulations.py` log bug | Fixed in Backend (approved diff, applied) |
| Wording | Soften over-claims; list in `03_port_plan.md` §7 "Wording to soften" |
| Schedule day chips | Keep exactly as iOS (they only change the date header) |
| Pulse scanner / wristband | Ported with a visible **"Simulated"** label; simulated values are **never written to vitals history** (done in S7) |
| Unreachable screens | `HealthTrackerView`, `ReportsView` are not ported (only their reused parts) |
| Dead code | `askVoiceAssistant` not ported |
| Prescription scanner | **Ported** (S12) with all 6 samples, including 2 that the owner confirmed are **real people** and chose to keep. Safeguards required: visible **"DEMO – not your prescription"** label on every scan result, a **confirm step before importing** into the schedule, contents unchanged. Do not remove those samples; do not rewrite git history (the owner cancelled that) |
| AI proxy | Design in `03_port_plan.md` §4. Gemini works now; **Groq key comes later**, so the proxy must work Gemini-only and skip Groq when `GROQ_API_KEY` is missing. Needs an approved diff |
| Graphiti memory (`/add_episode`, `/search`) | Not wired into Flutter now ("later") |
| Fonts | Bundled **Nunito** (OFL) as the SF Pro Rounded stand-in |
| Notifications | Android scheduled reminders are S13; web gets in-tab only with an explicit "no parity" notice |
| Docker | Not installed; the owner said they'd install it. Backend currently runs natively |

## 4. Current state (end of S7)

| Slice | Scope | State |
|---|---|---|
| Phase 0-2 | Recon, backend run, Swift inventory, plan | Done (`00`, `01_*`, `02`, `03`) |
| Phase 3 | Skeleton + `/health` check screen, VS Code launch configs | Done |
| S1 | Models, `AppStore`, persistence, Schedule tab | Approved |
| S2 | Add Medicine sheet | Approved |
| S3 | Shell: splash, glass dock, tabs, light/dark, i18n (9 languages, 227 phrases), Language sheet, launch flags | Approved |
| S4 | Home dashboard, heartbeat card/ECG | Approved |
| S5 | Notification Center + Refill sheet | Approved |
| S6 | Doctors (list, booking, clinic pass) + Medical Vault (import, add, detail, share, doctor transition summary) | Committed `14f3e83`; **owner approved** (they said "Approved, start S7") |
| **S7** | Profile (telemetry + account), vital cards + chart, Log Vital, **simulated** pulse scanner and wearable sheet, reset to demo data | Committed `f96b687`; **approved by the owner** ("Approved S7"). APK is installed on their phone |

**Verified at the end of S7:** `flutter analyze` → "No issues found!"; `flutter test` → `+117 ~1: All tests passed!` (the ~1 is the golden render file, skipped by default). Run it yourself first; don't trust this line blindly.

### Not done yet (in this order)
| Slice | Scope | Swift sources | Notes |
|---|---|---|---|
| **S8** | Family tab (tab 5) + member profile + add/edit + OTP modal (static) + call/SMS | `Views/FamilySyncView.swift` (585), `FamilyMemberProfileView.swift` (310), `DataStore.swift:458+` (`addFamilyMember`…) | Replace the `PendingTab` for tab 5 in `main_shell.dart`. Soften "encrypted link", "End-to-End Caregiver Security", "Mutual Cryptographic Handshake" (`FamilySyncView.swift:431, 512-517`). Primary-contact rule needs a test. `FamilyMember` model already exists. call/SMS via `url_launcher` (verify the package) |
| **S9** | Emergency SOS sheet: countdown, `tel:112`, SMS body, location | `Views/EmergencyHelpView.swift` (549), `Services/LocationService.swift` | Add the `-sos` launch flag (`SOS=true` dart-define) in `launch_options.dart` (comment already reserves it). Soften "Location Dispatched", "LIVE GPS TELEMETRY", "Sending live GPS coordinates & calling 112" (`:64, 168, 387`): the app must not claim it dispatched anything. Home "Emergency SOS" and Profile SOS row currently show "arrives in slice S9" snackbars (`home_screen.dart`, `profile_screen.dart`). Test the countdown state machine and SMS body text. ⚕️ flag for review |
| **S10** | Govt Health Schemes, Insurance Vault (+ add policy + e-card), Medicine Savings guide, Diet Plan | `GovtHealthSchemesView.swift` (728), `HealthInsuranceVaultView.swift` (592), `MedicineSavingsGuideView.swift` (334), `DietPlanView.swift` (347), seed data in `DataStore.swift:1217-1472, :1543-1847` | `HealthInsurancePolicy` model + `seed_insurance.dart` exist. Home tiles currently show "arrives in slice S10" (`home_screen.dart` `_later(...)`). Soften "N Verified" (`MedicineSavingsGuideView.swift:173`). Tests: savings maths, `daysLeft` |
| **S11** | Backend AI proxy (**diff first, needs approval**) + Voice assistant (record, STT, TTS, history) | `VoiceHealthAssistantView.swift`, `VoiceAssistantEngine.swift`, `SpeechService.swift`, `GroqService.swift`, `GeminiService.swift`, `VoiceAssistantModels.swift`, tests in `MediRoutineTests/VoiceAssistantTests.swift` | Follow `03_port_plan.md` §4 exactly; no prompt or rule changes; emergency forcing as `VoiceAssistantEngine.swift:203-209`. Add Python tests for the moved logic. ⚕️ The seeded canned "AI answers" in the Swift app are medical statements; label them. Web audio format (R6) must be verified or marked UNVERIFIED. `flutter_tts` is already a dependency |
| **S12** | Prescription scanner (the centre dock button) | `AIPrescriptionScannerView.swift` (1014), `Services/SamplePrescriptions.swift` (277) | See the safeguards in §3. The dock "Scan" button currently shows a snackbar ("arrives in slice S12", test in `shell_test.dart`). Soften "0 DRUG-DRUG INTERACTIONS DETECTED … verified safe" (`Models.swift:359-360`) and "AI CLINICAL VALIDATION: N% ACCURACY" (`:535`). Test the keyword `match()` rules and the import scheduling |
| **S13** | Notifications: Android scheduled daily reminders with Taken/Skip, chime + spoken reminder; web in-tab only | `Services/NotificationManager.swift`, `AlertSoundPlayer.swift` | Verify `flutter_local_notifications` docs for the installed version (Android 13+ permission, exact alarms, R10). The Notification Center "Fire Real Notification (2s)" button is a placeholder pointing here |
| Phase 6 | Hardening: Chrome/Edge/Firefox, CORS, Android; write `migration/06_run_guide.md`; Docker Compose check once Docker is installed; success-path `/add_episode` and `/search` tests once the owner adds `GEMINI_API_KEY` to `Backend/.env` | | |

### Open questions waiting on the owner
1. Keep or remove the green "verified" check next to each demo doctor (S6, `doctors_screen.dart`): it implies a verification that doesn't exist. My suggestion: remove it or label the list "Demo doctors".
2. S7 judgement call: the Steps/Sleep/Weight cards no longer show Swift's invented extras (see `05_slice_s7_profile_vitals.md`, difference 1).
3. Install Docker; add `GEMINI_API_KEY` (and later `GROQ_API_KEY`) to `Backend/.env`.

## 5. Environment (VERIFIED on the owner's machine)

- Windows 11, Git Bash + PowerShell 5.1. Python 3.12/3.13/3.14, `uv`.
- **Flutter 3.47.9 / Dart 3.13.7** at `C:\Users\dsaro\Downloads\flutter\bin` (on the user PATH; in a fresh shell run `export PATH=$PATH:/c/Users/dsaro/Downloads/flutter/bin`).
- **JDK 21** at `C:\Program Files\Microsoft\jdk-21.0.13.21-hotspot`, wired with `flutter config --jdk-dir`. Android SDK at `C:\Users\dsaro\Android\Sdk` (cmdline-tools, platform-tools, android-36, build-tools 36.1.0; licenses accepted).
- `adb`: `C:\Users\dsaro\Android\Sdk\platform-tools\adb.exe`. The owner's phone serial is `D6LJYHF6RWIBXWBI` (USB). Use `adb -s D6LJYHF6RWIBXWBI`.
- Backend: runs natively (no Docker). See `migration/01_backend_run.md`. With no `.env` the server refuses to start; for tests I set a **fake** `GEMINI_API_KEY` in the process environment only (never write a `.env`). Phone reaches it through `adb reverse tcp:8000 tcp:8000`.

### Commands
Run from `flutter_app/` unless noted.
```bash
flutter analyze
flutter test                                   # full suite, ~20 s
flutter test test/features/profile_vitals_test.dart --plain-name "Log Vital"
dart format lib test
# parity renders (390x844 @2x, real fonts) -> test/golden/renders/*.png; copy them to ../migration/screenshots/flutter/
flutter test --tags golden --run-skipped --update-goldens test/golden
# phone: build + install, do NOT launch or send input (the owner may be using the phone)
flutter build apk --debug
adb -s D6LJYHF6RWIBXWBI install -r build/app/outputs/flutter-apk/app-debug.apk
# web (served statically from build/web, e.g. python -m http.server 5173)
flutter build web --dart-define API_BASE_URL=http://localhost:8000
# launch flags (the Swift launch arguments): --dart-define NO_SPLASH=true DARK=true TAB=1 ADD_MED=true
```
VS Code launch configs are in `.vscode/launch.json` (Web, Android USB, Android Wi-Fi).

## 6. Architecture of `flutter_app/lib`

```
main.dart                      app + providers; LaunchOptions
core/api/api_client.dart       the one HTTP client (injectable http.Client); /health only so far
core/config/                   app_config (API_BASE_URL dart-define), launch_options
core/i18n/                     translations.dart (generated), language_manager (tr())
core/platform/haptics.dart     HapticFeedback wrapper
core/theme/                    app_theme (AppColors, Palette, liquidGlassDecoration, mono()), ecg_heartbeat, motion, medicine_form_icon
core/util/dates.dart           parseDate, calendarDaysBetween, addMonths
core/widgets/                  sheet_scaffold (showIosSheet, IosSheetScaffold, SheetPillButton), form_section (FormSection, GradientActionButton)
models/                        one file per model group, each with toJson/fromJson (Swift Codable shape)
store/app_store.dart           THE state: ChangeNotifier with every collection + actions + persistence
store/seed_*.dart              demo data ported from Swift (seed_data, seed_documents, seed_doctors, seed_insurance)
features/<screen>/             one folder per screen: schedule, home, notifications, shell, language, profile, doctors, vault, health
```
- **State:** `AppStore extends ChangeNotifier` mirrors Swift `DataStore`. Collections persist as JSON in `shared_preferences` under the Swift keys (`mr_medicines`, `mr_vitals`, …); `kXxx` constants are in the store. Screens use `context.watch<AppStore>()` / `context.read`.
- **Actions** in the store: write (`_write(key, list)`), `notifyListeners()`, call `Haptics.*` like Swift's `HapticManager`.
- **Injectables for tests:** `AppStore(prefs, clock: …, random: …)`. Use them; don't read `DateTime.now()` or `Random()` in widgets directly (use `store.now`).
- **Navigation:** tabs are `store.selectedTab` (0 Home, 1 Schedule, 2 Doctors, 3 Vault, 4 and 6 Profile, 5 Family); root sheets use `showIosSheet`; no router package.
- **UI imports:** `package:material_ui/material_ui.dart` everywhere (the standalone package recommended for Flutter 3.47). `cupertino_ui` only for `CupertinoSwitch`. Do **not** import `package:flutter/material.dart`.
- **Look:** iOS 26 "liquid glass" approximated by `liquidGlassDecoration` (no accent tint, as the screenshots show); palette via `Palette.of(context)` (light/dark); Nunito font; Material icons stand in for SF Symbols.
- **Animations:** looping decorative animations must check `Motion.of(context)`; `test/flutter_test_config.dart` sets `Motion.enabled = false` so `pumpAndSettle` terminates. (A sheet that ignored this made a test hang once.)

## 7. How to do a slice (the loop I used each time)

1. Read the Swift view(s) **in full** (`MediRoutine/Views/...`) and the matching `DataStore` code and models; look at the iOS screenshot if one exists.
2. Port models (`toJson/fromJson`), store actions (with persistence), seed data, then the UI. Cite the Swift file:line in a doc-comment on each ported piece.
3. Apply the Q6 wording rule; note every before/after.
4. Write tests: boundaries for any rule, store actions, then widget tests (`pumpApp` helper in `test/features/*_test.dart`: 390×2800 view, `ensureVisible` before tapping, `pumpAndSettle`).
5. `dart format lib test`, `flutter analyze` (must be clean), `flutter test` (all green).
6. Add golden renders to `test/golden/parity_renders_test.dart`, regenerate, **look at the PNGs next to the iOS screenshots**, fix layout issues, copy to `migration/screenshots/flutter/`.
7. Build the APK and `adb install -r` (don't launch).
8. Write `migration/05_slice_sN_*.md` (what ported with Swift refs, behaviours table, wording changes, differences, ⚕️ items, tests with real output, renders, parity checklist). Update `STATUS.md`.
9. Secret scan, commit on `flutter-port`, then **stop and ask the owner to approve**.

## 8. Gotchas learned the hard way

- `FormSection` upper-cases its header text, so tests must find `'VALUE (BPM)'`, not `'Value (bpm)'`.
- Don't put `Flexible` and `Expanded` in one `Row` (they split 50/50 and truncate labels).
- `setState(() => …)` callbacks must not return a Future.
- Tests: tap off-screen widgets only after `tester.ensureVisible`. Tests that open sheets with `Timer`s must finish or dispose them (cancel in `dispose`).
- Swift `String(format: "%.0f")` rounds exact ties to even; Dart's `toStringAsFixed` doesn't. Use `formatFixed` (`models/vital.dart`) when matching Swift output.
- Swift structs are value types: copy before mutating (see `Doctor.copy()`, `SmartWristbandDevice.copy()`).
- `dart format` / `dart fix` were run over the whole project once, so some older files show formatting-only diffs; that's expected.
- Git on Windows prints "LF will be replaced by CRLF" warnings; they're harmless.
- Golden renders use the test renderer's fonts: Devanagari shows as empty boxes in renders only.
- Never send taps/keys to the owner's phone; install the APK only.
- In the Claude Bash tool, large heredocs containing quotes sometimes fail; write files with the editor tool instead. (Not relevant to Codex, noted for completeness.)

## 9. Where everything is documented

| File | What it holds |
|---|---|
| `migration/STATUS.md` | Running status, decisions, environment, blockers. Update every slice |
| `migration/00_recon.md` | Repo recon |
| `migration/01_api_contract.md`, `01_backend_run.md` | Backend endpoints and how to run it |
| `migration/02_swift_inventory.md` | Full inventory of the Swift app: views, models, DataStore, §7 health-safety findings, seed data |
| `migration/03_port_plan.md` | Architecture choices, Swift→Dart file map, slice backlog, AI proxy design (§4), risks, the owner's answers (§7) |
| `migration/04_flutter_skeleton.md` | Phase 3 skeleton |
| `migration/05_slice_s1…s7_*.md` | One doc per slice (S7 is the newest and best template) |
| `migration/proposed/*.diff` | Approved/proposed diffs to `Backend/` |
| `migration/screenshots/ios/` | The 19 iOS reference screenshots (light mode only) |
| `migration/screenshots/flutter/` | Flutter parity renders and phone/web captures |
| `migration/setup_prereqs.md` | Toolchain setup (VS Code only) |
| `PERF_LOG.md` | Original perf notes from the iOS repo |

## 10. ⚕️ Health-safety notes to keep in mind

- The scanner returns stored sample prescriptions (some are real people's). Label and confirm, as in §3.
- Vital status words (Low/Normal/Elevated/High/Fever) are simple ranges from the original app; unchanged, not clinically reviewed, shown as labels only.
- Pulse scanner and wearable are simulations; keep the labels and never save their numbers as vitals.
- SOS and voice-assistant texts over-claim in Swift; soften and flag for professional review.
- Do not add medical advice text of your own.

## 11. First steps for Codex

1. `git status` and `git log --oneline -5` on `flutter-port`; confirm the working tree is clean.
2. Run `flutter analyze` and `flutter test` in `flutter_app/` and compare with §4.
3. Read `migration/STATUS.md` and `05_slice_s7_profile_vitals.md`.
4. S7 is approved. The owner has not yet answered the doctor "verified" check question (§4). Wait for their "Approved, start S8" message in Codex, then start **S8** following §7. Do not start S8 on your own.
