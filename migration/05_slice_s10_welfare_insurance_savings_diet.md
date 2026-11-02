# Slice S10: Schemes, Insurance, Savings and Diet

2026-11-02. Owner approved S9 at `b56aaeb` and authorized this slice. Implemented in the requested order: Govt Health Schemes, Insurance Vault, Medicine Savings, Diet Plan. S10 awaits owner approval; S11 remains gated.

## Sources and implementation

| Swift reference | Flutter port |
|---|---|
| `Views/GovtHealthSchemesView.swift:3`, `:344`, `:405` | `lib/features/schemes/schemes_sheet.dart:16`, `:363`: search, category chips, featured scheme, rows, detail, checklist, documents, application steps, portal/helpline actions |
| `Views/HealthInsuranceVaultView.swift:3`, `:154`, `:268`, `:392`, `:434`, `:485` | `lib/features/insurance/insurance_sheet.dart:17`: carousel, policy details, members, claim-guide reference, e-card, add form and delete confirmation |
| `Views/MedicineSavingsGuideView.swift:3`, `:209`, `:309` | `lib/features/savings/savings_sheet.dart:15`: calculator, search, five source notes and price cards |
| `Views/DietPlanView.swift:3`, `:209`, `:322` | `lib/features/diet/diet_sheet.dart:19`: condition selector, session water example, macros, condition notes, four meals and food/medicine notes |
| `Models/Models.swift:237` scheme, `:515` policy, `:550` price, `:573` diet shapes | `lib/models/welfare.dart:30`, `:87`, `:130`; existing `models/insurance_policy.dart:61` daysLeft retained |
| `ViewModels/DataStore.swift:1217` scheme seeds, `:1474` add/delete policy, `:1547` insurance, `:1617` prices, `:1713` meals | `store/welfare_seed_data.dart`, existing `store/seed_insurance.dart`, `AppStore.addInsurancePolicy:407`, `deleteInsurancePolicy:426`, `newInsuranceTpaId:434` |
| Home four S10 placeholders | Real sheet entry points, `features/home/home_screen.dart:122`, `:149`, `:157`, `:165` |

VERIFIED source extraction: `tool/gen_welfare_seeds.py` takes explicit paths, reads Swift without changing it, and asserts **6 schemes, 8 price comparisons, 4 meals, 13 diet/food note paragraphs, 5 savings notes and 4 statutory-note paragraphs**. Real scheme, insurer, brand, manufacturer and medicine names remain. The three existing insurance seeds are reused. Canned voice answers later in DataStore are S11 and are not included.

Shared styling uses `PillButton`, `SheetPillButton`, `FormSection`, `Palette`, `AppColors` and `liquidGlassDecoration`. `core/widgets/reference_widgets.dart:37` provides common reference sheets, dense borderless input decoration (`:65`), review labels (`:85`), popup choices and detail rows. `PillButton.fontSize` is optional with its existing default unchanged. No state/router/network package was added. Listed URLs and telephone actions reuse the previously verified `url_launcher` through an injectable `core/platform/reference_launcher.dart` adapter.

## Behavior and limits

- VERIFIED in tests: scheme category and case-insensitive name/acronym/summary search compose. The featured AB-PMJAY card follows the same filter, fixing Swift's hero bypass of search. All six scheme records have details, benefits, documents and ordered steps. Checklist selections remain local to the sheet; the result is only a checked count. Checking 60% does not certify eligibility.
- VERIFIED in widget/store tests: insurance add validates insurer, policy number, holder and a nonnegative integer hospital count; invalid input keeps the sheet open with red feedback. The form uses grouped borderless rows and a styled five-theme popup. Add inserts first, creates the softened local notification and persists both collections. Delete asks for confirmation, persists, and an intentionally empty vault remains empty after reload. Carousel selection resets safely after collection changes. The full run caught a 4px overflow on another insurer's card; bounded title lines and explicit line height fix it.
- Source add-policy defaults remain: empty plan becomes Standard Mediclaim; empty TPA becomes In-House Cashless Desk; empty TPA ID gets a local MA-###### identifier. Valid-from is 90 days before save and valid-till is 275 days after save, as in Swift. These are generated reference dates, not insurer validation. The existing seed dates also depend on the store clock. Remaining balance is retained in the model but no claim ledger exists.
- E-card is a saved reference with the entered policy number. Its QR symbol is an illustration, not an encoded policy or hospital pass. No insurer authentication, cashless authorization, network-hospital lookup or verification occurs. The source claim guide is summarized without promising approval or presenting the inherited notice deadlines as verified requirements.
- VERIFIED in tests: price difference is `max(brand - generic, 0)`, percentage truncates toward zero using Swift's `(brand - generic) / brand * 100`, or zero when the brand price is zero. A higher generic price produces a negative percentage but a clamped zero amount, preserving Swift. Crocin is ₹25.50 / 79%; Glycomet-GP 2 is ₹117 / 80%. These are arithmetic on static source prices, not current quotes or therapeutic equivalence.
- Annual illustration retains Swift's explicit **monthly spend × 12 × 0.80**, slider ₹500–₹10,000 in ₹250 steps, initially ₹2,500 → ₹24,000. The 80% is visibly an assumption; it is not calculated from the eight examples or promised savings. Search includes brand, generic name and manufacturer. Swift's unused selectedFilter has no control to port.
- VERIFIED in tests: daysLeft clamps expired dates to zero and counts complete days; exact expiry, less than 24 hours, 24/48 hours and a leap-day interval are covered. Cross-timezone/DST equivalence to Swift Calendar is UNVERIFIED.
- Diet uses the three Swift condition choices and source notes. As in Swift, changing the condition changes notes, not the four meals or macro values. Water starts at 1,250 mL, adds 250 mL and stops at 4,000; progress caps at 100%. It is session-only and never writes vitals. The source 2,500 mL display is labelled an example, not a personal target.
- Source macros remain 1,850 kcal, carbs 210g / 45%, protein 85g / 25%, fats 45g / 20%, fiber 38g / High. The inherited percentages total 90%; they are not recalculated into a nutrition recommendation. Meals retain foods, calories/GI, medicine references and benefit paragraphs, with source/unverified/review context. Medicine references are static and explicitly not linked to the user's schedule. The unused model fields foodsToAvoid/hydrationTargetML remain data, as Swift's meal card does not show them.

⚕️ **(medical review)** All displayed diet/nutrition and savings material is source content or neutral explanation, with visible review markers at its paragraph/card/section. Source therapeutic and nutrition statements have not been reviewed. No additional dietary, prescribing or substitution advice was authored.

## Wording before / after

| Swift wording / behavior | Flutter wording / behavior |
|---|---|
| “ACTIVE 2026”, “100% CASHLESS”, source benefit figures presented as current | “SCHEME REFERENCE (medical review)”; coverage shown as a source figure; “Source only”; source terms/legal applicability explicitly unverified |
| Eligibility score ≥60%: “Congratulations! Your household appears eligible for full benefits.” | Checked count only; no eligibility result |
| ABHA creation “generate right inside MediRoutine”; implied app integration | Explicitly says creation/integration is not implemented in this app |
| Patient-rights/legal mandates stated as current facts | “Patient rights & price references”; source provisions summarized, current legal applicability not verified |
| “Active Cover & Cards” | “Saved Cover & Cards” |
| “instant cashless hospital approvals” | “Save a reference to your policy details on this device.” |
| “TPA 24×7” | “TPA call” (opens external handler) |
| “N+ Cashless Hospitals”, “Room Rent Eligibility”, verified member ticks | “N hospitals” with “source count”; “Room Rent Terms”; plain entered member chips |
| “How to Avail 100% Cashless Treatment” | “Source cashless claim guide”; approval/terms depend on insurer and are not verified by the app (medical review) |
| “Hospital TPA Verification Pass”, “Scan at Hospital Cashless Desk” | “Policy Reference”; “SAVED REFERENCE • NOT PROOF OF COVER”; “QR illustration only — not a scannable code”; no insurer verification/hospital approval (medical review) |
| Policy-added notification implies emergency cashless readiness | Policy “saved on this device”; no activation claim |
| “Save Up to 85% on Meds” | “Savings illustration”; “PHARMACY PRICE EXAMPLES” |
| “Your Estimated Annual Family Savings” | “Example annual difference”; “80% assumption only (medical review)” |
| “5 Golden Rules to Cut Medicine Bills” | “5 Source Savings Notes (medical review)” |
| NMC mandate / exact bio-equivalence / local stock search / rebate as reliable guidance | Source guidance and prices/equivalence explicitly unverified; no inventory lookup; “Source claims a 15% bulk rebate; unverified.” Each paragraph marked (medical review) |
| “Buy Chronic Medications in 90-Day Bulk” | “90-day bulk example”, with unverified-source note (medical review) |
| “N Verified” (`MedicineSavingsGuideView.swift:173`) | “N examples”; no verification check |
| “SAVE N%”, “Your Pocket +₹N”, verified generic icon / efficacy savings tip | “DIFFERENCE N%”, ₹N “difference”, “Brand example” / “Generic example”; no verification icon; static prices/equivalence not verified (medical review) |
| Home savings “Save up to 85%”, diet “Low GI meals” | “Price examples”, “Meal examples” |
| “Clinical Diet Plan” | “Diet Plan”; “Source nutrition examples; unverified. (medical review)” |
| “DAILY HYDRATION TRACKER”, clinical macro targets | “HYDRATION EXAMPLE”; “Session-only example; not a target. (medical review)”; “SOURCE MACRO EXAMPLE (medical review)” |
| Condition “Nutrition Protocol”, “TODAY'S CLINICAL MEAL SCHEDULE” | Condition “source notes (medical review)”; “SOURCE MEAL EXAMPLES (medical review)” |
| “Heart & Sugar Guard Oats Bowl”, other therapeutic meal titles | “Oats bowl (source example)”, “Quinoa & dal thali (source example)”, “Green tea & roasted seeds (source example)”, “Steamed bowl (source example)” |
| “RECOMMENDED FOODS”, “PAIR WITH SCHEDULED MEDICINES” | “FOODS IN SOURCE EXAMPLE (medical review)”, “SOURCE MEDICINE REFERENCES (medical review)”; examples not linked to the schedule |
| Clinical benefit and medicine/food paragraphs asserted as advice | “Source benefit claim (unverified): … (medical review)”; “Source medicine & food notes (medical review)” |

## Verification

- VERIFIED: `dart format lib test` clean (91 files, zero changes on final pass); `flutter analyze`: **No issues found**.
- VERIFIED: full `flutter test --reporter compact`: **164 passed, 1 skipped**, no failures. Skipped item is the opt-in golden suite. This is 17 additional tests over S9's 147.
- New coverage: `test/models/welfare_test.dart` **5** (seed counts/round trips, difference/percentage edge cases, annual bounds, daysLeft, policy round trip); `test/store/insurance_actions_test.dart` **1** (add/notification persistence, delete, empty reload and local TPA ID); `test/features/schemes_test.dart` **2** (filter/search and checklist); `test/features/insurance_savings_diet_test.dart` **8** (invalid/add/e-card, carousel/delete, empty vault, borderless/popup styling, mocked TPA launcher, calculator/search, condition/water/no-vitals-write and dark diet); Home **1** added test opens all four real sheets. Existing Home expectations updated.
- VERIFIED: `flutter test --tags golden --run-skipped --update-goldens test/golden --plain-name S10`: **6 passed**, generating **10 PNGs**. All opened/inspected, copied to `migration/screenshots/flutter/`. Four paired reference/comparison PNGs are also saved there.
- VERIFIED: S10 feature/helper grep has no `TextButton`, `FilledButton`, `ElevatedButton`, `OutlinedButton`, `ListTile`, `DropdownButton`, direct Flutter Material import, raw `Color(...)` or `Colors.*`. Input style assertions check `InputBorder.none` / no floating label. The optional Impeccable detector returned `[]`; it does not substantively validate Dart layout or replace renders/tests.
- Build, USB installation and secret-scan results are recorded below after completion.

No package was added. Browsed the source-listed official portals as a read-only check: [ABDM](https://abdm.gov.in/) returned an NHA page, [Jan Aushadhi](https://janaushadhi.gov.in/) returned a JavaScript page, [PM-JAY](https://pmjay.gov.in/) and [NHM](https://nhm.gov.in/) timed out; U-WIN/MoHFW provided no useful extract. **UNVERIFIED:** live eligibility, benefit amounts, stock/prices, legal obligations, clinical equivalence, insurer terms or nutrition claims. These attempts are not verification of those statements. No new endpoint or external data service was invented.

## Render comparison and differences

| iOS reference | Flutter evidence | Inspected hierarchy / differences |
|---|---|---|
| `ios/14_govt_schemes.jpg` | `s10_schemes.png`, `s10_scheme_detail.png`, `s10_schemes_compare.png` | Amber welfare header/search, horizontal pills, amber-to-teal hero, scheme rows and accent avatars retained. No Active/100%-cashless badge. Flutter header/hero is taller; three rows versus roughly five fit at this viewport. Source/review copy adds space. |
| `ios/16_insurance.jpg` | `s10_insurance.png`, `s10_insurance_dark.png`, `s10_ecard.png`, `s10_add_policy.png`, `s10_insurance_compare.png` | Blue/dark rounded card, faint circle, gold chip, mono policy number, dots, cyan/green actions, grouped details, family chips and delete retained. Dates/days left are visible. Row icons use cyan; larger spacing puts delete below the first viewport. e-card intentionally has reference styling rather than a verification-pass presentation. |
| `ios/17_savings.jpg` | `s10_savings.png`, `s10_price_example.png`, `s10_savings_compare.png` | Dark green hero/calculator, search, numbered five-note card and comparison cards retained. Slider is explicitly app-colored; review labels increase vertical space. First full price card requires scroll. |
| `ios/18_diet.jpg` | `s10_diet.png`, `s10_diet_meals.png`, `s10_diet_compare.png` | Equal condition segments, cyan water card/progress, four macro tiles, condition-note card, four meal cards and medicine/food section retained. Review context makes cards taller; first meal starts near the bottom instead of halfway down. |

VERIFIED by visual inspection: all four paired images were viewed side by side after the final carousel fix. Layout hierarchy and app palette follow the references. **Not pixel-identical:** bundled Nunito substitutes SF Rounded, Material symbols substitute SF Symbols, toolbar Close is on the shared app's left side, glass/shadows differ, and truthful/review text changes density. Scheme detail/add-policy/e-card/dark and scrolled examples have no supplied matching iOS screenshot. No source screenshot was renamed or changed.

## Owner parity checklist

- [x] Home opens each of the four sheets; styled Close returns (widget test).
- [x] Schemes: header/search/chips/hero/list/detail/checklist/documents/steps present; filter/search and count behavior tested.
- [x] Insurance: seeded carousel, selected details, members, e-card, add validation, popup theme and confirmed delete; persistence and empty reload tested.
- [x] Savings: 80% example arithmetic, slider, search, numbered notes and eight price cards; no Verified claim.
- [x] Diet: three selectors, session water, source macros/notes, four meals and food/medicine notes; no vitals write.
- [x] App-styled buttons/inputs; all supplied references compared and differences recorded.
- [ ] Owner phone UI/UX approval. Runtime external telephone/browser handoff is NOT RUN; launcher handoff is mocked in tests. No phone launch/input is performed by the builder.

## Finishing record

- VERIFIED: debug APK build succeeded. `adb -s D6LJYHF6RWIBXWBI install -r build/app/outputs/flutter-apk/app-debug.apk` returned **Success**. No app launch or phone input.
- VERIFIED: JavaScript web build with `API_BASE_URL=http://localhost:8000` succeeded. Existing flutter_tts Kotlin-plugin and Wasm dry-run compatibility warnings remain; Wasm is not verified.
- Source/Backend changes: none. No dependency, manifest or medication/regulation-rule changes.
- VERIFIED staged secret scan: zero credential-pattern matches, zero sensitive filenames, zero protected Swift/Backend changes; `git diff --cached --check` clean. One commit for S10 on `flutter-port`; owner approval pending.
