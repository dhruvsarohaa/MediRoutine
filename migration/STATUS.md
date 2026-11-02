# Migration STATUS

**Current phase:** 2 (Swift inventory and port plan) is complete and waiting for "approved" plus answers to Q1-Q10 in `03_port_plan.md` §6. Phase 3 is blocked on the Flutter SDK, Android SDK and JDK install (`setup_prereqs.md`).
**Project root:** `C:\Users\dsaro\Downloads\xcoderzzz-perf-smoothness\xcoderzzz-perf-smoothness\`
**Branch:** `flutter-port`. `main` = `efa663b` (unmodified original). No remote.

## Phase log
| Phase | Docs | State |
|---|---|---|
| 0 Recon | `00_recon.md` | Done |
| 1 Backend | `01_api_contract.md`, `01_backend_run.md`, `proposed/backend_phase1.diff` | Done. CORS diff applied (`f7fae10`) after approval |
| 2 Inventory/plan | `02_swift_inventory.md`, `03_port_plan.md` | Done, waiting for your answers |
| Setup | `setup_prereqs.md` | VS Code-only workflow, no Android Studio |

## Decisions
- 2026-11-02: `git init -b main` (approved). All migration work happens on `flutter-port`.
- 2026-11-02: Backend runs natively (uv + Python 3.12) until Docker is installed. CORS is added in `server.py` (approved).
- 2026-11-02: **API keys are hidden.** No Gemini/Groq keys in Flutter. The AI calls move to backend endpoints (design in `03_port_plan.md` §4; the diff comes in slice S11 for approval).
- 2026-11-02: **VS Code only**: the Flutter + Dart extensions (installed, v3.146.0). **No Android Studio**: Android SDK via the command-line tools, plus JDK 21 via `flutter config --jdk-dir`. You test on a real Android phone over USB, with no emulator.
- Proposed (pending your approval): `provider` for state, the built-in `Navigator` for navigation, `http`, `shared_preferences`. The UI import style is decided in Phase 3 from the installed-version docs.
- `regulations.py` and `regulations_tuned.json` will not be changed.

## Key facts to carry forward
- Windows 11, Git Bash + PowerShell 5.1, git 2.55, Python 3.14.3/3.13/3.12 (uv), uv 0.12.21, Java 27.0.1 (`JAVA_HOME`), WSL2, VS Code 1.143.1.
- **Not installed yet:** the Flutter SDK (the extension download failed or wasn't done), Android cmdline-tools, JDK 21, Docker.
- Flutter stable = 3.47.9 / Dart 3.13.7 (official manifest, 2026-10-29).
- Backend: `GET /health`, `POST /add_episode`, `POST /search`. No auth, CORS for localhost, needs `GEMINI_API_KEY`. Success responses have not been captured yet (no real key).
- Swift app: 23 view files (2 unreachable: `HealthTrackerView`, `ReportsView`), one `DataStore` (~50 `@Published`, 18 `mr_*` UserDefaults keys), no third-party dependencies, and no SwiftData/CloudKit/HealthKit/StoreKit/widgets.
- ⚕️ **Health-safety findings** (`02_swift_inventory.md` §7):
  - The scanner returns canned prescriptions, possibly containing real patient data.
  - Pulse and wristband produce random vitals.
  - The SOS text over-claims what happens.
  - Several "verified safe" style claims appear in text.
  - Clinical thresholds need review.
- Flagged bugs, not fixed:
  - `markAllDosesTaken` −1 stock
  - no day rollover
  - reseed-all on any empty collection
  - `regulations.py:338-339` "episode stored"

## Open items
- **Q1-Q10** in `03_port_plan.md` §6 (scanner, simulated vitals, dead screens, bugs, claim wording, iOS screenshots, AI proxy + `GROQ_API_KEY`, seed brand names, Graphiti).
- **Pending from you:**
  - Install the Flutter SDK + JDK 21 + Android cmdline-tools (`setup_prereqs.md`)
  - Install Docker
  - Add `GEMINI_API_KEY` to `Backend/.env` and say "key added"
