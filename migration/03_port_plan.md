# Phase 3+ port plan: SwiftUI → Flutter (Android + web)

Based on `02_swift_inventory.md`. Package facts come from the pub.dev API (2026-11-02). Versions will come from `flutter pub add` in Phase 3; nothing is pinned from memory.

## 1. Architecture choices (one of each)

| Concern | Choice | Why (2-3 lines) |
|---|---|---|
| State | **`provider` + one `AppStore extends ChangeNotifier`** | Maps 1:1 to `DataStore: ObservableObject` + `@EnvironmentObject`, so the logic ports line by line. Flutter Favorite, tagged android+web, 150/160 pub points. `flutter_riverpod` is not tagged for web on pub.dev. Screens use `context.select`/`Selector` so only the parts that change rebuild (avoids the perf problem in `PERF_LOG.md:15-17`). |
| Navigation | **Built-in `Navigator` + `showModalBottomSheet`, with tabs driven by `store.selectedTab`** | The Swift app has no URL routing: tabs are an `Int` switch (`MainTabView.swift:11-56`), plus 12 flag-driven sheets and one push. The built-in API mirrors that without an extra package. `go_router`'s pub.dev score is currently unavailable. |
| HTTP | **`http`** (dart-lang) | 160/160 points, android+web, and simple enough for the 3-5 backend calls. One `ApiClient` class with an injectable `http.Client`, so tests can stub it (mirrors the URLProtocol stub in `VoiceAssistantTests.swift`). |
| Storage | **`shared_preferences`** | Equivalent of `UserDefaults`. It keeps the same `mr_*` keys and JSON-per-collection shape (`DataStore.swift:593-766`). There is no iOS → Android data migration (separate devices), so the Dart JSON format is new. |
| UI library | **Decided in Phase 3** | Material and Cupertino are being split out of the core SDK. I'll read the docs for the installed Flutter (expected 3.47.9) and pick **one** import style for the whole app. |

**No backend calls exist in the Swift app today.** The new backend usage is (a) `/health` for the Phase 3 skeleton and (b) an AI proxy for the voice assistant (§4). Graphiti memory (`/add_episode`, `/search`) is unused by iOS, so it won't be wired in unless you ask (Q10).

## 2. Folder layout (feature-first) and Swift → Dart file map

```
flutter_app/lib/
  main.dart, app.dart
  core/      config/ (base URL per platform), api/ (ApiClient), storage/, theme/, i18n/, platform/ (haptics, launcher, location, tts, notifications)
  models/    one file per model group
  store/     app_store.dart (+ seed_data.dart, govt_schemes_data.dart, insurance_seed_data.dart)
  features/  <feature>/ … screens + widgets
flutter_app/test/  mirrors lib/
```

| Swift file | Dart file(s) | Slice |
|---|---|---|
| `MediRoutineApp.swift` | `lib/main.dart`, `lib/app.dart` | S3 |
| `Models/Models.swift` | `lib/models/{language,medicine,schedule,notification,doctor,scheme,document,scan,vital,family,contact,stats,insurance,savings,diet,voice,wristband}.dart` | S1 (core), then each slice adds its own |
| `ViewModels/DataStore.swift` (logic) | `lib/store/app_store.dart` | S1, grows per slice |
| `DataStore.swift` seed data (`:768-1180, :1217-1472, :1543-1847`, `:96-120`) | `lib/store/seed_data.dart`, `govt_schemes_data.dart`, `insurance_seed_data.dart` | per slice (fake data, see Q9) |
| `Services/AppTheme.swift` | `lib/core/theme/app_theme.dart`, `glass.dart`, `ecg_heartbeat.dart` | S3 |
| `Services/LanguageManager.swift` | `lib/core/i18n/translations.dart`, `language_manager.dart` | S3 |
| `Services/HapticManager.swift` | `lib/core/platform/haptics.dart` | S1 |
| `Services/AlertSoundPlayer.swift` | `lib/core/platform/alert_sound.dart` | S13 |
| `Services/NotificationManager.swift` | `lib/core/platform/notifications.dart` | S13 |
| `Services/LocationService.swift` | `lib/core/platform/location_service.dart` | S9 |
| `Services/SpeechService.swift` | `lib/features/voice/speech_service.dart` | S11 |
| `Services/VoiceAssistantModels.swift` | `lib/features/voice/assistant_models.dart` (client-side parts only) | S11 |
| `Services/VoiceAssistantEngine.swift` | `lib/features/voice/voice_assistant_controller.dart` | S11 |
| `Services/GroqService.swift`, `GeminiService.swift` | **Moved to backend** `Backend/ai.py` (keys hidden). The Flutter side gets `lib/core/api/ai_api.dart` | S11 |
| `Services/SamplePrescriptions.swift` | `lib/features/scanner/sample_prescriptions.dart` (pending Q1) | S12 |
| `Views/SplashScreenView.swift` | `lib/features/splash/splash_screen.dart` | S3 |
| `Views/MainTabView.swift` | `lib/features/shell/main_shell.dart`, `glass_dock.dart` | S3 |
| `Views/MedicineScheduleView.swift` | `lib/features/schedule/schedule_screen.dart` | **S1** |
| `Views/AddMedicineView.swift` | `lib/features/schedule/add_medicine_sheet.dart` | S2 |
| `Views/HomeDashboardView.swift` | `lib/features/home/home_screen.dart` + widgets | S4 |
| `Views/NotificationCenterView.swift` | `lib/features/notifications/notification_center_sheet.dart` | S5 |
| `Views/DoctorAppointmentsView.swift` | `lib/features/doctors/…` | S6 |
| `Views/MedicalHistoryVaultView.swift` | `lib/features/vault/…` | S6 |
| `Views/ProfileView.swift` | `lib/features/profile/profile_screen.dart` | S7 |
| `Views/HealthTrackerView.swift` (only `AddVitalSheetView`, `DynamicVitalCard`, `DynamicSplineChart`) | `lib/features/vitals/{add_vital_sheet,vital_card,spline_chart}.dart` | S7 (screen itself pending Q3) |
| `Views/SmartWristbandConnectionView.swift` | `lib/features/wristband/…` | S7 (pending Q2) |
| `Views/BiometricPulseScannerView.swift` | `lib/features/pulse/…` | S7 (pending Q2) |
| `Views/FamilySyncView.swift`, `FamilyMemberProfileView.swift` | `lib/features/family/…` | S8 |
| `Views/EmergencyHelpView.swift` | `lib/features/emergency/…` | S9 |
| `Views/LanguageSelectionView.swift` | `lib/features/language/language_sheet.dart` | S3 |
| `Views/GovtHealthSchemesView.swift`, `HealthInsuranceVaultView.swift`, `MedicineSavingsGuideView.swift`, `DietPlanView.swift` | `lib/features/{schemes,insurance,savings,diet}/…` | S10 |
| `Views/VoiceHealthAssistantView.swift` | `lib/features/voice/voice_assistant_sheet.dart` | S11 |
| `Views/AIPrescriptionScannerView.swift` | `lib/features/scanner/…` | S12 (pending Q1) |
| `Views/ReportsView.swift` | — | not ported unless Q3 says so |
| `DataStore.askVoiceAssistant` | — | dead code, not ported |
| `MediRoutineTests/VoiceAssistantTests.swift` | `test/features/voice/…`, plus `Backend` pytest for the moved provider logic | S11 |

## 3. Ordered backlog of vertical slices

Each slice delivers its UI, state, models, any API calls, and tests. It is run on web and on your Android phone, and ends with a parity checklist plus a gate where you approve before the next slice starts.

| Slice | Phase | Scope | Key tests |
|---|---|---|---|
| S0 | 3 | Skeleton: `flutter create --platforms=android,web`, config with base URL per platform (`--dart-define`), `ApiClient.health()`, a screen showing the `/health` result, VS Code `launch.json` | ApiClient health parsing + error handling |
| **S1** | **4 (first slice)** | **Core models + AppStore + persistence + Schedule tab**: list, All/Pending/Taken filter, search, toggle taken (stock −/+), mark all taken, low-stock notification, adherence update | `Medicine` expiry/low-stock maths, `ScheduledDose.quantityPerDose`, toggle/markAll stock rules (incl. the `-1` quirk), persistence round-trip, widget test of filter/search |
| S2 | 5 | Add Medicine sheet (`addMedicine`, `addScheduledMedicine`) | Dose creation and sorting, member count |
| S3 | 5 | App shell: splash, glass dock + centre button, tabs, light/dark, i18n `tr()` + Language sheet, launch flags | `translate` fallback chain (regional → Hindi → key), greeting hours |
| S4 | 5 | Home dashboard (hero, next medicine, quick actions, heartbeat card, ECG) | widget smoke tests, `nextMedicine` |
| S5 | 5 | Notification Center (in-app list, read/clear, refill, test alert in-app) | refill rules (expiry extension, removal of low-stock notification) |
| S6 | 5 | Doctors + booking + pass; Medical Vault + file import + doctor shift summary + share | `bookAppointment` slot moves, dossier text |
| S7 | 5 | Profile + Add Vital + vital cards/chart (+ wristband, pulse per Q2) | **every `calculateStatus` boundary**, `displayValue` |
| S8 | 5 | Family + member profile + edit + OTP modal (static) + call/SMS | CRUD, primary contact rule |
| S9 | 5 | Emergency SOS: countdown, `tel:112`, SMS body, location | countdown state machine, SMS body text |
| S10 | 5 | Govt Schemes, Insurance Vault (+ e-card), Medicine Savings, Diet Plan | savings maths, `daysLeft` |
| S11 | 5 | **Backend AI proxy** (diff for approval) + Voice Assistant (record, STT, TTS, history) | Dart: `AssistantReply`-equivalent parsing, controller state machine. Python: provider fallback, emergency forcing, prompt contents (ports of `VoiceAssistantTests`) |
| S12 | 5 | Prescription scanner (per Q1) | `match()` keyword rules, import scheduling |
| S13 | 5 | **Notifications (separate slice):** Android scheduled daily reminders with Taken/Skip, chime + spoken reminder; web in-tab only, with an explicit "no parity" notice | reschedule-all logic, action handling |
| — | 6 | Hardening (Chrome/Edge/Firefox, CORS, Android), `06_run_guide.md` | — |

## 4. Backend AI proxy (design only; the diff will be shown for approval in S11)

Decided 2026-11-02: keys stay on the server. This is a direct port of `GroqService`, `GeminiService`, `VoicePrompt`, `AssistantReply.parse` and `EmergencyDetector` into `Backend/`. **No prompt or rule changes.**

- `POST /ai/chat`
  - Request: `{question, history:[{role,content}], language_code, health_context}`
  - Response: `{answer, category, is_emergency, action, language_code}`
  - The server builds the system prompt (the client cannot override the safety rules), tries Groq then Gemini, parses, and forces emergency + "112" exactly as `VoiceAssistantEngine.swift:203-209` does.
- `POST /ai/transcribe` (multipart audio)
  - Response: `{text}`
  - Tries Groq Whisper, then Gemini. The Flutter app falls back to on-device `speech_to_text` text, mirroring the Apple-transcript fallback.
- New env vars: `GROQ_API_KEY`, plus optional `GROQ_CHAT_MODEL`, `GROQ_WHISPER_MODEL`, `GEMINI_CHAT_MODEL`. The Gemini key already exists.
- Python dependencies: ASSUMPTION that `httpx` is already installed transitively (it was in the venv log), but it isn't pinned in `requirements.txt`. The diff will add it explicitly.

## 5. Risks

| # | Risk | Impact | Mitigation |
|---|---|---|---|
| R1 | Reminders on web can't fire with the tab closed | Core feature gap on web | Explicit "no parity" + in-tab notice (S13). Android is the reliable reminder platform |
| R2 | Scanner fakes results / possible real patient data (`02` §7.1) | Patient-safety + privacy | Blocked on Q1 |
| R3 | Fake vitals from pulse/wristband (`02` §7.2-7.3) | Misleading health data | Blocked on Q2 |
| R4 | Java 27 vs Android Gradle toolchain; no Android Studio (so no bundled JDK); `sdkmanager` now deprecated in favour of the Android CLI | Android build failure | JDK 21 via `flutter config --jdk-dir`, plus the command-line SDK (`setup_prereqs.md` §2). Verify with `flutter doctor -v` in Phase 3 |
| R5 | Material/Cupertino package split | Import churn | Read installed-version docs in Phase 3 and pick one style |
| R6 | Web audio recording format (likely not WAV) vs Whisper/Gemini input | Voice on web fails | Verify in S11; the backend accepts the format or the client converts. Otherwise mark it UNVERIFIED/no parity |
| R7 | STT/TTS voices for 10 Indian languages vary by device/browser | Partial language support | Same fallback as iOS (en-IN → en-US); document per platform |
| R8 | No day rollover (`02` §4) | Schedule never resets | Port exactly; you decide on a fix (Q5) |
| R9 | `loadData` reseeds **all** mock data if any collection is empty (`DataStore.swift:762-764`) | User data could be overwritten (ASSUMPTION) | Port exactly + a test that documents the behaviour; flag for your decision (Q5) |
| R10 | `flutter_local_notifications` exact-alarm / notification permissions on Android 13+ | Reminders silently not shown | Read the package docs for the installed version in S13 |
| R11 | SF Symbols → Material icons, Liquid Glass → blur | Visual parity is approximate | You compare screenshots (Q7) |
| R12 | Phone ↔ backend networking (LAN IP, firewall, cleartext) | Phone can't reach the backend | `adb reverse` first, or LAN + debug-only cleartext; verify in Phase 3 |
| R13 | `geocoding` on web, and `file_picker` / `go_router` scores unavailable on pub.dev | Unknown web support | Verify via package docs before use; web fallback = coordinates only |
| R14 | `tel:`/`sms:` on desktop browsers | SOS on desktop web may do nothing | Show the number on screen; mark it no parity on desktop |

## 6. Questions for you (batched)

- **Q1. Scanner** (`02` §7.1). (a) Port as is: a demo that always returns a stored sample. (b) Port it **clearly labelled "DEMO – not your prescription"**, replace the 3 real-looking prescriptions with obviously fake ones, and require a confirm step before import. (c) Skip the scanner for now. Also: **are prescriptions 2 and 3 (`SamplePrescriptions.swift:118-277`) real people?** If so, they should be removed from git history; that is a rewrite and needs your explicit OK.
- **Q2. Pulse scanner & wristband** generate random vitals. Port as is, port with a visible **"Simulated"** label that keeps simulated values out of the vitals history, or skip?
- **Q3. Unreachable screens** `HealthTrackerView` and `ReportsView`: skip (my default, since the iOS app never shows them) or port?
- **Q4.** Confirm the dead `askVoiceAssistant` is not ported.
- **Q5. Known bugs:** port exactly (my default under rule 7), or fix with a diff for your review?
  - (a) `markAllDosesTaken` −1 stock
  - (b) no day rollover
  - (c) reseed-all on any empty collection
  - (d) the `regulations.py` "episode stored" log line
- **Q6. Unsupported claims text** ("verified safe", "Encrypted & Patient-Authorized", "Verified by MediRoutine Biotech", "Location Dispatched", "Sending live GPS… calling 112"): keep verbatim or soften? Softening is a wording change, not a rule change.
- **Q7. iOS screenshots:** please send one per screen and state, ideally light + dark. The list is in `PERF_LOG.md:35-48`: Home, Schedule (All/Pending/Taken/search), Doctors (+booking, pass), Vault (+add doc, shift pass), Profile, Family (+member, OTP), all 12 root sheets, and scanner idle/scanning/result. If you have no Mac to capture them, say so, and I'll treat the SwiftUI code as the only reference.
- **Q8. AI proxy** (§4): OK to design it like this? You'd also need to add `GROQ_API_KEY` to `Backend/.env`. Otherwise it is Gemini-only, with Groq skipped.
- **Q9. Seed data** uses real insurer, hospital, brand names and helplines (`02` §9). Keep, or replace with clearly fictional names?
- **Q10. Graphiti memory:** iOS never uses it. Leave it unused (my default), or should the voice assistant store and recall via `/add_episode` and `/search`?

## 7. Your answers (2026-11-02) and what they change

| Q | Your answer | Effect on the plan |
|---|---|---|
| Q1 extra | **Yes, prescriptions 2 and 3 are real people** | You chose to **keep them** in the Swift repo (the history rewrite was cancelled before it ran) **and include them in Flutter** (2026-11-02). |
| Q1 | (settled by the above) | The scanner **is ported** in S12 with all 6 samples, plus a "DEMO – not your prescription" label on results and a confirm step before import. Prescription contents are unchanged |
| Q2 | **Yes, the "Simulated" label** (confirmed) | Pulse scanner and wristband are ported with a visible "Simulated" label. Their random values are **not** written into vitals history |
| Q3 | **No** | `HealthTrackerView` and `ReportsView` are not ported. Their reused parts (`AddVitalSheetView`, `DynamicVitalCard`, `DynamicSplineChart`) still are |
| Q4 | (not answered) | Default: dead `askVoiceAssistant` is not ported |
| Q5 | **Fix the bugs** | Fixed in the **Flutter port only** (the Swift app stays untouched). Each fix gets a test, and the diff is shown in its slice (proposed fixes below). `regulations.py` (d) is backend code, so it's not included unless you say so |
| Q6 | **Soften** | Wording only, no logic change. The list is below; I'll show exact before/after text in each slice for your OK |
| Q7 | Screenshots shared (19, iOS, light mode) | Saved to `migration/screenshots/ios/`; they are the parity reference. Dark mode and some sheets/states are missing (listed below) |
| Q8 | **Design OK; Groq key later** | S11 builds the proxy as in §4. Without `GROQ_API_KEY` the backend skips Groq and uses Gemini only (the same fallback as `VoiceAssistantEngine.swift:166-199`). Groq-specific paths stay UNVERIFIED until the key exists |
| Q9 | **Keep** | Real brand, hospital and insurer names stay in the seed data as-is |
| Day chips | **Keep exactly** | Schedule day chips change only the date header, as in iOS (`MedicineScheduleView.swift:11-29`) |
| `regulations.py` (d) | **Fix** | Diff in `proposed/regulations_fix.diff`: `remember()` returns success, and the loop logs "FAILED, episode not stored" when it fails. Scope rules, thresholds and prompts are unchanged. Tested: unreachable server → FAILED; in-memory → stored; off-topic → still `rejected_scope`. **Applied 2026-11-02 after your approval** |
| Q10 | **Later** | Graphiti is not wired into the Flutter app now |

### Proposed bug fixes (Flutter only, each with a test)
- **(a) `markAllDosesTaken`:** decrement by `quantityPerDose`, the same as `toggleDoseTaken` (Swift `DataStore.swift:255` uses `-1`). It also raises the low-stock notification like toggle does.
- **(b) Day rollover:** store a `mr_lastScheduleDate`. On launch and on app resume, if it isn't today:
  - reset every dose to not taken (clear `takenAt`)
  - keep each dose's hour and minute but move its date to today
  - recompute adherence for the new day

  Past days are not back-filled. That keeps it a minimal fix, not a new feature.
- **(c) Reseed:** seed **only collections whose key has never been saved**, not every collection whenever one is empty. A list you emptied on purpose stays empty.

### Wording to soften (Q6)
These were found by grep and in the screenshots. Exact replacements come per slice.
- `Models.swift:359-360`: "0 DRUG-DRUG INTERACTIONS DETECTED … verified safe"
- `AIPrescriptionScannerView.swift:535`: "AI CLINICAL VALIDATION: N% ACCURACY"
- `DataStore.swift:541, 549, 589`: "Encrypted & Patient-Authorized", the hard-coded chronic conditions, "Verified by MediRoutine Biotech"
- `EmergencyHelpView.swift:64, 168, 387`: "Location Dispatched", "LIVE GPS TELEMETRY", "Sending live GPS coordinates & calling 112"
- `ProfileView.swift:164, 477, 609, 632`: "Real-time clinical vitals", "encrypted medical documents", "112 / 108 direct dispatch", "Protected on-device with Secure Enclave"
- `FamilySyncView.swift:431, 512-517`: "encrypted link", "End-to-End Caregiver Security", "Mutual Cryptographic Handshake…"
- `MedicalHistoryVaultView.swift:304-308`: "cryptographically verified … encrypted vault"
- `DoctorAppointmentsView.swift:36, 262`: "certified specialists", "Live Queue" (static numbers)
- `MedicineSavingsGuideView.swift:173`: "N Verified"

### Screenshot ↔ code notes (VERIFIED)
- **Schedule** (`04_schedule.jpg`):
  - Day chips Today/Mon…Sun only change the date header. The list itself is not filtered by day (`MedicineScheduleView.swift:11-29`).
  - "Mon" maps to today+0 regardless of the real weekday (`:14`).
  - There is a member filter (`:23, :159`). The All/Pending/Taken chips are on **Home** (`01_home.jpg`), not Schedule. This corrects `02_swift_inventory.md` §6. The store's `scheduleFilterStatus` and `scheduleSearchText` are never read by any view.
  - **Decision needed:** port the day chips exactly (header only, Q5 doesn't cover this), or treat it as bug (d)?
- **Voice assistant** (`19_voice_assistant.jpg`) shows seeded canned answers from `initializeInsuranceAndSavings`, e.g. specific missed-dose advice. ⚕️ These are medical statements shown as AI answers.
- **Missing screenshots** that would help: dark mode (at least Home), Doctors booking sheet + appointment pass, vault add-document + doctor shift pass, wristband sheet, pulse scanner, language sheet, family member profile, insurance add-policy + e-card, scanner **result** state.
