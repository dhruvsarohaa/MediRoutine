# Slice S12: Prescription scanner (real reader)

Date: 2026-11-03. S11 approved. **Owner decision during this slice (replaces the earlier S12 plan):** "remove the entire demo data, connect both API keys and make the prescription reader work". So the six stored sample prescriptions (including the two that came from real prescriptions) are **not** in the Flutter app, and the scanner reads real pictures.

## What changed against the Swift app
| Swift (`AIPrescriptionScannerView.swift`, `SamplePrescriptions.swift`) | Flutter |
|---|---|
| Ignores the picture; runs Apple Vision OCR only to pick one of 6 stored samples (3 of them from real prescriptions) | Reads the real picture with two AI readers on the backend. No stored samples anywhere in `flutter_app/` |
| "AI CLINICAL VALIDATION: 99% ACCURACY", "NN% AI" chips, "AI De-Noiser: ON" | Per-medicine confidence from the readers, "READ OK" / "CHECK" badges, legibility line |
| "0 DRUG-DRUG INTERACTIONS DETECTED ... cross-checked ... verified safe" | "No interaction or dose check is made. Ask your doctor or pharmacist." |
| One tap imports everything | Review screen: ticks, edit, confirmation dialog; medicines the readers were unsure about start **unticked** |
| Stagger unknown times from 9:00 | Doses only at the written dose slots (8 / 13 / 18 / 21 h). Unknown or "only when needed" = stocked, **never** given an invented time |
| Tags "AI Scanned" | Tag "Scanned"; the Vault entry keeps the transcript |
| Mode picker (cosmetic) | Works: "Medicine Box / Strip" asks the reader for the pack's name, strength, batch, expiry |

## How it reads (`Backend/vision.py`, `POST /ai/prescription`)
1. **Reader A: Gemini** (image to JSON). Models tried in order with one retry each: `gemini-3.5-flash`, `gemini-3.8-flash`, `gemini-3.6-flash`, `gemini-flash-latest` (the account often returns 503 "high demand" or 404 "no longer available" on single models; probed 2026-11-03).
2. **Reader B: Groq** `qwen/qwen3.8-27b` (the only vision-capable model on the owner's Groq key; `openai/gpt-oss-120b` rejects images). Runs in parallel with a short answer format because the free tier allows ~1000 output tokens per minute.
3. If both worked, **Gemini looks at the image again with both readings** and produces the reconciled result.
4. Deterministic checks in code: dose slots come from the written frequency (OD, BD, TDS, QID, HS, SOS, 1-0-1, 1-0-0-1, ½-0-½...), overriding the model's own guess; every medicine where a reader disagreed on the name or strength gets `needs_check` with both readings in the reason; a medicine only one reader saw is reported as a warning.
5. If only one reader works, the result says so ("no second opinion").

"Reads every pixel" is not literally true: the readers are vision models that look at the whole image. Its accuracy on real doctors' handwriting is **not measured** yet (see below).

## Safety design (⚕️ medical review)
- AI can misread handwriting, so every result carries a warning, confidence, a "CHECK" badge and a reason, and an editable correction dialog.
- Flagged medicines start unticked. Nothing is imported without a confirmation that repeats the warning and names the patient if it differs from the app user.
- No interaction, dose or "safe" claim is made anywhere.
- Privacy: the photo is sent through the owner's backend to Google Gemini and Groq. The screen says so. The app keeps nothing; the backend does not store the image (it is held in memory for the request). Provider-side retention is not controlled by this app.

## Backend (applied on the owner's direct request; diff saved in `migration/proposed/backend_vision.diff`)
New `Backend/vision.py`, `Backend/tests/test_vision.py`, 3 lines in `server.py`. `Backend/.env` keys are used, never printed.
- VERIFIED: 56 backend tests pass (34 new): frequency parsing table, disagreement detection, unit formatting ("650" = "650 mg"), model fallback on 503 / skip on 404, Groq-only, Gemini-only, both-fail, reconciliation failure, API validation, 503 without keys.
- VERIFIED with the real keys on four **synthetic** handwriting-font test pages made for this check (fictional data, not committed, owner asked me not to make more): all 5 medicines read with correct strengths and dose slots on the harder pages; the two-reader reconciliation ran in 19-26 s. These are fonts, not real handwriting. **The owner will test with real prescriptions; until then accuracy on real handwriting is NOT RUN.**

## Flutter
`features/scanner/{scanner_sheet,scanner_models,scanner_logic}.dart`, `AiApi.readPrescription`, `AppStore.addScheduledMedicine` and `importScannedPrescription`, dock "Scan" button opens it, `image_picker` 1.2.4 (verified on pub.dev: Android + web, 160/160). Pictures are scaled to 2400 px / quality 92 by the picker.

## Tests (VERIFIED)
```
flutter analyze -> No issues found!
flutter test    -> +226 ~1: All tests passed!   (scanner_test.dart: 32)
pytest Backend/tests -> 56 passed
flutter build apk --debug -> OK, installed on the phone (adb install Success); adb reverse 8000
```
Found and fixed while testing: the picture's clear (x) button was covered by the viewfinder corner brackets; the edit dialog disposed its text controllers while still animating closed (now a stateful dialog); a frequency like "1-0-1 pc x 30d" was not parsed (backend and app).

## Not done / not verified
- Real handwriting accuracy, camera and gallery pickers on the phone, and the full path on the phone: NOT RUN.
- Web: `image_picker` supports web but the scanner was not run in a browser.
- Reminders for imported medicines: S13.
- Other languages on prescriptions (Hindi etc.): the prompt does not restrict language but it is untested.
- The six Swift samples (two from real prescriptions) still exist in the Swift repo and in git history. The Flutter app no longer contains them. History was not rewritten.

## Checklist for you
- [ ] Phone: tap the red Scan button, then "From Photos" with one of your real prescriptions
- [ ] Compare every medicine name, strength and frequency with the paper; try "What the AI read, line by line"
- [ ] Try a blurry or dark photo and a picture that is not a prescription (should say no medicines found)
- [ ] Edit a "CHECK" medicine, then import; look at Schedule, Home and Medical Vault
- [ ] Try "Medicine Box / Strip" with a strip photo
