# Slice S7: Profile + vitals (+ simulated pulse scanner and wearable)

Date: 2026-11-02. You approved S6 ("Approved, start S7").

## Swift sources ported (read in full)
| Swift | Dart |
|---|---|
| `Views/ProfileView.swift:3-816` (header, switcher, telemetry, account & care, reset) | `lib/features/profile/profile_screen.dart` |
| `DynamicVitalCard`, `DynamicSplineChart` (`Views/HealthTrackerView.swift:323-479`) | `lib/features/profile/vital_widgets.dart` |
| `AddVitalSheetView` (`HealthTrackerView.swift:482-540`) | `lib/features/profile/add_vital_sheet.dart` |
| `Views/BiometricPulseScannerView.swift` | `lib/features/profile/pulse_scanner_sheet.dart` (simulated) |
| `Views/SmartWristbandConnectionView.swift` | `lib/features/profile/wristband_sheet.dart` (simulated) |
| `VitalType` icons/colours, `VitalRecord.calculateStatus/displayValue` (`Models.swift:364-466`) | `lib/models/vital.dart` |
| `SmartWristbandDevice` + seeds (`Models.swift:601-622`, `DataStore.swift:95-120`) | `lib/models/wristband.dart` |
| `addVital`, `vitalsHistory`, wristband methods, `loadMockData` (`DataStore.swift:380-455`, `:768-1179`) | `AppStore.addVital / vitalsHistory / syncWristbandTelemetryNow / connectWristband / disconnectWristband / resetToDemoData` |

The Profile tab (tabs 4 and 6) now shows the real screen. The Phase 3 "Developer: backend check" link moved to the bottom of Account & Care. The Home heartbeat "Pulse" button opens the same simulated scanner.

## Behaviours and status
| Behaviour (Swift ref) | Status |
|---|---|
| Header: avatar, name, email, `Blood: O+`, `Age 20 • General` (fixed text in Swift too), wearable chip opens the wearable sheet (`:41-100`) | ✅ |
| Health Telemetry / Account & Care switcher (`:102-151`) | ✅ |
| Pulse + Log buttons; Vitals / Steps / Sleep / Weight pills (`:157-228`) | ✅ |
| 2×2 vital cards from the latest record (fallbacks 72, 118/76, 92, 36.6 as Swift), tap selects the chart (`:230-277`) | ✅ |
| Trend chart: last 7 readings, min-5…max+5 scaling, cubic spline, area gradient, dots; average text (`:279-306`) | ✅ |
| Log Vital sheet: type, value, diastolic for BP, notes → `addVital` with calculated status (`:798-801`, `AddVitalSheetView`) | ✅ (3 deliberate differences below) |
| Account & Care: three links (tab 5 / 3 / 2), Preferences card (from S3), Safety & Support, wearable card, reset (`:417-790`) | ✅ |
| Reset to Default Demo Data → `loadMockData` (`:774-814`) | ✅ (message corrected, see below) |
| Emergency Help & SOS row | ⏸ shows "arrives in slice S9" |
| Family Circle link goes to tab 5 | ✅ (screen itself is still the S8 placeholder) |

## Decisions applied (yours from Phase 2)
- **Pulse scanner and wearable are labelled "Simulated"** and **never write to the vitals history**. Swift saved the random 71-77 BPM as a real "Biometric optical scan" vital and every wearable sync added fake HR and steps records; neither happens here. Sync only moves the demo numbers on the demo device.
- **Q6 wording softened.** Exact before → after:

| Where | Swift | Flutter |
|---|---|---|
| Profile telemetry subtitle | "Real-time clinical vitals & sync" | "Vitals you have logged" |
| Chart badge | "7-Day Trend" (it plots the last 7 readings, any dates) | "Last 7 readings" |
| BP chart average | "Average: 118 mmHg" (systolic only) | "Average systolic: 118 mmHg" |
| Vault link | "N encrypted medical documents" | "N medical documents saved on this device" |
| SOS row | "112 / 108 direct dispatch" | "Emergency numbers 112 / 108" |
| Privacy row | "Protected on-device with Secure Enclave" | "Saved on this device only" |
| Wearable chip | "Apple Watch Synced" | "Apple Watch Synced (demo)" |
| Wearable card | "Live HR 72 BPM & 8420 Steps" | "Simulated HR 72 BPM & 8420 Steps"; badge "Demo" instead of "Active" |
| Wearable sheet title | "Apple Watch & Wearables" | "Wearables (demo)" + orange banner "SIMULATED: no real watch or band is connected…" |
| Wearable status pills | "watchOS Paired", "WatchKit BLE", "HealthKit & Optical HR" | "Demo: Connected", signal shown as dBm, "Demo data" |
| Tile statuses | "Resting Normal", "Optimal 98%+", "Normal Baseline" | "Simulated" |
| Settings toggles | "instantly broadcasts emergency SOS", "Monitors resting rhythm & syncs to HealthKit & Vault" | "Setting only: falls are not detected and no SOS is sent" etc. (the toggles only store a flag, as in Swift) |
| Sync buttons | "1-Tap Sync Telemetry", "Sync" | "Simulate Sync", "Simulate" |
| Disconnect alert | "Real-time vitals, autonomous fall detection … will be paused" | "This is a simulated device. Disconnecting only changes its status inside the app." |
| Pulse scanner | "Place index finger over biometric sensor…", "Reading pulse…", "BPM • Optimal", "99.4% optical confidence", "Log N BPM to Health Tracker" | Banner "SIMULATED: no sensor is used. Values are random demo numbers, not a medical measurement.", "Simulating…", "BPM • Demo value", "Demo value only. No sensor was used and nothing was saved.", no Log button, "Run Demo Again" |

## Other deliberate differences from Swift (please review)
1. **Steps / Sleep / Weight cards.** Swift shows invented extras ("6.2 km", "380 kcal burned", "Deep sleep: 2h 15m", "92% Score", "Optimal recovery", "BMI 21.8 (Healthy)", "Target: 66.0 kg", "-1.2 kg past 30 days") and made-up default values. Here the cards show only what was logged (seed: 8240 steps, 7.8 hrs, 68.0 kg) and numbers calculated from it: percent of the 10,000 goal, average of recent logs, change since the previous weight log. No BMI (no height is stored). Not covered by your iOS screenshots (only the Vitals tab is), so this is a judgement call.
2. **Status chip colour.** Swift paints every status green, even "High" and "Fever". Here High/Fever are red and Low/Elevated/Borderline/Short are amber. The words and the status rules themselves are unchanged.
3. **Log Vital validation.** Swift silently closes on an unreadable number and would crash on `Int(NaN)`. Here an unusable value (empty, text, negative, NaN, Infinity) shows a red message and stays open. Blood Pressure needs **both** numbers: without a diastolic number the Swift rule assumes 80 and labels any systolic "High" (tested and documented).
4. **Reset message.** Swift says it restores "the original demo schedule, family members, and vitals". The Swift `loadMockData` also replaces medicines, doctors, bookings, medical records and emergency contacts, so the dialog now lists all of that and says "Anything you added will be lost". Behaviour is identical to Swift (notifications, insurance and preferences are left alone).
5. **Number formatting.** `String(format: "%.0f")` rounds exact ties to even; Dart rounds them up. `formatFixed` reproduces the C behaviour (tested: 2.5 → "2", 0.25 → "0.2", 0.35 → "0.3").

⚕️ **Needs your decision / professional review**
- The status words (Low / Normal / Elevated / High / Fever, BP Optimal) come from simple ranges in the original app. They are **unchanged** and not reviewed by a clinician. They are labels, not advice or a diagnosis.
- Out-of-range readings only change a label colour. There is no alert or advice text.

## Tests (VERIFIED)
```
flutter analyze -> No issues found!
flutter test    -> +117 ~1: All tests passed!   (~1 = the golden render file, skipped by default)
```
- `test/models/vital_test.dart` (13): every boundary of `calculateStatus` for all 7 types (59/60/100/100.01 HR, 119/120/129/130 × 79/80 BP, 69.9/70/110/110.1/140/140.1 sugar, 35.9/36.0/37.3/37.31 temp, 7999/8000 steps, 6.9/7.0 sleep), BP without diastolic, `displayValue`, `formatFixed` ties, JSON round trip, status colours, chart point maths.
- `test/features/profile_vitals_test.dart` (24): `addVital` order/status/persistence, `vitalsHistory`, simulated sync (no vitals written), connect/disconnect, `resetToDemoData`; Profile header and cards, chart per card, Steps/Sleep/Weight, Log Vital (valid, BP both numbers, invalid inputs, cancel), simulated pulse scanner (labelled, 71-77, nothing saved, cancel, close mid-scan), Home pulse button, wearable sheet (labelled, toggles, disconnect dialog, connect another), Account links, reset dialog, dark mode.
- Existing `shell_test.dart` updated: Preferences now live under Account & Care.

Found and fixed while checking renders: wearable sheet title clipped between the buttons (now "Wearables (demo)"); pedometer tile status truncated.

## Renders and phone
- `screenshots/flutter/s7_profile_telemetry.png` (+ `_dark`), `s7_profile_account.png`, `s7_log_vital.png`, `s7_pulse_scanner.png`, `s7_pulse_scanner_result.png`, `s7_wearable.png` vs `screenshots/ios/06_profile_telemetry.jpg`, `07_profile_account.jpg`: same layout, cards, chart, switcher and sections.
- Differences: Nunito is wider than SF Rounded; Material icons replace SF Symbols; the "(demo)" suffix makes the wearable chip wrap to a second line; the Devanagari word in "Language / भाषा" shows as empty boxes **only in the test renders** (the test font lacks it; devices fall back to a system font).
- **Phone:** debug APK built and installed with `adb install -r` (see STATUS for the result). Not launched; no input sent.

## Parity checklist for you
- [ ] Profile header, chips, switcher
- [ ] Four vital cards; tap each and watch the chart and average change
- [ ] Steps / Sleep / Weight tabs (decide on difference 1)
- [ ] Log Vital: add a heart rate, then a blood pressure (both numbers), check the card
- [ ] Pulse button: banner says SIMULATED, result is a demo value, vitals do not change
- [ ] Wearable chip → sheet: Simulate Sync, toggles, Disconnect, connect another device
- [ ] Account & Care: counts, links, dark mode, language menu
- [ ] Reset to Default Demo Data: read the message, confirm, check data came back
- [ ] Decide: keep or remove the doctor "verified" check (from S6)
