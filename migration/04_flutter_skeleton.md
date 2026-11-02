# Phase 3: Flutter environment and skeleton

Date: 2026-11-02. Labels: **VERIFIED** (seen in command output), **UNVERIFIED**, **NOT RUN**.

## 1. Environment (`flutter doctor -v`, VERIFIED)

| Check | Result |
|---|---|
| Flutter | 3.47.9 stable, Dart 3.13.7, DevTools 2.60.0, at `C:\Users\dsaro\Downloads\flutter` |
| Android toolchain | `[√]` Android SDK 36.1.0 at `C:\Users\dsaro\Android\Sdk`, platform android-36, build-tools 36.1.0, JDK 21.0.13 (Flutter config), "All Android licenses accepted" |
| Chrome / Edge | `[√]` Chrome 156.0.8078.74, Edge 156.0.4314.58 |
| Visual Studio | `[X]`, needed only for Windows desktop apps (out of scope) |
| Flutter PATH warning | `[!]` only in Claude's shell, which started before the PATH change; your user PATH has it |

Setup log: `setup_prereqs.md`, `STATUS.md` (Toolchain).

## 2. UI import decision: `material_ui` (standalone package)

- Official page `docs.flutter.dev/release/breaking-changes/material-ui-and-cupertino-ui` (fetched 2026-11-02):
  - "In Flutter 3.47, developers can opt in to these packages ahead of the formal deprecation of the in-framework design libraries."
  - The in-SDK libraries have been frozen since 3.44.
  - New import: `package:material_ui/material_ui.dart`.
- The installed SDK still ships `package:flutter/material.dart` with no deprecation, and the `flutter create` template uses it (VERIFIED).
- **Decision:** use `import 'package:material_ui/material_ui.dart';` in every file. There are no `package:flutter/material.dart` or `cupertino.dart` imports; `grep` confirms none in `lib/` or `test/`. Low-level `package:flutter/foundation.dart` and similar are still used, because they are not part of the split.
- One inconsistency: the breaking-changes index lists this entry under "Not yet released to stable". `flutter pub add` resolved `material_ui 1.9.0` (+ `cupertino_ui 1.1.5`), and analyze and tests pass, so it works on 3.47.9.
- Risk: third-party packages that still use the SDK Material types. The docs offer `MaterialUiCompatibilityBridge` for that case. We'll handle it when a slice adds such a package.

## 3. What was created

`flutter create --platforms=android,web --org com.mediroutine --project-name mediroutine flutter_app`
- Android `applicationId`/`namespace`: `com.mediroutine.mediroutine`
- compileSdk, targetSdk and minSdk come from Flutter defaults (36 / 36 / 24)

| File | Purpose |
|---|---|
| `lib/main.dart` | `MediRoutineApp` (`MaterialApp` from `material_ui`, seed colour `#E53950` from `Models.swift:94`), home = health screen |
| `lib/core/config/app_config.dart` | `AppConfig.apiBaseUrl` = `--dart-define API_BASE_URL`, default `http://localhost:8000` |
| `lib/core/api/api_client.dart` | The single HTTP client (`http`): `health()`, `HealthStatus`, `ApiException`. It handles FastAPI `detail` as a string **or** a list (`01_api_contract.md` §4), unreachable servers, and timeouts (10 s) |
| `lib/features/health/health_check_screen.dart` | Shows platform, URL, OK/error card, and Retry |
| `test/core/api/api_client_test.dart` | 5 tests: real `/health` body, string detail 502, list detail 422, connection refused, timeout |
| `test/widget_test.dart` | 2 widget tests: OK path; error → Retry → OK |
| `android/app/src/main/AndroidManifest.xml` | **Added** `INTERNET` permission (the template only had it in the debug manifest, so release builds couldn't reach the backend). Label `MediRoutine` |
| `android/app/src/debug/AndroidManifest.xml` | `android:usesCleartextTraffic="true"`, **debug builds only** |
| `web/index.html`, `web/manifest.json` | Title/name `MediRoutine` |
| `.vscode/launch.json`, `.vscode/tasks.json` (repo root) | F5 configs: Web (Chrome), Web (any browser :5173), Android phone (USB, runs `adb reverse tcp:8000 tcp:8000` first), Android phone (Wi-Fi, prompts for LAN IP). Keys checked against `dartcode.org/docs/launch-configuration` |

Packages: `material_ui` 1.9.0, `http` 1.6.0 (both via `flutter pub add`). State management (`provider`) and storage come in S1 when they are first needed.

**Base URL per platform:**

| Target | URL | Requirement |
|---|---|---|
| Web on this PC | `http://localhost:8000` | Backend CORS (added in Phase 1) |
| Android phone, USB | `http://localhost:8000` | `adb reverse tcp:8000 tcp:8000` (done by the VS Code task) |
| Android phone, Wi-Fi | `http://<PC LAN IP>:8000` | Backend `--host 0.0.0.0` + Windows Firewall rule for port 8000 |

## 4. Results

### Static checks (VERIFIED)
```
flutter analyze  ->  No issues found! (ran in 21.3s)
flutter test     ->  00:01 +7: All tests passed!
```
The first test run **caught a real bug**: `setState(() => _health = …)` returned a Future, and Flutter asserts on that. It's fixed. The first analyze run also had a doc-comment lint (`<PC LAN IP>` read as HTML), now fixed.

### Web against the live backend (VERIFIED)
- Backend: `Backend/server.py` via uvicorn on `127.0.0.1:8000`, with a fake `GEMINI_API_KEY` set only in the process environment (there is no `.env`; `/health` doesn't call Gemini).
- `flutter build web --dart-define API_BASE_URL=http://localhost:8000` → `√ Built build\web` (93.9 s)
- Served at `http://localhost:5173` and opened in the built-in browser:
  - Browser network log: `GET http://localhost:8000/health → 200 OK`
  - Server log: `"GET /health HTTP/1.1" 200 OK`
  - CORS: `access-control-allow-origin: http://localhost:5173`
  - Screen showed the green check / "Backend OK" card: `screenshots/flutter/phase3_web_health_ok.jpg` (small capture; the Claude window was minimized, so a sharper one failed)
- **Not run:** Edge and Firefox (Phase 6), and `flutter run -d chrome` debug mode. For that, use the VS Code "Web (Chrome)" config.

### Android
- **Debug APK build: VERIFIED.**
  - `flutter build apk --debug --dart-define API_BASE_URL=http://localhost:8000` → `Running Gradle task 'assembleDebug'... 497.2s`, `√ Built build\app\outputs\flutter-apk\app-debug.apk` (160 MB debug APK).
  - On this first build, Gradle installed **NDK 28.2.13676358 (r28c)** and **build-tools 36.0.0** by itself, using the licenses you accepted.
  - `sdkmanager` warned: "This version only understands SDK XML versions up to 3 but an SDK XML file of version 4 was encountered". It's harmless here; it relates to the `sdkmanager` → Android CLI deprecation.
- **Merged debug manifest (VERIFIED):** `android.permission.INTERNET`, `android:usesCleartextTraffic="true"`, `android:label="MediRoutine"`.
  - Release builds without cleartext: ASSUMPTION. The attribute is only in `src/debug/`, but no release build was made.
- JDK 21 worked with Gradle 9.3.1 / AGP 9.1.0 from the template (VERIFIED by the successful build).
- **On your phone: VERIFIED (2026-11-02).**
  - `flutter devices` → `RMX5110 (mobile) • D6LJYHF6RWIBXWBI • android-arm64 • Android 16 (API 36)`.
  - Backend on `127.0.0.1:8000` (fake key set only in the process).
  - `adb reverse tcp:8000 tcp:8000` → `UsbFfs tcp:8000 tcp:8000`.
  - `adb install -r app-debug.apk` → `Success`.
  - `am start` → `LaunchState: COLD … TotalTime: 6140` (debug build).
  - Backend log: `"GET /health HTTP/1.1" 200 OK` from the phone.
  - Phone screen: **"Backend OK"**, `graph_db: kuzu`, `llm_model: gemini-3.8-flash`, `Platform: android`: `screenshots/flutter/phase3_android_health_ok.png` (via `adb exec-out screencap`).
  - A Flutter "explicit opt-out … report a bug" message in logcat came from **pid 19201 = Google Pay**, another Flutter app on the phone, not MediRoutine.
- To repeat it yourself (the earlier "NOT RUN" instructions, still valid):
  1. Phone: Settings → About phone → tap **Build number** 7 times, then Developer options → **USB debugging** on. Plug in the cable and tap **Allow**.
  2. Backend (Git Bash):
     ```bash
     cd Backend
     .venv/Scripts/uvicorn.exe server:app --host 127.0.0.1 --port 8000
     ```
     See `01_backend_run.md` §4 for the one-time venv setup, and `.env` with your key.
  3. VS Code: open the repo root, pick your phone in the status-bar device selector, choose **Android phone (USB)** and press F5.
     The command-line equivalent:
     ```bash
     adb reverse tcp:8000 tcp:8000
     cd flutter_app
     flutter run --dart-define API_BASE_URL=http://localhost:8000
     ```
  4. Expected result: the "Backend OK" card. If you see "Backend unreachable", the error text says why.
