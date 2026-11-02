# Phase 2: Swift inventory

Source: every Swift file under `MediRoutine/` (17,195 lines in total, including tests). Read on 2026-11-02 with full reads of models, services, and core logic, plus targeted greps for views.
Labels: **VERIFIED** (read in code / command output), **UNVERIFIED**, **ASSUMPTION**. ⚕️ = needs professional (clinical) review.

## 0. Corrections to earlier notes

- `PERF_LOG.md:11` says there is "no Vision OCR" and that scanning makes an optional Gemini/Groq call. **Both statements are wrong for this code.** `AIPrescriptionScannerView.swift:823-837` runs `VNRecognizeTextRequest`, which is on-device OCR. The scanner makes **no** AI call: `GeminiService` and `GroqService` are used only by `VoiceAssistantEngine` (`VoiceAssistantEngine.swift:57-58`). VERIFIED.

## 1. Platform and project facts (VERIFIED, `project.pbxproj`)

| Item | Value | Ref |
|---|---|---|
| Deployment target | iOS 18.5 | `project.pbxproj:410` |
| Targets/devices | iPhone, iPad, Vision (`TARGETED_DEVICE_FAMILY = "1,2,7"`) | `:419, :422` |
| Swift | 5.0 | `:421` |
| Third-party dependencies | **None.** `packageProductDependencies = ()` for all targets, and there is no Podfile or Package.swift | `:114, :137, :160` |
| Entitlements | App Sandbox + user-selected read-only files | `MediRoutine.entitlements` |
| Permissions (Info.plist) | Location when in use, Microphone, Speech recognition | `project.pbxproj:397-399` |
| Not used | Camera usage string is **not found** (the system `UIImagePickerController` handles it). Notification permission is requested at runtime | — |

## 2. Apple frameworks used and their Flutter replacements

Package facts were checked against the pub.dev API on 2026-11-02. "Platforms" are pub.dev's own tags. Versions are not pinned here; Phase 3 adds them via `flutter pub add`.

| Apple API | Where | Flutter replacement | Platforms (pub.dev) | Parity |
|---|---|---|---|---|
| `UserDefaults` + `JSONEncoder` (13 keys) | `DataStore.swift:593-668` | `shared_preferences` 2.5.6 (JSON strings) | android, web ✓ | Full |
| `ObservableObject` / `@Published` / `@EnvironmentObject` | `DataStore.swift:5-123` | `provider` 6.1.5+1 (`ChangeNotifier`) | android, web ✓ | Full |
| `UNUserNotificationCenter` (repeating daily dose reminders with **Taken / Skip** actions) | `NotificationManager.swift:25-170` | `flutter_local_notifications` 22.3.3 + `timezone` 0.11.2 + `flutter_timezone` 5.1.1 | android ✓, web tagged | Android: full (UNVERIFIED until tested). **Web: no parity** for scheduled reminders when the tab is closed (see §8) |
| `VNRecognizeTextRequest` (OCR) | `AIPrescriptionScannerView.swift:823-837` | `google_mlkit_text_recognition` 0.17.1 | **android, ios only** | Android: yes. **Web: no OCR** (the output only selects a canned sample anyway, §7.1) |
| `UIImagePickerController` | `AIPrescriptionScannerView.swift:970-1013` | `image_picker` 1.2.4 | android, web ✓ | Full (web = file/camera chooser) |
| `.fileImporter` (pdf, image, text, data) | `MedicalHistoryVaultView.swift:270-272` | `file_picker` 13.3.1 | score unavailable (UNVERIFIED) | ASSUMPTION: full |
| `UIActivityViewController` (share) | `ReportsView.swift`, `FamilySyncView.swift`, `MedicalHistoryVaultView.swift` | `share_plus` 13.3.1 | android, web ✓ | Web: Web Share API or fallback (UNVERIFIED) |
| `UIPasteboard` | `FamilySyncView.swift` | Flutter `Clipboard` (built in) | all | Full |
| `UIApplication.open(tel:// / sms:)` | Emergency, Family, Schemes, Insurance (see §6) | `url_launcher` 6.3.3 | android, web ✓ | Android: opens the dialer or SMS app. Desktop web: depends on the OS handler (ASSUMPTION) |
| `CLLocationManager` + `CLGeocoder` (reverse geocode) + Apple Maps link | `LocationService.swift:5-87` | `geolocator` 14.1.2 (+ `geocoding` 5.0.1, score unavailable) | geolocator android, web ✓ | Reverse geocoding on web: **likely none** (ASSUMPTION). Maps link → Google Maps URL (a change, needs approval) |
| `AVAudioEngine` recording to 16 kHz mono WAV + silence detection | `SpeechService.swift:52-187, 232-308` | `record` 7.1.2 | android, web ✓ | Web output format may not be WAV (ASSUMPTION, risk R6) |
| `SFSpeechRecognizer` (live partial transcript, last-resort transcriber) | `SpeechService.swift:79-95, 188-197` | `speech_to_text` 7.5.0 | android, web ✓ | Web: browser-dependent (UNVERIFIED) |
| `AVSpeechSynthesizer` (TTS, 10 Indian locales) | `SpeechService.swift:199-226`, `LanguageManager.swift:29-50`, `AlertSoundPlayer.swift:34` | `flutter_tts` 4.2.5 | android, web ✓ | Voice availability per language varies (UNVERIFIED) |
| `AVAudioPlayer` (generated chime WAV) | `AlertSoundPlayer.swift:16-80` | `audioplayers` 6.8.1 | android, web ✓ | Full |
| `UIImpactFeedbackGenerator` / `UINotificationFeedbackGenerator` | `HapticManager.swift:8-18` | Flutter `HapticFeedback` (built in) | android; web no-op | Web: none |
| SF Symbols (e.g. `pills.fill`, `syringe.fill`) | throughout, e.g. `Models.swift:59-67` | Material `Icons.*` | all | **No exact parity.** Nearest-icon mapping |
| `.glassEffect` / materials / blur ("Liquid Glass") | `AppTheme.swift:82-206`, `PERF_LOG.md:32` | `BackdropFilter` + gradients | all | Visual approximation only |
| `TimelineView` + `Canvas` ECG trace | `AppTheme.swift:246-299` | `CustomPainter` + `Ticker` | all | Full |
| Launch arguments `-noSplash -dark -sos -addMed -tab N` | `MediRoutineApp.swift:6`, `DataStore.swift:132-144` | `--dart-define` (and URL query on web) | all | Full |

**Explicitly not used** (VERIFIED by grep of imports, `00_recon`/§1): SwiftData, CloudKit, HealthKit, StoreKit, WidgetKit, WatchConnectivity. The "Apple Watch" wristband is **simulated data only** (§7.3), not HealthKit.

## 3. Models (`MediRoutine/Models/Models.swift`, 626 lines, read in full)

| # | Type | Lines | Notes for port |
|---|---|---|---|
| 1 | `enum AppLanguage` (10 cases, `code` e.g. `hi-IN`, `shortLabel`) | 5-48 | rawValue is a display string with native script |
| 2 | `enum MedicineForm` (6) + SF icon | 51-69 | |
| 3 | `enum MealTiming` (6) | 72-79 | |
| 4 | `struct Medicine` | 82-136 | Defaults: stock 30, threshold 5, expiry +6 months, batch `MR-8204`. Computed: `isLowStock` (`<=`), `daysUntilExpiry` (start-of-day diff), `isExpired` (`<= 0`), `isExpiringSoon` (1-30), `expiryStatusString` (thresholds 0/7/30) |
| 5 | `struct ScheduledDose` | 139-163 | `quantityPerDose()` parses the first token of `doseDescription` |
| 6 | `enum NotificationType` (5) + icon/colour | 166-192 | |
| 7 | `struct AppNotification` + `timeAgoString` (60/3600/86400 s) | 194-212 | |
| 8 | `struct Doctor` (slot arrays, queue, room) | 215-234 | |
| 9 | `struct GovtHealthScheme`, `SchemeStep` | 237-261 | |
| 10 | `enum AppointmentStatus`, `struct DoctorAppointment` | 263-287 | |
| 11 | `enum DocumentCategory`, `struct MedicalDocument` (`keyMetrics` dict) | 290-328 | |
| 12 | `struct ScannedMedicineItem` (`doseHours`, `isAsNeeded`), `ScannedPrescription` | 331-361 | ⚕️ Default `safetyTitle`/`safetyDetail` claim "0 DRUG-DRUG INTERACTIONS DETECTED … Concurrent dosage verified safe" (`:359-360`) |
| 13 | `enum VitalType` (7) + unit + colour | 364-408 | |
| 14 | `struct VitalRecord` + `displayValue` + **`calculateStatus`** | 411-467 | ⚕️ Clinical thresholds: HR <60/≤100; BP sys<120&dia<80 Optimal, ≤129&<80 Elevated, else High (dia defaults to 80); sugar <70/≤110/≤140; temp <36.0/≤37.3; steps ≥8000; sleep ≥7.0 (`:438-466`). **Port exactly, unit-test every boundary** |
| 15 | `struct FamilyMember` | 470-490 | |
| 16 | `struct EmergencyContact` | 493-499 | |
| 17 | `struct DayDoseStat` + `adherencePercentage` (100 when total=0) | 502-512 | |
| 18 | `struct HealthInsurancePolicy` + `daysLeft` | 515-547 | |
| 19 | `struct MedicinePriceComparison` + savings maths | 550-570 | |
| 20 | `struct DietMealPlan` | 573-587 | ⚕️ diet content |
| 21 | `struct VoiceHealthInteraction` | 590-598 | |
| 22 | `struct SmartWristbandDevice` | 601-624 | |

Additional model types in services: `ChatTurn`, `AssistantReply` (+ `parse`, `stripMarkdown`, 8 categories), `VoiceAssistantError` (8 cases), `VoicePrompt.system`, `EmergencyDetector` (`VoiceAssistantModels.swift:5-218`), `SpeechService.RecordingResult` (`SpeechService.swift:9`), `PickerRequest` (`AIPrescriptionScannerView.swift:948`).

## 4. View model: `DataStore` (`ViewModels/DataStore.swift`, 1,847 lines)

Single `ObservableObject` with a static `shared` back-reference (`:6, :128`), used by `NotificationManager`.

**State** (`:8-123`): ~50 `@Published` properties.
- Profile: `isDarkMode`, `currentLanguage`, `userName`, `userEmail`, `userBloodGroup`, `userAllergies`, `emergencyNotes`
- 17 collections: medicines, todaySchedule, familyMembers, vitals, emergencyContacts, adherenceStats, notifications, doctors, appointments, medicalDocuments, govtSchemes, insurancePolicies, medicineSavings, dietMealPlans, voiceInteractions, availableWristbands, plus `connectedWristband`
- 17 sheet flags, schedule search and filter, `isWristbandSyncing`

**Persistence** (VERIFIED `:593-766`): `didSet` → `UserDefaults`.
- Keys: `mr_isDarkMode`, `mr_userName`, `mr_userEmail`, `mr_userBloodGroup`, `mr_userAllergies`, `mr_emergencyNotes`, `mr_language`, `mr_medicines`, `mr_todaySchedule`, `mr_familyMembers`, `mr_vitals`, `mr_emergencyContacts`, `mr_adherenceStats`, `mr_notifications`, `mr_doctors`, `mr_appointments`, `mr_medicalDocuments`, `mr_insurancePolicies`.
- **Not persisted:** govtSchemes, medicineSavings, dietMealPlans, voiceInteractions, wristband state (rebuilt on launch).
- Load rule (`:762-764`): if **any one** of 10 collections fails to load or is empty, `loadMockData()` reseeds **all** mock data. ASSUMPTION: this overwrites saved data in the other collections. Behaviour to port exactly; flagged as risk R9.

**Actions** (VERIFIED):
| Function | Lines | Behaviour summary |
|---|---|---|
| `handleNotificationDoseAction` | 153-199 | Taken/Skip from a notification. Falls back to the **first untaken dose** if the ID isn't found (`:155`). Adds an in-app notification and reschedules all reminders |
| `tr`, `greeting` | 202-215 | Translation; greeting by hour (<12, <17) |
| `nextMedicine` | 217-219 | First untaken, else first |
| `toggleDoseTaken` | 222-246 | Toggles, sets `takenAt`, stock −/+ `quantityPerDose`, low-stock notification, `updateAdherence` |
| `markAllDosesTaken` | 248-261 | ⚠️ Decrements stock by **1** per dose, not `quantityPerDose` (inconsistent with toggle). Port exactly unless you approve a fix |
| `refillMedicine` | 263-275 | +30, extends expiry 6 months if expiring/expired, removes low-stock notifications |
| `deleteMedicine` | 277-283 | Removes the medicine, its doses and its notifications |
| `addScheduledMedicine` | 287-323 | Medicine + one dose per time (empty = stock only/SOS), schedules reminders, sorts |
| `addMedicine` (legacy, single time) | 325-364 | Uses `scheduleMedicineReminder` with a random ID (cannot be cancelled individually) |
| `addVital` | 380-392 | Status via `calculateStatus`; insert at 0 |
| Wristband sync/connect/disconnect | 395-447 | Random telemetry, written into vitals (§7.3) |
| Family / contacts CRUD | 458-494 | First contact becomes primary |
| `overallAdherencePercentage`, `totalDosesSummary`, `updateAdherence` | 497-525 | Updates today's `DayDoseStat` by weekday `EEE` or the last entry |
| `generateDoctorShiftSummary` | 532-591 | Text dossier. ⚕️ Contains hard-coded "Chronic Conditions: Hypertension, Dust Allergy" (`:549`) and claims "Verification: Encrypted & Patient-Authorized" (`:541`) and "Verified by MediRoutine Biotech" (`:589`), with no encryption or verification behind them |
| `loadMockData` | 768-1180 | Seed data (§9) |
| `bookAppointment` | 1182-1214 | Moves slot from available to filled; random token `TOKEN-#XXXX-NN` |
| `initializeGovtSchemes` | 1217-1472 | Static scheme content |
| `add/deleteInsurancePolicy` | 1474-1491 | |
| `askVoiceAssistant` | 1493-1541 | **Dead code: no callers** (VERIFIED by grep). Canned medical answers ⚕️. Not to be ported unless you ask |
| `initializeInsuranceAndSavings` | 1543-1847 | Insurance, savings, diet, and voice-history seed |

**No day rollover** (VERIFIED): no code resets `todaySchedule` at midnight. The only `startOfDay` use is the expiry maths (`Models.swift:109-110`). Each dose keeps its creation date, and reminders repeat daily by hour and minute (`NotificationManager.swift:131-133`). Port exactly; flagged as R8.

## 5. Services (`MediRoutine/Services/`)

| File | Lines | Role | Key facts |
|---|---|---|---|
| `NotificationManager.swift` | 221 | Local notifications | Category `MEDICINE_REMINDER`, actions `TAKEN_ACTION` "✓ Mark as Taken" / `SKIP_ACTION` "✕ Skip Dose" (`:12-46`). Permission alert/badge/sound (`:58-70`). `sendImmediateDoseAlert` test (3 s) (`:73-111`). `scheduleDoseNotification` repeating daily at the dose's hour:minute, id `dose_<uuid>` (`:114-138`). `scheduleAllUpcomingDoses` removes **all** pending, then re-adds untaken (`:162-170`). Foreground: banner + chime + spoken "Medicine reminder. Time to take X." (`:173-190`). Tap body → Schedule tab (`:212-214`) |
| `VoiceAssistantModels.swift` | 218 | AI types | Errors, `VoiceAPIKeys` from `Secrets.plist` (`:39-58`), `VoiceHTTP` error parsing, `AssistantReply.parse` (JSON extraction, category whitelist, markdown strip), `VoicePrompt.system` ⚕️ (safety rules, `:180-201`), `EmergencyDetector` (EN + HI phrases, `:206-217`) |
| `VoiceAssistantEngine.swift` | 243 | Turn orchestration | States idle/listening/transcribing/thinking/speaking/failed. Transcribers **Groq → Gemini → Apple live transcript**; chat **Groq → Gemini** (`:57-58, :166-199`). Forces emergency + appends "Please call 112…" if missing (`:203-209`). History capped at 8 turns (`:53, :213-215`) |
| `GroqService.swift` | 96 | Groq API | Whisper `whisper-large-v3-turbo` multipart (`:5, :25-53`). Chat `openai/gpt-oss-120b`, temp 0.3, max_tokens 1200, `reasoning_effort: low`, JSON mode (`:7, :57-89`). Bearer key |
| `GeminiService.swift` | 86 | Gemini API | Model `gemini-3.8-flash` (overridable via `GEMINI_MODEL`) (`:6, :16`). Transcribe = inline base64 WAV (`:27-39`). Chat with systemInstruction, temp 0.3, 1024 tokens, JSON (`:43-60`). Key in `x-goog-api-key` header (`:71`) |
| `SpeechService.swift` | 308 | Mic + STT + TTS | Records 16 kHz mono WAV with silence detection; live Apple transcript; TTS at 0.95 rate with en-IN/en-US fallback |
| `LocationService.swift` | 87 | GPS | When-in-use permission, best accuracy, reverse geocode, Apple Maps URL `https://maps.apple.com/?ll=…&q=Emergency+Patient+Location` (`:78`) |
| `LanguageManager.swift` | 304 | i18n + TTS | Static dictionaries for 9 languages (`:57-300`, Hindi ≈48 keys). Missing key → Hindi → English fallback (`:13-26`). 27 distinct `tr("…")` keys are used in Views (grep) |
| `AlertSoundPlayer.swift` | 81 | Chime | Synthesises a chime WAV in code (`:43-80`) and speaks text |
| `SamplePrescriptions.swift` | 277 | Scanner fixtures | See §7.1 ⚕️ |
| `HapticManager.swift` | 19 | Haptics | |
| `AppTheme.swift` | 440 | Design system | Colours/gradients, LiquidGlass, dock background, hologram shimmer, ECG `TimelineView` + `Canvas`, card modifiers |

## 6. Screens (`MediRoutine/Views/`, 23 files)

**Root:** `MediRoutineApp` shows a splash screen, then `MainTabView` (`MediRoutineApp.swift:10-19`). Dark mode comes from the store (`:19`).

**Tabs** (`MainTabView.swift:11-56`), each wrapped in `NavigationView` with a hidden bar:

| Tab | View | Dock button |
|---|---|---|
| 0 | `HomeDashboardView` | Home |
| 1 | `MedicineScheduleView` | Schedule |
| 2 | `DoctorAppointmentsView` | Doctors (highlighted for 2 or 3) |
| 3 | `MedicalHistoryVaultView` | (no own button; reached via Home/Profile/Doctors) |
| 4, 6 | `ProfileView` | Profile (highlighted for 4/5/6) |
| 5 | `FamilySyncView` | (reached via Home/Profile) |

The centre dock button opens the AI scanner (`MainTabView.swift:182-190`).

**Root sheets (12)** are driven by store flags (`MainTabView.swift`): Add Medicine, Prescription Scanner, Pulse Scanner, SOS/Emergency, Language, Notification Center, Govt Schemes, Insurance Vault, Medicine Savings, Diet Plan, Voice Assistant, Wristband.

| Screen file | Lines | Sub-views | Opened from | Store actions / external | Notes |
|---|---|---|---|---|---|
| `SplashScreenView` | 94 | 1 | app start | — | Skipped with `-noSplash` |
| `MainTabView` | 336 | 5 (dock, centre scan button) | root | — | `repeatForever` 2.2 s on dock button (`PERF_LOG.md:27`) |
| `HomeDashboardView` | 1,139 | 8 | tab 0 | toggleDoseTaken, refill, delete, greeting, nextMedicine, latestVital; opens SOS, Language, Notifications, Schemes, Insurance, Savings, Diet, Voice, Pulse; jumps to tabs 1/3/5/6 | Live heartbeat `Timer` (`PERF_LOG.md:24`) |
| `MedicineScheduleView` | 299 | 1 | tab 1 | toggleDoseTaken, markAllDosesTaken, AddMedicine sheet, test alert (`:60`) | Filters All/Pending/Taken + search |
| `AddMedicineView` | 349 | 1 | root sheet, Schedule | addMedicine | |
| `DoctorAppointmentsView` | 774 | 6 | tab 2 | bookAppointment; booking sheet, appointment pass sheet; → tab 3 | |
| `MedicalHistoryVaultView` | 788 | 5 | tab 3 | `.fileImporter`, add document, doctor shift pass, detail, share | Direct `store.medicalDocuments.insert` (`:324, :644`) |
| `ProfileView` | 816 | 1 | tab 4/6 | AddVitalSheet, Wristband, Pulse, SOS, `loadMockData` (reset), → tabs 2/3/5 | Uses `DynamicVitalCard`/`DynamicSplineChart` from `HealthTrackerView.swift` |
| `FamilySyncView` | 585 | 3 | tab 5 | add/delete member; Add Member sheet; OTP pairing modal (static digits, `:286, :293`); tel, share, clipboard, `Link` | → `FamilyMemberProfileView` (NavigationLink) |
| `FamilyMemberProfileView` | 310 | 3 | Family (push) | updateFamilyMember; edit sheet; tel/sms (`:47, :66`) | |
| `NotificationCenterView` | 456 | 4 | root sheet | refillMedicine; add test alert (`:74`), refill sheet; direct notifications mutations (`:153, :171-182, :427`) | |
| `EmergencyHelpView` | 549 | 2 | root sheet (SOS) | 5 s countdown → `tel://112` + SMS composer with name, blood group, address, maps link (`:425-474`); medical info sheet; location permission (`:51`) | ⚕️ see §7.4 |
| `LanguageSelectionView` | 140 | 2 | root sheet | sets `currentLanguage` | |
| `GovtHealthSchemesView` | 728 | 3 | root sheet | detail sheet; `tel://14555` (`:283`), scheme helplines (`:676`) | Static content |
| `HealthInsuranceVaultView` | 592 | 7 | root sheet | add/delete policy; add sheet; e-card modal; helpline tel (`:290`); `Link` | |
| `MedicineSavingsGuideView` | 334 | 3 | root sheet | — | Static content ⚕️ (generic substitution claims) |
| `DietPlanView` | 347 | 3 | root sheet | — | Static content ⚕️ |
| `VoiceHealthAssistantView` | 317 | 2 | root sheet | owns `VoiceAssistantEngine` (`:8`); inserts interactions (`:195`) | |
| `SmartWristbandConnectionView` | 542 | 2 | root sheet, Profile | connect/disconnect/sync | Simulated (§7.3) |
| `BiometricPulseScannerView` | 261 | 1 | root sheet, Profile, HealthTracker | addVital | ⚕️ random BPM (§7.2) |
| `AIPrescriptionScannerView` | 1,014 | 2 (+ `ScannerCorner`, `RealImagePickerView`) | centre button | addMedicine / addScheduledMedicine, inserts vault document (`:893-945`) | ⚕️ §7.1 |
| `HealthTrackerView` | 540 | 4 | **never instantiated** (VERIFIED grep) | — | Unreachable screen; only `AddVitalSheetView`, `DynamicVitalCard` and `DynamicSplineChart` are reused |
| `ReportsView` | 297 | 1 | **never instantiated** (VERIFIED grep) | generateMedicalReportText, share | Unreachable screen |

## 7. Health-safety findings ⚕️ (port exactly unless you decide otherwise; no changes made)

1. **Prescription scanner returns canned prescriptions, not the user's.** OCR text is only used to keyword-match one of 3 stored prescriptions. With no match, it **cycles** through them (`SamplePrescriptions.swift:20-36`), and importing schedules those medicines with reminders for the current user (`AIPrescriptionScannerView.swift:893-945`). A real user who scans their own prescription would get **someone else's regimen**, including psychiatric medicines (`SamplePrescriptions.swift:119-204`; details deliberately not repeated here) or paediatric doses.
   - **The fixtures also look like transcriptions of real prescriptions:** named doctors with registration numbers, a named adult with a psychiatric diagnosis, and a named 4-year-old with her weight (`SamplePrescriptions.swift:118-123, 205-210`). **You confirmed on 2026-11-02 that these are real people.** That makes this real patient health data. It is in every commit of this local repo (`efa663b` onward; this repo has no remote). Earlier versions of these migration docs (`865ceb2`) quoted some of the details; those quotes are now redacted. See `03_port_plan.md` §7.
   - **Second sample set (found via your screenshots):** `AIPrescriptionScannerView.swift:33-160` contains 3 more prescriptions. They belong to the app's own fictional family (Ayush/Rohan/Sunita Sharma, "Sample 1 of 3" in `screenshots/ios/03_scanner_idle.jpg`) and are used by the manual sample switcher (`:472-480`, `:873-890`). These are fictional, though they name real hospitals.
2. **Pulse scanner fakes a measurement.** It saves `Int.random(in: 71...77)` as a heart-rate vital labelled "Biometric optical scan" (`BiometricPulseScannerView.swift:243, 257`).
3. **Wristband sync fakes telemetry.** Random HR 72-76, steps, and SpO2 are written into vitals history as "Synced from Apple Watch…" (`DataStore.swift:404-414`).
4. **SOS:**
   - The UI says "Sending live GPS coordinates & calling 112" (`EmergencyHelpView.swift:387`). In reality it opens the dialer and an SMS composer with **no recipient** (`:453-470`). Nothing is sent automatically.
   - The fallback alert is titled "Location Dispatched" (`:64`) even though nothing was dispatched.
5. **Unsupported safety claims in text:**
   - "0 DRUG-DRUG INTERACTIONS DETECTED … verified safe" (`Models.swift:359-360`)
   - "Encrypted & Patient-Authorized" and "Verified by MediRoutine Biotech" (`DataStore.swift:541, 589`)
   - Hard-coded chronic conditions in the dossier (`:549`)
6. **Clinical thresholds** in `VitalRecord.calculateStatus` (`Models.swift:438-466`) and the voice system prompt (`VoiceAssistantModels.swift:180-201`) need clinical review. They will be ported byte-for-byte.
7. **Dead code** `askVoiceAssistant` holds canned medical advice (`DataStore.swift:1493-1541`). It will not be ported.

## 8. Reminders on the web: honest status

- **Android:** ASSUMPTION, to be verified in the notifications slice. `flutter_local_notifications` can schedule daily repeating notifications with action buttons, matching `UNCalendarNotificationTrigger(repeats: true)` + Taken/Skip. It needs `timezone` setup and Android notification/exact-alarm permissions; I'll read the package docs for the installed version.
- **Web: no parity.**
  - A web page cannot fire a scheduled reminder when the tab or browser is closed, unless you have a push server plus a service worker, which is out of scope.
  - While the tab is open, the app can show in-app alerts and (with permission) browser notifications at dose time. Action buttons (Taken/Skip) on browser notifications are not reliably supported (UNVERIFIED).
  - pub.dev lists `web` for `flutter_local_notifications`. **What it supports on web is UNVERIFIED** and will be read from its docs before relying on it.
  - The web build will show a visible notice: "Reminders only work while this page is open."

## 9. Seed and mock data

Seeded on first launch: `loadMockData` (`DataStore.swift:768-1180`), `initializeGovtSchemes` (`:1217-1472`), `initializeInsuranceAndSavings` (`:1543-1847`), wristbands (`:96-120`), and `SamplePrescriptions`.

It uses a default user "Ayush" / "Ayush Sharma", `ayush@mediroutine.com`, and **real organisation and brand names**: Star Health, HDFC ERGO, Niva Bupa, Medi Assist TPA, Fortis Gurugram, GSK, Crocin, Glycomet, Apple Watch, Noise, Boat. It also includes real-looking helplines (e.g. `1800 425 2255`, `14555`). Government scheme content is presented as factual (⚕️ / accuracy review).

## 10. Existing tests (to port as Dart tests where they apply)

- `MediRoutineTests/VoiceAssistantTests.swift` (388 lines). Unit tests for:
  - `AssistantReply.parse` (JSON, code fences, plain text), `EmergencyDetector` (EN + HI), and the system prompt contents
  - Key placeholder rejection
  - Groq/Gemini request building and parsing via a URL protocol stub
  - WAV silence detection
  - Engine fallback order, all-fail, and forced emergency; blank question ignored
  - Live-key tests, skipped without keys (`:262-294`)
- `MediRoutineTests/MediRoutineTests.swift`: an empty example.
- `MediRoutineUITests/PerfBaselineUITests.swift`: screenshot baseline + scroll/tab/sheet perf, run with `-noSplash`. These are iOS-specific; the Flutter equivalent would be integration tests, out of scope unless requested.
