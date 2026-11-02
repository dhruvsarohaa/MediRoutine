# Slice S8: Family

**Status: ready for owner review with documented visual differences.** Swift references: `MediRoutine/Views/FamilySyncView.swift`, `FamilyMemberProfileView.swift`, `ViewModels/DataStore.swift:458-495`, `Models/Models.swift:470-499`. Flutter: `flutter_app/lib/features/family/family_screen.dart`, `lib/store/app_store.dart`.

## Family member profile audit

| Swift element | Flutter status |
|---|---|
| Navigation title/back, avatar, name/relation, age/condition, phone | Implemented; avatar uses member colour rather than Swift's pink/orange gradient. |
| Call and Message | Implemented via `url_launcher`; mocked in tests. Device handlers NOT VERIFIED. |
| Health Telemetry / Medications selector | Implemented; appearance differs from Swift segmented control. |
| Blood pressure, heart rate and blood sugar rows with status | Implemented as explicitly labelled **example readings**, because Swift values are hard-coded for every person. ⚕️ Status labels are inherited examples, not clinically reviewed. |
| Clinical notes, empty fallback | Implemented. |
| Member / All medication filter, empty state, name, dose, stock | Implemented; icon, low-stock tint and card styling still differ. |
| Edit Profile & Telemetry button, name, phone, condition, notes, save/cancel | Implemented; label softened to Edit Profile. Validation differs from Swift. |

## Wording and behavior differences

| Swift wording | Flutter wording |
|---|---|
| “Family Health Synchronized” / “All good! No critical alerts.” | “Family members saved on this device” |
| “encrypted link”, “End-to-End Caregiver Security”, “Mutual Cryptographic Handshake…” | “Family link demonstration” and “This demonstration does not verify a code, synchronize records, send alerts, or connect caregivers.” |
| “Verify & Pair Device” | Button retains the reference label; the prominent demo notice and result state say no device is paired. |

The OTP is a static demo. Add/edit requires a name, age 0–120, and a phone number with at least seven digits; invalid input stays open with feedback. First emergency contact is primary, matching Swift; deletion does not promote another.

## Verification and parity

- VERIFIED: `flutter analyze` clean; `flutter test` 124 passed, 1 skipped. Five Family widget tests cover CRUD, mocked launcher, OTP and validation; two store tests cover persistence and primary-contact behavior.
- VERIFIED: S8 golden render test generated four renders; `s8_otp.png` compared with `ios/12_otp_link.jpg`, `s8_add_member.png` with `ios/13_add_member.jpg`, `s8_family.png` with `ios/11_family.jpg`. The six boxes, cyan button, segmented toggle and grouped form are present; spacing, type, icons and colors remain approximate. The profile has no iOS screenshot in the supplied index.
- VERIFIED: Debug APK built and `adb -s D6LJYHF6RWIBXWBI install -r` returned Success; app not launched.
- NOT RUN: actual telephone/SMS handler behavior on device, phone UI review.

### Owner-requested restyle

VERIFIED: Family header, member actions, profile controls and OTP actions use `PillButton` / `CircleAction` or existing shared widgets; `rg` finds no stock Material button or ListTile names in `lib/features/family`. The three S8 renders were regenerated and inspected against `ios/11_family.jpg`, `12_otp_link.jpg`, and `13_add_member.jpg`. Matching is approximate: Nunito, Material icons, sheet spacing and form field labels differ; demo wording deliberately replaces unsupported security and synchronization claims. VERIFIED: `flutter analyze` clean, `flutter test` 124 passed / 1 skipped, and debug APK reinstall succeeded without launching.

## Owner parity checklist

- [ ] Family list and actions; add/edit/delete and validation
- [ ] OTP pair/share demonstration and clear demo wording
- [ ] Profile example readings, medications, call/message and edit
- [ ] Light and dark appearances; device phone and messaging handlers
