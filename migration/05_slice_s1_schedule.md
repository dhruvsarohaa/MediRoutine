# Phase 4 / Slice S1: Schedule tab (models, store, persistence)

Date: 2026-11-02. Labels: **VERIFIED**, **UNVERIFIED**, **NOT RUN**, **DEFERRED** (belongs to a later slice).

## 1. Swift sources ported (all read in full for this slice)

| Swift | Dart |
|---|---|
| `Views/MedicineScheduleView.swift` (1-299) | `lib/features/schedule/schedule_screen.dart` |
| `SleekLiquidDoseRowCard` (`Views/HomeDashboardView.swift:735-871`, aliased `FuturisticDoseRowCard`) | `lib/features/schedule/dose_row_card.dart` |
| `Medicine`, `MedicineForm`, `MealTiming`, `ScheduledDose`, `NotificationType`, `AppNotification`, `VitalType`/`VitalRecord` (data only), `FamilyMember`, `DayDoseStat` (`Models/Models.swift`) | `lib/models/*.dart` |
| `DataStore` schedule logic (`:217-377, :497-525, :593-766`) | `lib/store/app_store.dart` |
| `loadMockData` seed for medicines, schedule, family, adherence, notifications (`:768-884, :1143-1178`) | `lib/store/seed_data.dart` |
| `AppTheme` colours + `.liquidGlass` (`Services/AppTheme.swift:3-136`) | `lib/core/theme/app_theme.dart` |
| `HapticManager` | `lib/core/platform/haptics.dart` |

New packages (via `flutter pub add`): `provider` 6.1.5+1, `shared_preferences` 2.5.6, `intl` 0.20.3, `uuid` 4.6.0.

## 2. Behaviours (from the Swift code) and status

| # | Behaviour | Swift ref | Status |
|---|---|---|---|
| 1 | Header "Medicine Schedule" + cyan dot, "Never miss a dose" | `:35-52` | ✅ |
| 2 | **Take All** marks every untaken dose taken | `:80-92`, `DataStore:248-261` | ✅ + **fix Q5(a)**: stock −quantity per dose and a low-stock alert (Swift: −1, no alert) |
| 3 | **Test Push** sends a local notification after 2 s | `:57-77` | ⏸ DEFERRED to S13 (notifications). The button shows "arrives in slice S13" |
| 4 | Search by medicine name or dose description, case-insensitive; clear (×) button | `:98-124, :21-29` | ✅ |
| 5 | Day chips Today/Mon…Sun change **only the date header** ("Mon" = today+0) | `:9-19, :127-154` | ✅ kept exactly (your decision) |
| 6 | Member chips "All" + family names filter by `assignedMemberName` | `:157-187` | ✅ |
| 7 | Date row "EEE, d MMM yyyy" + "N scheduled" | `:190-206` | ✅ |
| 8 | Empty state "No medications match your filter." | `:210-219` | ✅ |
| 9 | Dose card: form icon, name (strike-through when taken), alert dot (orange = low stock, red = expiring ≤30 d), description, time `hh:mm a`, "(Member)" when not Ayush | `HomeDashboardView:735-831` | ✅ |
| 10 | Tap check → toggle taken; stock −/+ quantity; low-stock alert once | `DataStore:222-246, :366-377` | ✅ |
| 11 | Long-press card → "Refill Stock (+30 pills)" / "Delete Medicine" | `HomeDashboardView:848-862` (`.contextMenu`) | ✅ as a bottom sheet (Android has no context-menu equivalent). On web: long-press or right-click |
| 12 | Refill: +30, renews an expiring/expired batch +6 months, removes the low-stock alert | `DataStore:263-275` | ✅ |
| 13 | Delete: removes the medicine, its doses and its notifications | `DataStore:277-283` | ✅ (as in Swift, the unread counter isn't recomputed) |
| 14 | Adherence: today's weekday stat = taken/total | `DataStore:510-525` | ✅ |
| 15 | Reminder promo card | `:234-266` | ✅ |
| 16 | **+ Add Medicine** opens the sheet | `:269-297` | ⏸ DEFERRED to S2. The button shows "arrives in slice S2" |
| 17 | Persistence of medicines, schedule, family, stats, notifications (`mr_*` keys) | `DataStore:593-766` | ✅ (shared_preferences, JSON) |
| 18 | First-launch seed | `DataStore:762-764` | ✅ + **fix Q5(c)**: only never-saved collections are seeded, so an emptied list stays empty |
| 19 | New day resets the schedule | not in Swift | ✅ **fix Q5(b)**: on launch and on resume, doses become untaken and move to today; today's stat is recomputed |
| 20 | Haptics on toggle, chips, Take All | `HapticManager` | ✅ Android. No-op on web (no parity) |
| 21 | Translations `store.tr(...)` | `LanguageManager` | ⏸ DEFERRED to S3 (English only for now) |
| 22 | Bottom glass dock + centre Scan button | `MainTabView` | ⏸ DEFERRED to S3 (app shell). Schedule is the home screen until then |
| 23 | Dark mode | `store.isDarkMode` | ⏸ DEFERRED to S3 (light mode only for now) |

## 3. Tests (VERIFIED)

```
flutter analyze  ->  No issues found!
flutter test     ->  00:02 +31: All tests passed!
```

- `test/models/models_test.dart` (10):
  - `addMonths` month-end clamping
  - `isLowStock` boundary
  - expiry strings at 0/1/7/8/30/31 days, `isExpiringSoon` / `isExpired`
  - `quantityPerDose` parsing, `timeString`, `timeAgoString`, adherence %, JSON round trip
- `test/store/app_store_test.dart` (10):
  - seed, toggle and untoggle stock
  - single low-stock alert
  - **fix (a)**, refill rules, delete, weekday adherence
  - persistence across restart
  - **fix (c)** emptied list stays empty
  - **fix (b)** next-day reset
- `test/features/schedule_screen_test.dart` (4):
  - seeded rows and alert dots
  - member filter, search and empty state
  - day chip header (Wed → Thu 29 Oct)
  - toggle and Take All via taps
- Earlier: API client (5) and backend-check screen (2).

## 4. Runs

- **Android phone (VERIFIED):** RMX5110, Android 16. Debug APK built and installed. The app opens straight to Schedule with the seeded data.
  - Screenshots: `screenshots/flutter/s1_schedule_android_top_before_font.png` (device font) and `s1_schedule_android_bottom.png` (Nunito).
  - A Nunito header capture was **not taken**: you were using the phone, and my scroll swipes landed in another app. I stopped sending input and deleted that capture.
  - `pm clear` is blocked by the phone vendor (SecurityException), but the earlier build stored nothing, so this was a true first run.
- **Web (VERIFIED):** `flutter build web` → `√ Built build\web`. Served on `localhost:5173` and viewed at 390×844 in the built-in browser: `screenshots/flutter/s1_schedule_web_390px.png` (small capture because the pane is small). Taps on web are covered by widget tests; manual tapping in the browser was NOT RUN.
- **No backend call** on this screen. The Swift Schedule tab is purely local, so there is nothing to call. The API client from Phase 3 is unchanged.

## 5. Visual comparison with `screenshots/ios/04_schedule.jpg`

**Matches:**
- Layout order and spacing (20/24 px from the SwiftUI paddings)
- Colours `#EB2D4B`/`#00DCFF`/`#10DC82`/`#A855F7`/`#F97316`
- Chip shapes and shadows, red "Today" chip, cyan "All" chip
- Card radius 16, 42 px tinted icon circle, 32 px check circle with green fill and glow
- Strike-through, alert dots, purple "(Rohan)"
- Promo card colours, gradient Add button

**Fixed after the first phone screenshot:**
- The time no longer drops onto its own line (it now uses a SwiftUI-style HStack)
- No green border on the taken card (the iOS 26 glass path has none)
- The cyan dot now sits beside the title block
- Drawn **pill/capsule icons** replace the Material bottle (SF `pills.fill` / `capsule.fill`)

**Known differences (no exact parity):**
- **Font: resolved (2026-11-02, your choice).** iOS uses SF Pro Rounded, which Apple's licence doesn't allow shipping on Android/web. The app now bundles **Nunito** (SIL OFL 1.1). It is 6 static TTFs, weights 400–900, from Google Fonts v32 (`fonts.gstatic.com/s/nunito/v32/...`), about 125 KB each and all valid TrueType. They live in `flutter_app/assets/fonts/nunito/` with `OFL.txt`, are set app-wide via `ThemeData(fontFamily: 'Nunito')`, and make no runtime downloads. The monospaced time stays monospace, as in iOS. Analyze is clean and 31/31 tests pass after the change. Screenshots: `s1_schedule_android_bottom.png` is with Nunito; `s1_schedule_android_top_before_font.png` is from before the change.
- **Width:** your phone is 360 dp wide vs about 393–402 pt on current iPhones, so long dose descriptions wrap ("After / food"). At 390 px on web they fit on one line like iOS.
- **Icons:** Material icons replace SF Symbols for search, clock, calendar, bell and person.
- **Liquid Glass:** approximated with a white 86% card, hairline border and soft shadow; there's no real refraction.

## 6. Parity checklist for you to tick (compare on your phone vs iPhone)

- [ ] Header, Test Push / Take All pills look right
- [ ] Search filters as you type; × clears
- [ ] Day chips: red selected chip; header date changes; list stays the same (as iOS)
- [ ] Member chips: Rohan → only Metformin; All → 4
- [ ] Paracetamol shows taken (strike-through, green check) and a red dot (expires in 7 days)
- [ ] Metformin has an orange dot (stock 4) and "(Rohan)"
- [ ] Tap a check → toggles; Take All → all checked
- [ ] Long-press a card → Refill / Delete sheet works
- [ ] Close and reopen the app → state is kept
- [ ] Overall look is close enough to `04_schedule.jpg`
