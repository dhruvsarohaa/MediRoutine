# Slice S9: Emergency SOS

Date: 2026-11-02. S8 approved by owner at `77001a5`; S9 authorized in the same message. S9 awaits owner approval.

## Swift sources and port map

| Swift source (read in full) | Flutter implementation |
|---|---|
| `Views/EmergencyHelpView.swift:3-479` | `lib/features/emergency/emergency_sheet.dart:18` |
| Countdown and action methods `EmergencyHelpView.swift:420-479` | `features/emergency/sos_state.dart:3`, `emergency_sheet.dart:89` |
| `MedicalInfoSheetView`, `EmergencyHelpView.swift:483-549` | `emergency_sheet.dart`, `MedicalInfoSheet` |
| `Services/LocationService.swift` | `core/platform/emergency_location.dart:8`, `:31` |
| Contact persistence/actions `DataStore.swift:486-495` | Existing S8 `AppStore.addEmergencyContact/deleteEmergencyContact` |
| Home/Profile SOS launch and `-sos` | Home/Profile open `showEmergencyHelp`; `LaunchOptions.sos`, `SOS=true` in `launch_options.dart` and `main.dart` |

## Behaviors

- VERIFIED in widget tests: Home and Profile open the real Emergency Help sheet; SOS launch option opens it once. `--dart-define SOS=true` opens the sheet, not a countdown. SOS takes precedence if ADD_MED is also specified.
- VERIFIED in state/widget tests: SOS starts at 5, ticks once per second and requests the 112 dialer once on completion. Cancel, sheet disposal or leaving the foreground cancels the timer. Open Now completes the countdown once. It never sends an SMS automatically.
- VERIFIED in mocked launcher tests: Call Emergency and contact calls show a confirmation; cancel opens nothing. The confirmed action uses a `tel:` URI. No CALL_PHONE permission is requested. Installed url_launcher Android source uses ACTION_VIEW (`UrlLauncher.java:67`), which hands the URI to an external handler.
- VERIFIED: Share Location constructs the Swift SMS fields (patient, blood group, location and map link) with correct URI encoding. It opens a draft with no recipient, matching Swift's composer intent. If no handler accepts it, an explicit failure state and selectable/copyable draft are shown. Nothing claims a message was sent.
- VERIFIED in adapter tests: permissions denied, blocked, undetermined, services disabled, granted-after-request, timeout/platform error and invalid coordinate paths. Android manifest requests foreground coarse/fine location only. The app requests one position on opening or refreshing, clears the previous position while refreshing, and retains nothing after closing the sheet.
- Location uses coordinates only on Android and web. There is no reverse geocoding or preset New Delhi address. Web permission/secure-context/position failure returns unavailable; no fabricated address or Maps URL appears. This deliberately reduces parity with Swift's address line and avoids another plugin. A map link exists only after a successful position result.
- VERIFIED in widget/store tests: contacts render from AppStore; add and remove reuse S8 persisted actions. A long press opens removal confirmation. The first contact becomes primary; removal does not promote another, as in Swift. Added a contact form with visible name/phone validation.
- VERIFIED: Medical Info shows stored name, blood group, allergies, emergency notes, medicine dose, dosage and stock. It is marked **User-entered information (medical review)**. It adds no medical advice.
- Beacon rings animate only when `Motion.of(context)` allows it. Countdown timing remains functional with reduced motion.

## Wording changes

| Swift | Flutter |
|---|---|
| “EMERGENCY RESPONSE PROTOCOL” | “EMERGENCY HELP” |
| “Tap for immediate help” | “Tap to open emergency dialer” |
| “LIVE GPS TELEMETRY” | “DEVICE LOCATION”; explicit pending/permission/unavailable states |
| Preset “Connaught Place, New Delhi, India”, 28.6139 / 77.2090 before permission | “Location unavailable”; no preset coordinates |
| “National Dispatch: 112 / 108” | “Emergency numbers: 112 / 108” |
| “Send GPS + Medical ID via SMS” | “Compose location + Medical ID SMS” |
| “This will immediately place a phone call…” | “This opens your phone dialer. You complete the call there.” |
| “DISPATCHING SOS PROTOCOL” | “OPENING EMERGENCY DIALER” |
| “Sending live GPS coordinates & calling 112 in N seconds…” | “The dialer for 112 opens in N seconds. No message is sent.” |
| “DISPATCH NOW” | “OPEN NOW” |
| “Location Dispatched” and “Your live GPS coordinates … were composed for instant sharing.” fallback | “Messaging app unavailable. Nothing was sent.” and a reviewable SMS draft |
| Successful external handoff had no reliable status | “Dialer opened. Complete the call in your phone app.” / “Messaging app opened. Review the draft and send it there.” Only displayed when launchUrl reports success. |
| “N Prescriptions” | “N medicines” (the count is a medicine list) |
| “Emergency Health ID” / clinical data | Section retained; marked “User-entered information (medical review)” |
| “N Active” contacts | “N saved” contacts |

**(medical review)** The inherited SMS sentence “EMERGENCY SOS: I need medical assistance!” and seed health information remain from Swift; they have not been clinically reviewed. No dispatch, remote notification, actual phone call or sent SMS is verified by this app.

## Dependencies and platform verification

VERIFIED: [geolocator pub.dev](https://pub.dev/packages/geolocator) documents Android/web support, foreground permissions and location APIs. `flutter pub add geolocator` resolved **14.0.1** (not the latest listed version); installed `geolocator-14.0.1/lib/geolocator.dart:119` confirms `getCurrentPosition(locationSettings:)`. Position timeout is 12 seconds with an outer 15-second adapter timeout. Existing `url_launcher` is reused. No HTTP/state/router package added.

## Tests and renders

- VERIFIED: `flutter analyze` clean; full `flutter test`: **147 passed, 1 skipped** (golden suite).
- VERIFIED: `emergency_state_test.dart`: **10** tests for the pure state machine, SMS body/encoding, hemispheres/map eligibility and permission/error branches.
- VERIFIED: `emergency_sheet_test.dart`: **9** tests for countdown cancellation, completion, manual trigger, disposal/background cancellation, dial confirmation, SMS/failure fallback, Medical Info, contacts and dark appearance.
- VERIFIED: Home SOS test added, Profile SOS test updated, launch-option widget test added. Existing tests remain passing.
- VERIFIED: `flutter test --tags golden --run-skipped --update-goldens test/golden --plain-name 'S9 Emergency Help'`: **1 passed**, generating `s9_sos.png`, `s9_countdown.png`, `s9_medical_info.png`. Opened and inspected all three; compared main screen with `migration/screenshots/ios/08_sos.jpg`.
- Differences from reference: Nunito/Material symbols, truthful unavailable-location state, softened text, extra countdown explanation, external-action failure states and contact add/remove controls. The three colored action cards and red beacon/rings follow the reference hierarchy. Content scrolls to contacts below the fold. Countdown/Medical Info have no supplied iOS screenshot.
- VERIFIED: debug APK built; `aapt dump permissions` confirms coarse/fine location and no CALL_PHONE/background-location permission. JavaScript web build with `--dart-define SOS=true --dart-define NO_SPLASH=true` succeeded. Existing flutter_tts Wasm dry-run warnings remain; Wasm was not built or verified.
- VERIFIED: latest debug APK installation via `adb -s D6LJYHF6RWIBXWBI install -r` returned **Success**. App was not launched; no phone input sent.

## Owner parity checklist

- [ ] Home and Profile SOS open Emergency Help; Done closes it
- [ ] SOS countdown: cancel, restart, Open Now, background/close cancellation
- [ ] Location permission allow/deny, refresh, services off and web fallback
- [ ] External dialer/message composer opens; user must complete the action there
- [ ] SMS draft has the current profile and either real coordinates or unavailable
- [ ] Medical Info and contacts (add/remove/primary behavior)
- [ ] Light/dark layout and reduced-motion beacon

NOT RUN on real phone: runtime permissions, real position acquisition, dialer/SMS handoff and phone UI interaction. Installation alone is not a runtime verification. No app launch or phone input is authorized as part of this slice.
