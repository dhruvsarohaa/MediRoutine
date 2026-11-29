<p align="center">
  <img src="flutter_app/assets/brand/logo_full.png" alt="MediRoutine" width="320">
</p>

<h1 align="center">MediRoutine</h1>

<p align="center">
  A family medication companion for Android: dose reminders, refills, health records, emergency SOS
  and an AI voice assistant that answers in ten Indian languages.
</p>

<p align="center">
  <img alt="Flutter" src="https://img.shields.io/badge/Flutter-3.47-02569B?logo=flutter&logoColor=white">
  <img alt="Dart" src="https://img.shields.io/badge/Dart-3.13-0175C2?logo=dart&logoColor=white">
  <img alt="Python" src="https://img.shields.io/badge/Python-3.12-3776AB?logo=python&logoColor=white">
  <img alt="FastAPI" src="https://img.shields.io/badge/FastAPI-0.162-009688?logo=fastapi&logoColor=white">
  <img alt="Firebase" src="https://img.shields.io/badge/Firebase-Firestore%20%2B%20Auth-FFCA28?logo=firebase&logoColor=black">
  <img alt="Platform" src="https://img.shields.io/badge/platform-Android%20%7C%20Web-3DDC84?logo=android&logoColor=white">
</p>

---

## Contents

- [What it does](#what-it-does)
- [Screenshots](#screenshots)
- [How it fits together](#how-it-fits-together)
- [Repository layout](#repository-layout)
- [Getting started](#getting-started)
  - [1. Backend](#1-backend)
  - [2. Flutter app](#2-flutter-app)
  - [3. Install on Android phones](#3-install-on-android-phones)
  - [4. Family sync and the public backend address](#4-family-sync-and-the-public-backend-address)
- [Configuration](#configuration)
- [API](#api)
- [Testing](#testing)
- [Privacy and safety](#privacy-and-safety)
- [Project history](#project-history)
- [Author](#author)

## What it does

| Area | Features |
|---|---|
| **Home** | Next-medicine card with countdown, live heart-rate card, expiry and refill alerts, quick access to every service |
| **Schedule** | Daily dose timeline, mark taken or skipped, add medicines with dose, timing, food relation and stock |
| **Reminders** | Android notifications at each dose time, with **Taken** and **Skip** actions right on the notification |
| **Prescription scanner** | Photograph a prescription or a medicine strip; the backend reads it and proposes medicines and dose slots, which you confirm before they are added |
| **Ask by Voice** | Speak or type a health question; answers in 10 languages (English, Hindi and other Indian languages), flags emergencies, can add medicines and build diet plans |
| **Family** | Profiles for each family member, and **Family Sync** that keeps every phone in the family up to date through Firebase |
| **Emergency SOS** | Countdown, emergency contacts, location sharing and a medical info card |
| **Doctors and Vault** | Doctor list with appointment booking, and a vault for reports and prescriptions |
| **Profile and vitals** | Log vitals (BP, sugar, SpO2 and more), history, preferences, dark mode |
| **Savings and schemes** | Government health schemes, insurance policies with e-cards, generic-medicine price comparison, diet plans |

## Screenshots

<p align="center">
  <img src="migration/screenshots/flutter/s4_home.png" width="200" alt="Home">
  <img src="migration/screenshots/flutter/s1_schedule.png" width="200" alt="Schedule">
  <img src="migration/screenshots/flutter/s11_voice_answer.png" width="200" alt="Ask by Voice">
  <img src="migration/screenshots/flutter/s9_sos.png" width="200" alt="Emergency SOS">
</p>
<p align="center">
  <img src="migration/screenshots/flutter/s6_doctors.png" width="200" alt="Doctors">
  <img src="migration/screenshots/flutter/s8_family.png" width="200" alt="Family">
  <img src="migration/screenshots/flutter/s10_insurance.png" width="200" alt="Insurance">
  <img src="migration/screenshots/flutter/s4_home_dark.png" width="200" alt="Home, dark mode">
</p>

More screens are in [`migration/screenshots/flutter/`](migration/screenshots/flutter/).

## How it fits together

```mermaid
flowchart LR
    subgraph Phones["Family phones (Flutter app)"]
        A1[Phone 1]
        A2[Phone 2]
        A3[Phone 3]
    end

    subgraph Firebase
        FS[(Firestore<br/>families/CODE)]
        AU[Anonymous Auth]
    end

    subgraph Laptop["Laptop"]
        TUN[backend_tunnel.py]
        CF[Cloudflare quick tunnel]
        API[FastAPI backend<br/>server.py]
        KG[(Knowledge graph<br/>Kuzu / FalkorDB)]
    end

    LLM[Gemini · Groq · Mistral]

    A1 & A2 & A3 <-->|sync data| FS
    A1 & A2 & A3 -->|sign in| AU
    TUN -->|writes current https URL| FS
    FS -->|backend URL| A1 & A2 & A3
    A1 & A2 & A3 -->|HTTPS + Firebase ID token| CF --> API
    API --> KG
    API --> LLM
```

- **The app** keeps all data on the phone (shared preferences) and, once you join a family, syncs it through Firestore under `families/{CODE}`.
- **The backend** runs on a laptop. It holds the AI keys, so no key ships inside the app.
- **`tools/backend_tunnel.py`** starts the backend, opens a Cloudflare quick tunnel, and writes the tunnel's public `https://` address into each family's Firestore config. Phones pick up the new address automatically, so the laptop can sit behind any home network.
- **Every AI request** carries the phone's Firebase ID token; the backend accepts only users of this Firebase project.

## Repository layout

```
.
├── flutter_app/            Flutter app (Android + web) — the main app
│   ├── lib/
│   │   ├── core/           API client, config, i18n, theme, platform services (reminders, location, sync)
│   │   ├── features/       One folder per screen: home, schedule, scanner, voice, family, emergency, ...
│   │   ├── models/         Plain Dart data models
│   │   └── store/          AppStore (provider) and seed data
│   ├── test/               Unit, widget and golden tests
│   ├── android/            Android project (app id com.mediroutine.mediroutine)
│   └── firestore.rules     Security rules for Family Sync
├── Backend/                FastAPI backend
│   ├── server.py           App, health, memory graph endpoints, CORS, auth middleware
│   ├── ai.py               /ai/chat and /ai/transcribe (Groq first, Gemini fallback)
│   ├── agent.py            /ai/agent: voice assistant with tools (medicines, diet plans)
│   ├── vision.py           /ai/prescription: multi-model prescription reader
│   ├── auth.py             Firebase ID-token check
│   ├── regulations.py      Scope and safety rules for health answers
│   └── tests/              pytest suite
├── tools/backend_tunnel.py Runs backend + Cloudflare tunnel and publishes the address to families
├── MediRoutine/            Original iOS app (SwiftUI) the Flutter app was ported from
├── migration/              Port plan, per-feature notes, status log and screenshots
└── glm_ocr/                Standalone OCR showcase; not used by the app or backend
```

## Getting started

### Prerequisites

| Tool | Version used |
|---|---|
| Flutter SDK | 3.47 (Dart 3.13) |
| JDK | 21 (Gradle 9.3 does not run on newer JDKs) |
| Android SDK | platform 36, build-tools 36.1, platform-tools (adb) |
| Python | 3.12, with [uv](https://docs.astral.sh/uv/) recommended |
| cloudflared | any recent version (`winget install --id Cloudflare.cloudflared -e`) |
| Docker | optional, only for the FalkorDB setup |

Android Studio is **not** required. Everything below runs from a terminal.

### 1. Backend

```bash
cd Backend
uv venv --python 3.12 .venv
uv pip install --python .venv/bin/python -r requirements.txt   # Windows: .venv\Scripts\python.exe
cp .env.example .env                                            # then add your API keys
./run.sh                                                        # http://127.0.0.1:8000, docs at /docs
```

Or with Docker (FalkorDB graph database instead of embedded Kuzu):

```bash
cd Backend
docker compose up --build
```

Check it:

```bash
curl http://127.0.0.1:8000/health
```

### 2. Flutter app

```bash
cd flutter_app
flutterfire configure        # creates firebase_options.dart and google-services.json (git-ignored)
flutter pub get
flutter analyze
flutter test
```

Run it in Chrome against the local backend:

```bash
flutter run -d chrome --dart-define API_BASE_URL=http://localhost:8000
```

### 3. Install on Android phones

On each phone: **Settings → About phone →** tap **Build number** 7 times, then **Developer options → USB debugging** on. Plug it in and accept the prompt.

```bash
cd flutter_app
flutter build apk --debug --target-platform android-arm64
adb devices
adb install -r build/app/outputs/flutter-apk/app-debug.apk
```

Repeat `adb install` for each phone. The APK can also be shared directly (Drive, WhatsApp) and installed by tapping it.

> For the USB backend, use the **Android phone (USB)** launch configuration or run `adb reverse tcp:8000 tcp:8000` and build a debug APK with `--dart-define USE_FAMILY_BACKEND=false`. This keeps requests on `localhost:8000` after the phone joins a family.

### 4. Family sync and the public backend address

1. On one phone: **Family → Family sync → Create family**. Note the 8-character code.
2. On every other phone: **Family → Family sync**, enter the code, **Join family**.
3. On the laptop, start the backend and tunnel for that family (one or several codes):

   ```bash
   python tools/backend_tunnel.py --code ABCD-EFGH
   python tools/backend_tunnel.py --code ABCD-EFGH,WXYZ-1234
   ```

   Later runs remember the codes, so `python tools/backend_tunnel.py` is enough. Run it with the Python that has `Backend/requirements.txt` installed.
4. The tunnel address changes on every run. Phones switch to it on their own; if one still fails, close the app fully and reopen it.

> A phone that has not joined a family does not know the tunnel address and falls back to `API_BASE_URL` (default `http://localhost:8000`), which on a phone means the phone itself.

## Configuration

### Backend (`Backend/.env`)

Copy `.env.example`; `.env` is git-ignored. Keys are read once at startup, so restart the backend after changing them.

| Variable | Purpose |
|---|---|
| `GEMINI_API_KEY` / `GEMINI_API_KEYS` | Gemini key, or several comma-separated keys that are rotated when one hits its quota |
| `GROQ_API_KEY` | Groq for chat and Whisper transcription; tried first when set |
| `MISTRAL_API_KEY` | Optional third prescription reader |
| `GRAPH_DB` | `kuzu` (embedded, default) or `falkordb` |
| `KUZU_PATH`, `FALKORDB_HOST`, `FALKORDB_PORT` | Graph database location |
| `LLM_MODEL`, `LLM_SMALL_MODEL`, `EMBEDDING_MODEL` | Optional model overrides |
| `CORS_ORIGINS`, `CORS_ORIGIN_REGEX` | Allowed origins for the web build |
| `FIREBASE_AUTH_PROJECT` | When set, only signed-in users of this Firebase project may call the API (set by `backend_tunnel.py`) |
| `FIREBASE_LAPTOP_API_KEY` | Optional. A separate classic `AIza…` key for `tools/backend_tunnel.py`; only needed if the app's key is restricted to the Android app. By default the script uses the app's key |

### App

| Setting | How |
|---|---|
| Backend URL | Set `--dart-define API_BASE_URL=...` at build time. The family's tunnel address takes precedence by default. Set `USE_FAMILY_BACKEND=false` for a build that always uses the configured URL. |
| Firebase | `flutter_app/lib/firebase_options.dart` and `android/app/google-services.json` are **not in the repository**. Create your own Firebase project and generate both with `dart pub global activate flutterfire_cli` then `flutterfire configure` in `flutter_app/`. This key ships inside every APK, so it is not secret: in Google Cloud, restrict it to the Firebase APIs (Identity Toolkit, Token Service, Cloud Firestore, Firebase Installations), and rely on `firestore.rules` to protect data |
| Firestore rules | `flutter_app/firestore.rules` (only family members can read or write a family) |

## API

| Method | Path | Description |
|---|---|---|
| `GET` | `/health` | Backend status and graph engine |
| `POST` | `/ai/agent` | Voice assistant with tools (add medicines, diet plans) |
| `POST` | `/ai/chat` | Health Q&A answer with category and emergency flag |
| `POST` | `/ai/transcribe` | Speech to text |
| `POST` | `/ai/prescription` | Read a prescription or medicine-box photo into structured medicines |
| `POST` | `/add_episode` | Add text or JSON to the temporal knowledge graph |
| `POST` | `/search` | Hybrid search over the knowledge graph |

Interactive docs are served at `/docs` while the backend runs.

## Testing

```bash
# Flutter: static analysis, unit, widget and golden tests
cd flutter_app
flutter analyze
flutter test

# Backend: pytest (no network, fake keys)
cd Backend
.venv/bin/python -m pytest
```

## Privacy and safety

- **No API keys in the app.** All AI calls go through the backend, which keeps keys in `.env`.
- **Signed-in access only.** The backend checks a Firebase ID token on every AI request.
- **Family data stays in the family.** Firestore rules allow a family document to be read and written only by its members.
- **Real patient data is not published.** The original iOS app shipped sample prescriptions, two of which belong to real people. That file (`MediRoutine/Services/SamplePrescriptions.swift`) is kept off this repository and is git-ignored, so the iOS project in `MediRoutine/` needs it supplied locally to build. The Flutter app does not use it.
- **Simulated values are labelled.** The pulse scanner and wearable screens produce simulated readings, marked as such and kept out of vitals history.

> **Disclaimer:** MediRoutine is a personal project, not a medical device. AI answers and prescription readings can be wrong. Always confirm medicines and doses with a doctor or pharmacist.

## Project history

MediRoutine started as a native iOS app in SwiftUI (`MediRoutine/`). It was then ported feature by feature to Flutter so it runs on Android and the web, with a new Python backend for AI features and Firebase for family sync. The plan, per-feature notes and the status log are in [`migration/`](migration/).

## Author

**Dhruv** — design, development and maintenance.

No license has been chosen yet, so all rights are reserved. Contact the author before reusing the code.
