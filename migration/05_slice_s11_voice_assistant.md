# Slice S11: Voice Health Assistant (+ Backend AI proxy)

Date: 2026-11-03. S10 approved; the Backend diff was approved and applied (`1b1f735`).

## Swift sources ported (read in full)
| Swift | Dart / Python |
|---|---|
| `Views/VoiceHealthAssistantView.swift` (317) | `flutter_app/lib/features/voice/voice_assistant_sheet.dart` |
| `Services/VoiceAssistantEngine.swift` (243) | `.../voice_assistant_controller.dart` |
| `Services/SpeechService.swift` (308): recording, silence rules, TTS | `.../voice_platform.dart` (`record`, `flutter_tts`), `.../voice_logic.dart` (WAV, level monitor) |
| `VoiceAssistantModels.swift`: prompt, `AssistantReply.parse`, `EmergencyDetector` | `Backend/ai.py` (server) and `voice_logic.dart` / `core/api/ai_api.dart` (client) |
| `GroqService.swift`, `GeminiService.swift` | `Backend/ai.py` (keys stay on the server) |
| `VoiceHealthInteraction`, seed answers (`Models.swift:590`, `DataStore.swift:1817`) | `lib/models/voice_interaction.dart`, `AppStore.addVoiceInteraction`, key `mr_voiceInteractions` |

## How it works
`mic -> PCM stream (record 7.1.2, 16 kHz mono) -> WAV -> POST /ai/transcribe -> POST /ai/chat -> flutter_tts`. Typed questions and the five suggestion chips skip the first two steps. The backend tries Groq first and Gemini second (Gemini only if `GROQ_API_KEY` is absent or Groq fails). The Flutter app never sees an API key; keys live in `Backend/.env` (git-ignored, verified).

## Behaviours and status
| Behaviour | Status |
|---|---|
| Welcome card, "FREQUENT VOICE QUESTIONS" chips, chat bubbles (purple question, AI card with category chip and "Action:" line), typed input, mic button (purple / red when listening), waveform, status line texts as Swift | ✅ |
| Recording ends after 1.8 s of quiet following speech, 10 s with no speech, or 45 s cap; silence is never sent for transcription (`RecordingMonitor`, thresholds 500 / 1200 as Swift) | ✅ tested |
| Answer language = the app language; spoken in the reply's language when supported, else the app language | ✅ tested |
| History: last 8 exchanges sent as context | ✅ tested |
| Emergency safety net: phrases (English + Hindi) force "Emergency" + "call 112", on the server and again in the app; if the server cannot answer but the question is an emergency, a fixed "call 112" reply is shown | ✅ tested (server, app) |
| Home "Ask Voice" opens the sheet | ✅ |
| Apple Speech live transcript / on-device fallback transcriber | not ported (no equivalent used; transcription failure asks the user to type) |
| Passing the user's medicine list as `health_context` | not sent (Swift never set it either) |

## Wording and safety changes (before -> after)
| Where | Swift | Flutter |
|---|---|---|
| Welcome text | "Ask any clinical question regarding your prescribed medicines, drug interactions, diet guidelines, or insurance approvals." | "Ask any question about your medicines, diet or insurance. Answers are general information only, not medical advice. Ask your doctor or pharmacist before changing any medicine." |
| Seeded conversations | shown as real assistant answers | 3 cards carry a **SAMPLE** chip (they are canned text; one gives a specific dosing instruction for a drug) |
| Errors | "Add it to Secrets.plist" | server/permission messages that make sense on a phone |

⚕️ **(medical review)** The model prompt (ported unchanged) forbids diagnosis and dosing, but answers are not clinically reviewed. The three sample answers remain from Swift and contain dosing/medicine statements. Nothing here is medical advice.

## Backend (approved diff, applied)
`ai.py` (`POST /ai/chat`, `POST /ai/transcribe`), `server.py` router, `httpx` in `requirements.txt`, `.env.example`, `tests/test_ai.py`.
- VERIFIED: 22 pytest tests pass (no network, fake keys): parsing, prompt, emergency net, Groq/Gemini request shapes, fallback, errors, history trim, API validation.
- No login: anyone who can reach the port can use the keys. It binds to 127.0.0.1 by default. Add auth before any deployment.

## Real-provider checks (VERIFIED 2026-11-03, owner's keys, nothing printed)
- `/ai/chat` returned answers in **all 10 app languages** (en, hi, ta, te, bn, mr, gu, kn, ml, pa), each with the matching `language_code`; the Hindi "I have chest pain" question was flagged **Emergency**. No provider failure appeared in the server log (so Groq answered).
- `/ai/transcribe` with a 16 kHz mono WAV spoken by Windows' voice returned the exact sentence. Only English audio was tested. Speech recognition in Hindi and the other languages is **NOT RUN** (no audio samples).
- Found and fixed while testing: the HTTP client could decode a no-charset JSON response as Latin-1, which would garble Hindi/Tamil text. `ApiClient` now always reads UTF-8 (test added with a FastAPI-like response).
- The keys file was saved by the owner as `Backend/.env.txt` (not git-ignored, never committed) and renamed to `Backend/.env` (git-ignored).

## Tests (VERIFIED)
```
flutter analyze -> No issues found!
flutter test    -> +195 ~1: All tests passed!   (voice_test.dart: 34 new)
pytest Backend/tests -> 22 passed
flutter build apk --debug / flutter build web -> both succeeded
```
Merged Android manifest includes `RECORD_AUDIO`.

## Renders and phone
- `screenshots/flutter/s11_voice.png`, `s11_voice_answer.png`, `s11_voice_listening.png` vs `screenshots/ios/19_voice_assistant.jpg`: same header, welcome, chips, bubbles and bottom bar. Differences: Nunito vs SF Rounded, Material icons, long category chips are truncated when a SAMPLE chip sits beside them.
- **Phone:** APK installed (`Success`), `adb reverse tcp:8000 tcp:8000` set. Not launched; no input sent.
- **NOT RUN on the phone:** microphone permission prompt, real recording, speech output, and whether each language has an installed text-to-speech voice. If a voice is missing the app shows "No voice for this language is installed..." and keeps the text answer. Install voices in Android Settings > Language > Text-to-speech.

## Parity checklist for you
- [ ] Start the backend (see handoff); on the phone open Home > Ask Voice
- [ ] Tap a suggestion chip and a typed question: answer appears and is spoken
- [ ] Tap the mic, allow the microphone, ask a question, stop (or stay quiet 2 s)
- [ ] Switch the app language (Profile > Account) and ask again in Hindi, Tamil, etc.
- [ ] Say or type "chest pain": answer must say to call 112
- [ ] Stop the backend and ask: a clear "assistant is unavailable" message appears
