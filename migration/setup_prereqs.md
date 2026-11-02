# Prerequisites to install yourself (Windows 11): VS Code workflow

You run these steps. Claude does not install system software. Sources were checked on 2026-11-02.
**Workflow (your choice, 2026-11-02):** VS Code for everything. That means editing, running on Chrome, and building/running on your Android phone over USB. **No Android Studio and no emulator.**

## 1. Flutter SDK via VS Code (needed for Phase 3)

Source: https://docs.flutter.dev/install/with-vs-code (the docs' recommended method).
Already present (VERIFIED): VS Code **1.143.1** (`code --version`) and Git **2.55**. Not yet present: the Flutter extension.

1. In VS Code press `Ctrl+Shift+X`, search **Flutter**, and install it. The extension ID is `Dart-Code.flutter`, and it also installs the Dart extension.
2. Press `Ctrl+Shift+P` → **Flutter: New Project** → when asked for the SDK, choose **Download SDK**. Pick a folder with no spaces that doesn't need admin, e.g. `C:\Users\dsaro\develop`. Then click **Clone Flutter**.
3. When it finishes, click **Add SDK to PATH**.
4. Close all terminals, restart VS Code **and the Claude app** so they pick up the new PATH.
5. Verify: `flutter --version` should show stable **3.47.9 / Dart 3.13.7**. That is the current stable per the official manifest `releases_windows.json`, released 2026-10-29 (VERIFIED). Then run `flutter doctor`.

`flutter doctor` needs `[✓]` for **Flutter** and **Chrome** for web. Android is covered in §2.

## 2. Android SDK + JDK, without Android Studio (your choice, 2026-11-02)

**Status check on 2026-11-02 (VERIFIED):**
- VS Code extensions `dart-code.dart-code` 3.146.0 and `dart-code.flutter` 3.146.0 are installed.
- **The Flutter SDK is not**: `flutter` is not on PATH, no `flutter.bat` was found, and there is no `dart.flutterSdkPath` setting. Redo §1 step 2 (**Flutter: New Project → Download SDK → Clone Flutter → Add SDK to PATH**), or use the manual zip: `flutter_windows_3.47.9-stable.zip`, 1.94 GB (Content-Length 1,939,451,626), SHA-256 `d8e2b597…a68a9e`.

**Why the Android SDK and JDK are still needed:** VS Code is the editor. To build and install an APK, Flutter calls Gradle (which needs a JDK) and `adb`/build-tools from the Android SDK. Android Studio is just one way to get those. The command-line tools below are the official alternative.

### 2a. JDK 21 (separate from your Java 27)
Your `JAVA_HOME` is Java 27.0.1. Flutter's Java guide says that a Java newer than Gradle supports fails with `Unsupported class file major version …`, and that the JDK for Flutter is set with `flutter config --jdk-dir=<path>`. Whether Java 27 works with the Gradle in Flutter 3.47.9's template is UNVERIFIED; JDK 21 is the safe choice (ASSUMPTION, confirmed in Phase 3 via `flutter doctor -v`).
```powershell
winget install --id Microsoft.OpenJDK.21 --exact
```
(`winget show` → "Microsoft Build of OpenJDK with Hotspot 21", 21.0.13.1021, VERIFIED.) **Do not change `JAVA_HOME`.** Point only Flutter at it:
```bash
flutter config --jdk-dir="C:\Program Files\Microsoft\jdk-21.0.13.11-hotspot"
```
The install folder above is an ASSUMPTION; check the real folder name under `C:\Program Files\Microsoft\` and use that.

### 2b. Android command-line tools
Source: https://developer.android.com/studio → "Command line tools only" (fetched 2026-11-02):
- File: `commandlinetools-win-15859902_latest.zip`, **155.7 MB**
- SHA-256: `90ae805d20434428bffcb699c290860f19bb5f66a67e6b330067e3de801fb04a`
- URL (HEAD returned 200, 155,655,386 bytes): `https://dl.google.com/android/repository/commandlinetools-win-15859902_latest.zip`

Layout, per https://developer.android.com/tools/sdkmanager:
1. Create `C:\Users\dsaro\Android\Sdk`.
2. Unzip it there. You get `...\Sdk\cmdline-tools\`.
3. Inside it, create `latest` and move `bin`, `lib`, `NOTICE.txt` and `source.properties` into `latest`.
   Result: `C:\Users\dsaro\Android\Sdk\cmdline-tools\latest\bin\sdkmanager.bat`

Install packages (API 36, as the Flutter Android setup page requires):
```powershell
$env:JAVA_HOME = "C:\Program Files\Microsoft\jdk-21.0.13.11-hotspot"   # this terminal only
& "$env:USERPROFILE\Android\Sdk\cmdline-tools\latest\bin\sdkmanager.bat" "platform-tools" "platforms;android-36" "build-tools;36.0.0"
```
Then tell Flutter where the SDK is and accept the licenses. **You read and accept them yourself:**
```bash
flutter config --android-sdk "C:\Users\dsaro\Android\Sdk"
flutter doctor --android-licenses
flutter doctor -v
```
Notes:
- The sdkmanager page now says `sdkmanager` is **deprecated** in favour of a new "Android CLI" (`android sdk install`). `sdkmanager` still ships in the package above. If it fails, I'll read the Android CLI docs rather than guess.
- `build-tools;36.0.0` is the example version from that page. `sdkmanager --list` shows the latest. Gradle may also auto-download what it needs on the first build (ASSUMPTION).
- NDK and CMake: the Flutter page lists them for Android Studio. Whether a plain Flutter app needs them up front is UNVERIFIED; we'll see what the first build asks for.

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
