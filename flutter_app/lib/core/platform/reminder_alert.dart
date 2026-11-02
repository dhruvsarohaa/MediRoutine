import 'package:flutter/services.dart';

import '../../core/i18n/language_manager.dart';
import '../../models/app_language.dart';

/// The iOS app uses a custom two-note WAV (`AlertSoundPlayer.swift`). Flutter uses
/// the platform alert sound, then the existing language/TTS service.
Future<void> playReminderAlert(
  String medicineName,
  AppLanguage language,
) async {
  try {
    await SystemSound.play(SystemSoundType.alert);
  } on Object {
    // Speech remains available if the platform does not provide an alert sound.
  }
  try {
    await LanguageManager.shared.speak(
      'Medicine reminder. Time to take $medicineName.',
      language,
    );
  } on Object {
    // The notification itself remains available if a voice is not installed.
  }
}
