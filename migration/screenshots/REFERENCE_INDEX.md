# UI reference index (screenshots and videos of the iOS app)

This is the single list Codex and the owner use to know **which picture shows what**. Codex must read it before porting any screen, and must update it whenever new files are added.

## Where files go
| Kind | Folder | Naming |
|---|---|---|
| iOS screenshots (the parity reference) | `migration/screenshots/ios/` | `NN_screen_state[_dark].jpg|png`, continue numbering after the last file (next is `20_`). Example: `20_family_member_profile.png`, `21_home_dark.png` |
| iOS screen recordings | `migration/screenshots/ios-video/` | `NN_flow_name.mp4|mov`. **Not committed** (git-ignored, too big). Keep the file locally |
| Frames taken from a video | `migration/screenshots/ios-video/frames/<video_name>/` | `f001.png`, `f002.png`… plus a one-line note per frame in the table below. These **are** committed |
| Our Flutter renders and phone/web captures | `migration/screenshots/flutter/` | `sN_screen_state.png` (made by `flutter test --tags golden …` or by hand) |

Never rename or delete an existing reference file (ask the owner first). Add new ones.

## How Codex looks at them
- Open the image file directly (image attach/view) and compare with the matching Flutter render in `migration/screenshots/flutter/`.
- A video cannot be "watched". Ask the owner for 3-8 key frames per video, or, if `ffmpeg` is available (it was **not** installed on 2026-11-02; ask before installing anything), extract frames:
  `ffmpeg -i migration/screenshots/ios-video/NN_name.mp4 -vf fps=2 migration/screenshots/ios-video/frames/NN_name/f%03d.png`
  Then describe each frame's behaviour (animation, transition, timing) in the "Videos" table, and port the behaviour, not just the still look.
- Every parity claim in a slice doc must name the reference file it was compared with.

## Screenshots (iOS, light mode unless stated)
| File | Screen / state | Slice | Flutter render to compare |
|---|---|---|---|
| `01_home.jpg` | Home dashboard | S4 (done) | `flutter/s4_home.png` |
| `02_scanner_scanning.jpg` | Prescription scanner, scanning | S12 | |
| `03_scanner_idle.jpg` | Prescription scanner, idle (iOS shows a stored demo sample; the Flutter scanner shows an empty viewfinder until you take a photo) | S12 | none yet |
| `04_schedule.jpg` | Schedule tab | S1 (done) | `flutter/s1_schedule.png` |
| `05_doctors.jpg` | Doctors tab | S6 (done) | `flutter/s6_doctors.png` |
| `06_profile_telemetry.jpg` | Profile, Health Telemetry | S7 (done) | `flutter/s7_profile_telemetry.png` |
| `07_profile_account.jpg` | Profile, Account & Care | S7 (done) | `flutter/s7_profile_account.png` |
| `08_sos.jpg` | Emergency SOS sheet | S9 | `flutter/s9_sos.png` (countdown/Medical Info: `s9_countdown.png`, `s9_medical_info.png`; no iOS references for those states) |
| `09_notification_center.jpg` | Notification Center | S5 (done) | `flutter/s5_notification_center.png` |
| `10_add_medicine.jpg` | Add Medicine sheet | S2 (done) | `flutter/s2_add_medicine.png` |
| `11_family.jpg` | Family tab | S8 | `flutter/s8_family.png` |
| `12_otp_link.jpg` | Family OTP link modal | S8 | `flutter/s8_otp.png` |
| `13_add_member.jpg` | Add family member | S8 | `flutter/s8_add_member.png` |
| `14_govt_schemes.jpg` | Govt Health Schemes | S10 | `flutter/s10_schemes.png`, `s10_scheme_detail.png`; paired `s10_schemes_compare.png` |
| `15_vault.jpg` | Medical History Vault | S6 (done) | `flutter/s6_vault.png` |
| `16_insurance.jpg` | Insurance Vault | S10 | `flutter/s10_insurance.png`; additional `s10_insurance_dark.png`, `s10_ecard.png`, `s10_add_policy.png`; paired `s10_insurance_compare.png` |
| `17_savings.jpg` | Medicine Savings guide | S10 | `flutter/s10_savings.png`, `s10_price_example.png`; paired `s10_savings_compare.png` |
| `18_diet.jpg` | Diet Plan | S10 | `flutter/s10_diet.png`, `s10_diet_meals.png`; paired `s10_diet_compare.png` |
| `19_voice_assistant.jpg` | Voice Health Assistant | S11 | `flutter/s11_voice.png`, `s11_voice_answer.png`, `s11_voice_listening.png` |
| `20_scanner_import_all_partial.jpg` | Cropped capture (owner's screen share) showing the bottom of the Prescription Scanner result: red **"1-Tap Import All"** button, **"Scan via Camera"** and a photos button, over the Fortis sample prescription. Part of the image is an unrelated Claude desktop error window on the left; ignore it. Use only for the scanner import button | S12 | |
| *(add new rows here)* | | | |

## Videos
| File | What it shows (flow, duration) | Key frames folder | Slice | Behaviour notes (animations, timings, transitions) |
|---|---|---|---|---|
| `01_whatsapp_2026-11-02_19-21-14.mp4` (11.8 MB, local only, git-ignored) | **Not reviewed yet.** The owner supplied it on 2026-11-02 as a screen recording of the iOS app; its content and length are unknown until frames are extracted or the owner describes it | not extracted (ffmpeg not installed) | to be assigned | Ask the owner what flow it shows and for 3-8 key frames, or ask before installing ffmpeg |
