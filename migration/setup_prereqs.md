# Prerequisites to install yourself (Windows 11): VS Code workflow

You run these steps. Claude does not install system software. Sources were checked on 2026-11-02.
**Workflow (your choice, 2026-11-02):** VS Code for everything. That means editing, running on Chrome, and building/running on your Android phone over USB. You don't need an emulator.

## 1. Flutter SDK via VS Code (needed for Phase 3)

Source: https://docs.flutter.dev/install/with-vs-code (the docs' recommended method).
Already present (VERIFIED): VS Code **1.143.1** (`code --version`) and Git **2.55**. Not yet present: the Flutter extension.

1. In VS Code press `Ctrl+Shift+X`, search **Flutter**, and install it. The extension ID is `Dart-Code.flutter`, and it also installs the Dart extension.
2. Press `Ctrl+Shift+P` → **Flutter: New Project** → when asked for the SDK, choose **Download SDK**. Pick a folder with no spaces that doesn't need admin, e.g. `C:\Users\dsaro\develop`. Then click **Clone Flutter**.
3. When it finishes, click **Add SDK to PATH**.
4. Close all terminals, restart VS Code **and the Claude app** so they pick up the new PATH.
5. Verify: `flutter --version` should show stable **3.47.9 / Dart 3.13.7**. That is the current stable per the official manifest `releases_windows.json`, released 2026-10-29 (VERIFIED). Then run `flutter doctor`.

`flutter doctor` needs `[✓]` for **Flutter** and **Chrome** for web. Android is covered in §2.

## 2. Android SDK + JDK (needed to build onto your phone)

**Why this is still needed with VS Code:** VS Code is the editor. Building an Android APK still needs the Android SDK (build-tools, platform-tools/adb) and a JDK compatible with Gradle.
- The Flutter docs' supported way to get both is to install Android Studio **once**. The troubleshooting page says: *"Flutter automatically uses the JDK included in Android Studio."*
- You never have to open Android Studio again after setup. Daily work stays in VS Code.
- A command-line-only SDK setup (no Android Studio) is mentioned by the docs but not documented step by step. It would also need a separately installed JDK, because your system **Java 27.0.1** is very likely too new for Gradle (ASSUMPTION). I don't recommend it.

Steps (sources: `winget show --id Google.AndroidStudio --exact` → `Android Studio 2026.2.2.8`, `Google LLC`, VERIFIED; and https://docs.flutter.dev/platform-integration/android/setup):
```powershell
winget install --id Google.AndroidStudio --exact
```
Open Android Studio once → **More Actions → SDK Manager**:
- **SDK Platforms:** the first entry with **API Level 36**
- **SDK Tools:** Android SDK Build-Tools, Android SDK Command-line Tools, Android SDK Platform-Tools, CMake, NDK (Side by side). Android Emulator is optional because you're using a phone.

Close Android Studio, then in a terminal:
```bash
flutter doctor --android-licenses
```
Do **not** change `JAVA_HOME` (currently `C:\Program Files\Java\jdk-27.0.1`). If `flutter doctor` complains about Java in Phase 3, I'll read the docs for the installed version before suggesting a fix.

## 3. Your Android phone

From the Flutter Android setup page:
1. Phone: enable **Developer options** and **USB debugging**. Wireless debugging is optional.
2. If Windows doesn't detect the phone, install its OEM USB driver (https://developer.android.com/studio/run/oem-usb).
3. Connect by USB and tap **Allow** on the phone's prompt.
4. Verify: `flutter devices` should list the phone with platform **android**. In VS Code the phone also appears in the device picker in the bottom-right status bar.

**Phone ↔ backend:** your phone can't use `localhost`. In Phase 3 the app will take the backend URL as a build setting. The backend must run with `--host 0.0.0.0`, the phone must be on the same Wi-Fi, and Windows Firewall must allow port 8000. Debug builds only will allow plain HTTP. As an alternative, `adb reverse tcp:8000 tcp:8000` over USB lets the phone use `http://localhost:8000` with no firewall change. That is UNVERIFIED and will be tested in Phase 3.

## 4. Docker Desktop (to finish Phase 1's Compose check)

Source: `winget show --id Docker.DockerDesktop --exact` → `Docker Desktop 4.97.0`, `Docker Inc.` (VERIFIED). WSL2 is already installed.
```powershell
winget install --id Docker.DockerDesktop --exact
```
Start it, accept its terms yourself, pick the WSL 2 engine, and reboot if asked. Verify with `docker --version` and `docker compose version`.

> **Firebase is not a substitute for this.** The backend is a long-running Python server (FastAPI + Graphiti + a graph DB). Firebase can't run it locally. Firebase *Hosting* could serve the Flutter **web build** later, and that is a Phase 7 decision. Docker isn't strictly required for local work either: the native venv already works (`01_backend_run.md` §4).

## 5. Gemini key

```bash
cd Backend
cp .env.example .env
```
Edit `Backend/.env` and replace `YOUR_GEMINI_API_KEY`. The file is git-ignored (`Backend/.gitignore:1`). **Don't paste the key into chat.** Just tell me "key added".

## What Phase 3 will add for VS Code (plan, not done yet)

- `flutter_app/.vscode/launch.json` with ready-made run configs, e.g. **Web (Chrome)**, **Web (any browser, web-server)**, and **Android phone**. Each passes the right backend URL via `--dart-define`. You then just pick one and press **F5**.
- I'll only use configuration keys documented by the Dart-Code extension, and check them in Phase 3.
