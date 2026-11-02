# Slice S2: Add Medicine sheet

Date: 2026-11-02. Labels: **VERIFIED**, **NOT RUN**, **DEFERRED**.

## 1. Swift sources ported (read in full)

| Swift | Dart |
|---|---|
| `Views/AddMedicineView.swift` (1-349) | `lib/features/schedule/add_medicine_sheet.dart` |
| `DataStore.addMedicine` (`ViewModels/DataStore.swift:325-364`) | `AppStore.addMedicine` (`lib/store/app_store.dart`) |
| `.sheet` + `NavigationView` inline title + leading "Cancel" (iOS 26 look, `10_add_medicine.jpg`) | `lib/core/widgets/sheet_scaffold.dart` (`showIosSheet`, `IosSheetScaffold`, `SheetPillButton`), shared by later sheets |

No new packages.

## 2. Behaviours and status

| # | Behaviour (Swift ref) | Status |
|---|---|---|
| 1 | Opens from Schedule's "+ Add Medicine" (`MedicineScheduleView:269-297`) | ✅ (the root-sheet trigger from the tab shell comes with S3) |
| 2 | Cancel closes without saving (`:327-331`) | ✅ |
| 3 | Name field "e.g. Paracetamol" + search icon (`:45-66`) | ✅ |
| 4 | 8 popular chips fill the name; the selected chip is red-tinted (`:16-18, :69-90`) | ✅ |
| 5 | Dosage menu, 9 options, default "500 mg" (`:21, :102-123`) | ✅ (Flutter popup menu in place of iOS `Menu`) |
| 6 | Quantity stepper 1…10, label "N <form>" (`:125-131`) | ✅ (clamped in the handler too, so fast taps can't overshoot) |
| 7 | 6 type tiles, selected = red (`:137-170`) | ✅ (drawn pill/capsule icons, Material for the rest) |
| 8 | Frequency menu = 6 meal timings, default "After food" (`:173-202`) | ✅ |
| 9 | Reminder time, default now, compact picker (`:205-228`) | ✅ grey "h:mm a" pill opens the Android/web time picker (no iOS wheel; no parity) |
| 10 | Repeat menu: Daily / Alternate Days / Weekly / Specific Days (`:20, :231-260`) | ✅ shown and selectable. **As in Swift, the value is never saved** (`saveMedicine`, `:336-347`), so every reminder is daily. Ported exactly; say if you want it to work |
| 11 | Assign to family member chips, default "Ayush" (`:263-297`) | ✅ |
| 12 | "Save Reminder" is disabled at 60% opacity while the trimmed name is empty (`:300-319`) | ✅ (as Swift, the saved name is not trimmed) |
| 13 | Save → medicine (stock 30, threshold 5, expiry +12 months, batch `MR-1000…9999`) + one dose "Name Dosage" / "N form • timing" at the chosen time, sorted; member `medicationsCount` +1; adherence updated (`DataStore:325-364`) | ✅ |
| 14 | Save also schedules a daily OS reminder (`DataStore:351-355`) | ⏸ DEFERRED to S13 (notifications) |
| 15 | Dark-mode colours (`store.isDarkMode`) | ⏸ DEFERRED to S3 |

## 3. Tests (VERIFIED)

```
flutter analyze -> No issues found!
flutter test    -> 00:06 +37 ~1: All tests passed!   (~1 = parity renders, skipped by default)
```

New in this slice:
- **Store:** `addMedicine` fields, expiry, batch format, dose text, sort order, member count, adherence total, persistence.
- **`test/features/add_medicine_sheet_test.dart` (5):**
  - iOS defaults (500 mg, 1 tablet, After food, Daily, 2:07 PM, 4 members)
  - Save disabled for empty or space-only names
  - stepper 1…10 that follows the form
  - full flow (chip → dosage → +1 → drops → Before sleep → Sunita → Save → "Cetirizine 10 mg" on Schedule, "5 scheduled")
  - Cancel does not save
- **Bugs the tests found, now fixed:**
  - the header row overflowed with wider fonts
  - the stepper could pass 10 on rapid taps
- **Bug found in visual review, now fixed:** the sheet header `Stack` had no width, so "Cancel" overlapped the title (`sheet_scaffold.dart`).

## 4. Visual parity renders (new tool)

`test/golden/parity_renders_test.dart` renders screens at **390×844 @2x** (iPhone width) with the **real bundled Nunito + Material icon fonts**. Windows' Consolas stands in for the platform monospace font in these local renders only; it is not bundled.

Regenerate:
```bash
flutter test --tags golden --run-skipped --update-goldens test/golden
```

These renders are skipped in normal runs (`dart_test.yaml`), because font rasterisation differs per OS.

- `screenshots/flutter/s2_add_medicine_render_390.png` vs `screenshots/ios/10_add_medicine.jpg`: same sections, order, labels, defaults, field shapes, red Tablet tile, grey time pill with red clock, member chips.
- `screenshots/flutter/s1_schedule_render_390.png` vs `screenshots/ios/04_schedule.jpg`: at iPhone width, dose lines fit on one row, and Metformin wraps "1 tablet • After / dinner" exactly like iOS.

## 5. Runs

- **Android phone:** debug APK built and **installed** (`Success`). **Not launched, and no input sent**, because you were using the phone. Please open MediRoutine and try "+ Add Medicine".
- **Web:** build OK. The sheet opened from Schedule via a click in the built-in browser at 390×844 (VERIFIED). The pane was too small for a readable capture, so the render in §4 is the visual evidence.

## 6. Parity checklist for you

- [ ] "+ Add Medicine" opens the sheet; Cancel closes it
- [ ] Popular chip fills the name and turns red-tinted
- [ ] Dosage menu lists 9 options
- [ ] Stepper stops at 1 and 10; the label follows the selected type
- [ ] Type tiles, Frequency, Repeat, Assign chips select correctly
- [ ] Time pill opens a picker and shows the chosen time
- [ ] Save Reminder is greyed out until a name is typed
- [ ] After Save, the new medicine appears in Schedule at the right time and member
- [ ] Overall look matches `10_add_medicine.jpg`
