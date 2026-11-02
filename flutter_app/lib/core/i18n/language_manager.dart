import 'package:flutter_tts/flutter_tts.dart';

import '../../models/app_language.dart';
import 'translations.dart';

/// `LanguageManager` (Services/LanguageManager.swift).
class LanguageManager {
  LanguageManager._();

  static final LanguageManager shared = LanguageManager._();

  FlutterTts? _tts;

  /// `translate(_:to:)` (:13-26): English returns the key; otherwise the language's table,
  /// then the Hindi table, then the key itself.
  static String translate(String key, AppLanguage language) {
    if (language == AppLanguage.english) return key;
    final own = kTranslations[language]?[key];
    if (own != null) return own;
    if (language != AppLanguage.hindi) {
      final hindi = kTranslations[AppLanguage.hindi]?[key];
      if (hindi != null) return hindi;
    }
    return key;
  }

  /// `speak(text:language:)` (:29-47): reads the translated text in the language's voice at 0.9×
  /// the default rate. If the device has no voice for the language, the engine's default is used.
  Future<void> speak(String text, AppLanguage language) async {
    final tts = _tts ??= FlutterTts();
    await tts.stop();
    final langs =
        (await tts.getLanguages as List?)
            ?.cast<Object>()
            .map((e) => e.toString())
            .toList() ??
        const [];
    final wanted = language.code;
    final fallback = 'en-IN';
    final available = langs.any((l) => l.toLowerCase() == wanted.toLowerCase())
        ? wanted
        : fallback;
    await tts.setLanguage(available);
    await tts.setSpeechRate(
      0.45,
    ); // flutter_tts default is 0.5 on Android/web; Swift uses 0.9× default
    await tts.speak(translate(text, language));
  }

  Future<void> stopSpeaking() async => _tts?.stop();
}
