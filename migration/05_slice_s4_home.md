# Slice S4: Home dashboard

Date: 2026-11-02. Started after S3 when you said to continue; your review of S3 and S4 is pending.

## Swift sources ported (read in full)
| Swift | Dart |
|---|---|
| `Views/HomeDashboardView.swift:3-733` (screen, square tiles, Ask Voice, filter chips) | `lib/features/home/home_screen.dart` |
| `HomeLiveHeartbeatCard` (`:896-1074`) | `lib/features/home/heartbeat_card.dart` |
| `UpcomingContainerDiagonalSweepAnimation` (`:1079-1139`) | `_DiagonalSweep` in `home_screen.dart` |
| `ECGHeartbeatView` (`Services/AppTheme.swift:246-417`) | `lib/core/theme/ecg_heartbeat.dart` (same P-Q-R-S-T maths, 30 fps) |
| Seed: vitals (`DataStore.swift:855-874`), medical documents (`:1015-1140`), insurance policies (`:1547-1616`) | `seed_data.dart`; `seed_documents.dart` **generated** by `tool/gen_seed_documents.py` (verbatim report texts); `seed_insurance.dart` |

New store data (persisted under the Swift keys `mr_vitals`, `mr_medicalDocuments`, `mr_insurancePolicies`): vitals + `latestVital`, medical documents and insurance policies. Their screens come in S6, S7 and S10; Home needs their counts and the latest BPM now.

## Behaviours and status
| Behaviour (Swift ref) | Status |
|---|---|
| Header: gradient avatar → Profile (tab 6), greeting by hour + LIVE badge, name, tagline (`:34-93`) | ✅ |
| SOS pill (`:100-118`) | ⏸ S9 (shows which slice) |
| Language pill with short label → Language sheet (`:121-135`) | ✅ |
| Bell with unread badge (`:138-165`) | ✅ badge; Notification Center ⏸ S5 |
| Heartbeat card: latest HR (72), beat every max(60/bpm, 0.75) s, ripple, "Sinus Rhythm"/"Pulse Synced" on tap, ECG trace with grid; tap → Profile (`:896-1074`) | ✅ (beat timing approximated with one repeating controller) |
| Heartbeat "Scan" pill → pulse scanner | ⏸ S7 |
| Low-stock/expiry strip for the first critical medicine, "+30 Refill" (`:175-208`) | ✅ |
| Next Medicine hero: member, name, dose, time, Take Now → toggle + "Dose Confirmed" alert; pulsing halo; diagonal light sweep (`:211-311`, `:511-515`) | ✅ |
| "All Doses Completed!" card when everything is taken (`:313-339`) | ✅ |
| Featured Services: Govt Schemes (⏸ S10), Med Vault → tab 3, Family Sync → tab 5, with live counts (`:343-384`) | ✅ counts and navigation |
| Health & Savings: Insurance (count), Save on Meds, Diet Plan (`:387-428`) | ✅ tiles; sheets ⏸ S10 |
| Today's Schedule: "N of M completed", View All → tab 1, All/Pending/Taken filters, dose cards, empty message (`:431-494`) | ✅ |
| Floating Ask Voice pill with breathing halo (`:502-507`, `:570-670`) | ✅ look; voice assistant ⏸ S11 |
| Reduce motion | ✅ `Motion` stops the looping animations when the OS asks (as `accessibilityReduceMotion` does for Ask Voice) |

## Parity fixes found in this slice
- **iOS 26 glass:** your screenshots use the iOS 26 path of `.liquidGlass`, which ignores the accent colour (`AppTheme.swift:89-97`). The shared card style now draws white glass with a neutral shadow (no tinted borders) everywhere.
- **Filter chips** scroll instead of overflowing with large system fonts (found by tests).

## Tests (VERIFIED)
```
flutter analyze -> No issues found!
flutter test    -> +59 ~1: All tests passed!
```
`test/features/home_screen_test.dart` (8):
- seeded header, strip, hero, tile counts, chips
- the filters
- Take Now → alert → next dose
- the celebration card
- refill moving the strip to Metformin
- navigation (View All, Vault, Family, avatar, language sheet)
- later-slice messages
- ECG wave maths

`test/flutter_test_config.dart` freezes the looping animations for all tests.

## Renders and phone
- `screenshots/flutter/s4_home.png` and `s4_home_dark.png` (390×844 @2x, real fonts) vs `screenshots/ios/01_home.jpg`: same sections, order, texts and counts.
- **Phone:** debug APK installed (`Success`). Not launched, and no input sent.

## Parity checklist for you
- [ ] Header (avatar, greeting, LIVE, SOS, EN, bell badge 3)
- [ ] Heartbeat card beats; ECG scrolls; tap shows "Pulse Synced" and opens Profile
- [ ] Expiry strip + "+30 Refill"
- [ ] Next Medicine card (sweep, halo), Take Now → "Dose Confirmed"
- [ ] Tiles: counts 4 Records / 4 Profiles / 3 Policies; Med Vault and Family switch tabs
- [ ] Today's Schedule filters and View All
- [ ] Ask Voice pill floats above the dock
- [ ] Dark mode (Profile → Preferences) looks right on Home
