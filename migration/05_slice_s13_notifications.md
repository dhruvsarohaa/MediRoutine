# Slice S13: Notifications and medicine reminders

Date: 2026-11-03. S1-S12 approved. S13 is complete and awaiting owner approval.

## Swift sources reviewed

- `MediRoutine/Services/NotificationManager.swift`: permission request (:58), test alert (:73-111), daily dose notifications (:114-138, :162-175), foreground delivery (:176-193), action routing (:196-226).
- `MediRoutine/Services/AlertSoundPlayer.swift`: app chime and speech (:16-29), generated two-note WAV (:32-69).
- `MediRoutine/ViewModels/DataStore.swift`: Taken/Skip response (:153-196), notification scheduling call sites (:130, :198, :313, :351).
- `MediRoutine/Views/MedicineScheduleView.swift:55-72` and `Views/NotificationCenterView.swift:70-89`: test notification buttons.

## Behaviors

| Behavior | Flutter implementation |
|---|---|
| Daily reminder per scheduled dose | Stable FNV-derived notification ID; daily local wall-clock schedule. Taken doses start tomorrow. Schedule rows without an inventory medicine are skipped; stock-only/SOS medicines have no reminder. |
| Permission | If permission is denied, the first user-added scheduled medicine/import requests it once, not during startup. Stock-only entries do not prompt. Notification Center can request permission again and can open exact-alarm permission. The schedule and test buttons also use the platform permission path when needed. |
| Exact alarm | Exact scheduling when Android grants it; otherwise use inexact scheduling and display that reminders may arrive late. A missing device time zone pauses scheduling and shows Retry. Uses `SCHEDULE_EXACT_ALARM`; does not request `USE_EXACT_ALARM`. |
| Reboot / update | Plugin boot receiver restores scheduled notifications after boot or package replacement. App resume refreshes permission status and reschedules current doses. |
| Taken / Skip / open | Taken records the dose, updates stock, adds an unread notification and persists. Skip records an unread notification but does not undo an already-taken dose. Tapping a notification opens Schedule. Unknown dose IDs are ignored. |
| Test buttons | Schedule “Test Push” and Notification Center “Fire Real Notification (2s)” create a test reminder for the next pending dose; when there is no schedule, the fallback says it is a test. |
| Foreground alert | When a reminder is due with the app resumed, play the platform alert sound and say “Medicine reminder. Time to take `<name>`.” Android polls the current local minute while the app process runs because the notification plugin has no delivery callback. The OS scheduled notification is still responsible for background delivery. |
| Web | No service-worker/background notification parity. A 20-second in-tab timer queues one due item per tick and shows Taken/Skip in an app-styled dialog. The status card states reminders work only while the tab is open. |
| Unsupported platforms | A no-op service reports that reminders are unavailable. |

## Permission and Android setup

Verified against the installed plugin README/source and package release pages: [`flutter_local_notifications` 22.3.3](https://pub.dev/packages/flutter_local_notifications/versions/22.3.3), [`flutter_timezone` 5.1.1](https://pub.dev/packages/flutter_timezone/versions/5.1.1), and [`timezone` 0.11.2](https://pub.dev/packages/timezone/versions/0.11.2). Android uses the plugin's notification permission, exact-alarm request and zoned scheduling APIs. Gradle enables core-library desugaring with `desugar_jdk_libs:2.1.4`; the manifest declares `RECEIVE_BOOT_COMPLETED`, `SCHEDULE_EXACT_ALARM` and the three plugin receivers.

The Reminder Status card in Notification Center reports exact/granted, inexact, denied, time-zone-paused, web-tab-only, and unsupported states. When permission is denied, the first scheduled medicine add/import can request it after the user action; that request is remembered under `mr_reminderPermissionAsked`. The status-card action remains available to retry.

## Wording changes

| Swift wording | Flutter wording |
|---|---|
| Scheduled reminder body: “Routine adherence protects your vital health. Take with water.” | `08:00 AM • 1 tablet • After food. Tap Taken or Skip.` (actual scheduled time and dose description are used). |
| Test reminder body: “Please take your prescribed dose on time to maintain optimal therapeutic blood levels. Tap below to confirm or skip.” | `<dose description>. This is a test reminder. Choose Taken or Skip.` If no dose exists: `This is a test reminder. Choose Taken or Skip.` |
| Foreground spoken reminder: “Medicine reminder. Time to take `<name>`.” | Same plain reminder, through the existing Flutter TTS language service. |

The app no longer makes the Swift health-benefit claim or gives the test alert dosing advice. The new copy only describes the scheduled dose and available actions.

## Differences and limits

- Swift Skip is handled in the background; Android’s Taken and Skip notification actions use `showsUserInterface`, so both open the app before changing state.
- Swift generates a custom two-note WAV and speaks after 0.7 seconds. Flutter uses the platform alert sound followed by the existing TTS service; exact sound and speech timing differ by platform.
- Android’s plugin does not expose a scheduled-notification delivery callback. While the process is running, a 20-second foreground-minute check mirrors Swift’s in-app alert. If the process is stopped, Android’s scheduled notification remains responsible for delivery; app speech is not run in the background.
- Web reminders do not run after the tab closes. Browsers may throttle the in-tab timer while backgrounded.
- The wall-clock calculation uses `timezone` named locations to preserve local reminder hours across DST. A failure to identify the device zone pauses alarms rather than scheduling against UTC.
- No new golden render was added: the new permission/status card is platform-specific and has no direct iOS counterpart. The widget tests cover the rendered status states; the owner should inspect the installed screen.

## Tests and builds (VERIFIED)

```text
dart format lib test                           -> 111 files scanned, formatted as needed
flutter analyze                                -> No issues found
flutter test --reporter compact                -> 248 passed, 1 skipped
flutter build web --dart-define API_BASE_URL=http://localhost:8000 -> Built build/web
flutter build apk --debug                      -> Built app-debug.apk
adb install -r app-debug.apk                   -> Success (D6LJYHF6RWIBXWBI)
```

The web compiler reports three optional Wasm dry-run warnings in `flutter_tts` 4.2.5 (`JSAny?` casts); the standard JavaScript build succeeds. The APK was built with Android SDK `C:\Users\dsaro\Android\Sdk` and JDK 21.0.13. The app was not launched and no phone input was sent.

### Owner-reported sound issue and follow-up (2026-11-03)

The owner observed that Schedule reminders appeared without sound while Fire Notification sounded. Code inspection showed that Fire also called the app-level `SystemSound.alert`, while scheduled reminders depended on Android's persistent notification channel. Android can retain a channel's sound setting after app updates, so this follow-up changes the channel ID from `medicine_reminders` to `medicine_reminders_v2` and explicitly enables `playSound` for the channel and notification details. Android's foreground callback no longer adds another app-level chime; the notification channel supplies the sound and the callback continues to speak the reminder.

For this follow-up, `dart format` completed and `flutter analyze` reported no issues. The arm64 debug APK built successfully and `adb install -r` returned Success on `D6LJYHF6RWIBXWBI`; the app was not launched. The earlier full test count above (248 passed / 1 skipped) predates this sound change and was not rerun. Real scheduled sound remains NOT RUN until the owner checks a scheduled reminder on the phone.

### Automated coverage

- Stable notification ID, local date rollover/equality, start-tomorrow, spring/fall DST wall-clock behavior, and response parsing for Taken/Skip/open/null/malformed payloads.
- Web due queue fires at most one reminder per tick, not twice for the same reminder in the same minute, and excludes taken-today reminders.
- Store scheduling: seed doses, taken-today deferral, removed medicine references, stock-only/SOS exclusion, change-only rescheduling, first scheduled-add permission request once, test copy and fallback, persistence, Taken stock/notification/unread effects, Skip without untaking, unknown ID ignored, open selects Schedule.
- Widget tests: all status card states, permission retry, both test buttons, and web Taken/Skip prompt actions.

## NOT RUN on device / browser

- Android notification prompt and exact-alarm settings on the phone.
- A reminder delivered at a real scheduled time, foreground chime/TTS, lock-screen sound, and Taken/Skip actions from the OS notification.
- Reboot rescheduling, Android Doze, permission revocation/regrant, and device time-zone change.
- Web reminder behavior in a live browser, including background-tab throttling and TTS availability.

## Owner checklist

- [ ] Open Notification Center and review the Reminder Status card on the installed phone.
- [ ] Add one scheduled medicine and check the Android notification permission prompt; add an SOS/stock-only entry and confirm it does not prompt.
- [ ] If permission is denied, use the status-card action to request it; if exact alarms are denied, check the inexact status copy.
- [ ] Use “Test Push” or “Fire Real Notification (2s)” and review the notification copy.
- [ ] If convenient, verify an actual dose-time notification, its actions, reboot behavior and foreground speech.
- [ ] Approve S13 after review.
