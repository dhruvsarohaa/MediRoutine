# MediRoutine Performance Log

Branch: `perf/smoothness`
Rule: zero visual change. Every fix must be justified by a measurement, confirmed by a re-measurement, and pass screenshot parity against `VisualBaseline/`.

## Phase 0: Discovery

### UI framework
- **100% SwiftUI.** No UIKit screens.
- UIKit is used only for bridges and services: `UIImagePickerController` wrapper (`RealImagePickerView` in `AIPrescriptionScannerView.swift`), share sheet (`ReportsView.swift`), `UIImpactFeedbackGenerator` (`HapticManager.swift`), `UIApplication` (`NotificationManager.swift`).
- No `AVCaptureSession` or Vision OCR. The camera is the system picker, and "scanning" is a simulated animation plus an optional Gemini/Groq network call.
- Navigation uses the soft-deprecated `NavigationView`. Tabs are a custom `switch` over `store.selectedTab` with a custom `LiquidGlassBottomDock`.

### State architecture (main perf risk, to be confirmed by measurement)
- A single `DataStore: ObservableObject` with about 50 `@Published` properties (all data collections, 17 sheet-presentation flags, search text, wristband sync state).
- 24 views observe it through `@EnvironmentObject`. Any `@Published` change (for example, typing in schedule search or toggling a sheet flag) invalidates every observing view body that's on screen, including `MainTabView`, which hosts all 12 root sheets.
- 13 collections persist in `didSet` with synchronous `JSONEncoder` + `UserDefaults` writes on the main thread for every mutation.

### Perpetual animation and timer inventory
| File | Mechanism | Notes |
|---|---|---|
| `Services/AppTheme.swift:299` | `TimelineView(.animation(minimumInterval: 1/30))` + `Canvas(rendersAsynchronously:)` | ECG trace, already throttled |
| `Services/AppTheme.swift:237` | `repeatForever` linear 3.5 s | Shimmer sweep with `GeometryReader` + `.blendMode(.screen)` |
| `Views/HomeDashboardView.swift:1053` | `Timer` per heartbeat, about 0.83 s | Scoped to `HomeLiveHeartbeatCard` |
| `Views/HomeDashboardView.swift:1126` | `repeatForever` 1.15 s | Diagonal sweep, `GeometryReader` |
| `Views/HomeDashboardView.swift:221, 661` | `repeatForever` | Hero halo, voice button breathing |
| `Views/MainTabView.swift:356` | `repeatForever` 2.2 s | Dock scan button, always on screen |
| `Views/BiometricPulseScannerView.swift:225` | `Timer` at 20 Hz | Pulse scanner sheet only |
| `Views/EmergencyHelpView.swift:84, 109, 431` | `repeatForever` + 1 Hz timer | SOS sheet only |
| Others | `repeatForever` | Splash, Vault QR, Voice assistant, Wristband |

Expensive modifier counts: 77 `.shadow`, 3 `.blur`, 3 materials, 2 `glassEffect`, 4 `GeometryReader`, 0 `AnyView`, 1 per-render `DateFormatter()`.

### Screens and states
**Root (custom tab dock):** Home (0), Schedule (1), Doctors (2), Vault (3), Profile (4/6), Family (5). Splash runs before root unless launched with `-noSplash`.

**Root sheets (MainTabView):** Add Medicine, AI Prescription Scanner, Pulse Scanner, SOS/Emergency, Language, Notification Center, Govt Schemes, Insurance Vault, Medicine Savings, Diet Plan, Voice Assistant, Wristband.

**Nested:** Family → Member Profile (push) → Edit; Family → Add Member, OTP Pairing; Doctors → Booking, Appointment Pass; Vault → Add Document, Doctor Shift Pass, Document Detail, Share; Insurance → Add Policy, E-Card; Health Tracker → Add Vital; Notification Center → Add Test Alert, Refill; Govt Schemes → Detail; Emergency → Medical Info; Reports → Share.

**Key states to baseline:**
- Scanner: idle, scanning animation, result (sample 1/2/3), import success alert, Medicine Box mode
- Pulse scanner: idle, measuring, result
- SOS: countdown, cancelled
- Schedule: All / Pending / Taken filters, search active, empty search result
- Voice assistant: idle, listening
- Wristband: connected, syncing
- Light and dark mode for each root tab

## Measurement environment
_(pending, see open questions)_

## Iterations
_(none yet)_
