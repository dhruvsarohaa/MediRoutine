# Slice S3: App shell (splash, glass dock, tabs, dark mode, language)

Date: 2026-11-02. Committed but **not yet reviewed by you**.

## Done (VERIFIED: analyze clean, 51 tests pass, 7 parity renders)
- **Splash** (`SplashScreenView.swift`): moves to the shell after 1.8 s. Launch flag `NO_SPLASH=true`.
- **Glass dock + centre Scan button + tab switch** (`MainTabView.swift`): tabs 0–6 as in Swift; Profile selects tab 6.
- **Placeholders** name the slice that brings each tab: Home S4, Doctors/Vault S6, Profile S7, Family S8, Scan S12.
- **Preferences** (`DataStore.swift:9-31`) saved under the Swift `mr_*` keys: dark mode, language, user fields.
- **Translations** generated from `LanguageManager.swift` by `flutter_app/tool/gen_translations.py`: 227 phrases, 9 languages, with the Hindi → key fallback. `tr()` is used on the Schedule screen.
- **Language sheet** (`LanguageSelectionView.swift`), with a listen button via `flutter_tts` 4.2.5 (TTS_SERVICE query added to the Android manifest).
- **Dark mode** applied to Schedule, the dose cards, Add Medicine and sheets.
- **Profile tab** (until S7) holds the real **Preferences card** (Dark Mode switch, Language menu) plus a clearly labelled developer link to the backend check.
- **Launch flags:** `NO_SPLASH`, `DARK`, `TAB`, `ADD_MED` (via `--dart-define`).
- **Bugs found by tests and renders, now fixed:**
  - the splash had no Material ancestor (debug text style) and was not full width
  - ECG glyph and spinner sizing on the splash
  - the developer tile's background was hidden
  - the Material switch is replaced with the iOS-style `CupertinoSwitch` (`cupertino_ui`)
- **Web:** Hindi renders. Flutter fetched a Noto Sans fallback from `fonts.gstatic.com` at runtime (VERIFIED). Note: web downloads fallback fonts from Google for Indic scripts.

## Not done / not verified
- **Phone:** the APK built. The install result was **not confirmed** because the session hit its usage limit. Re-run:
  ```bash
  adb install -r flutter_app/build/app/outputs/flutter-apk/app-debug.apk
  ```
- **Language sheet** opens from Home's language pill, which comes in S4. Until then the language is changed via Profile → Preferences.
- TTS voice quality per language: UNVERIFIED.
- Renders: Indic scripts show as boxes in the test renders only (no Indic font in the test engine); Android and web draw them.
