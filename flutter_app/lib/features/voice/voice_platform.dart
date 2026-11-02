import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_tts/flutter_tts.dart';
import 'package:record/record.dart';

/// Microphone access, behind an interface so the controller can be tested without a device.
abstract class VoiceRecorder {
  /// Starts streaming 16 kHz mono 16-bit PCM to [onData]. Returns false when the microphone
  /// permission was refused.
  Future<bool> start(void Function(Uint8List pcm) onData);

  Future<void> stop();
}

/// Uses `package:record` (7.1.2, verified on pub.dev: Android + web). Streaming PCM works on every
/// platform without file access.
class RecordPackageRecorder implements VoiceRecorder {
  final AudioRecorder _recorder = AudioRecorder();
  StreamSubscription<Uint8List>? _sub;

  @override
  Future<bool> start(void Function(Uint8List pcm) onData) async {
    if (!await _recorder.hasPermission()) return false;
    final stream = await _recorder.startStream(
      const RecordConfig(
        encoder: AudioEncoder.pcm16bits,
        sampleRate: 16000,
        numChannels: 1,
      ),
    );
    _sub = stream.listen(onData);
    return true;
  }

  @override
  Future<void> stop() async {
    await _sub?.cancel();
    _sub = null;
    if (await _recorder.isRecording()) await _recorder.stop();
  }
}

/// Text-to-speech, behind an interface for tests.
abstract class VoiceSpeaker {
  /// Speaks [text] in [languageCode] (e.g. `hi-IN`). Returns false when the device has no voice
  /// for that language (nothing is spoken then). [onDone] fires when speech ends or is stopped.
  Future<bool> speak(String text, String languageCode, void Function() onDone);

  Future<void> stop();

  Future<void> dispose();
}

class FlutterTtsSpeaker implements VoiceSpeaker {
  FlutterTts? _tts;

  @override
  Future<bool> speak(
    String text,
    String languageCode,
    void Function() onDone,
  ) async {
    final tts = _tts ??= FlutterTts();
    await tts.stop();
    final langs =
        ((await tts.getLanguages) as List?)
            ?.map((e) => e.toString().replaceAll('_', '-').toLowerCase())
            .toList() ??
        const <String>[];
    // Some engines list only the language ("hi") or use another region ("hi-IN" vs "hi_IN").
    final wanted = languageCode.toLowerCase();
    final base = wanted.split('-').first;
    final match =
        langs.any((l) => l == wanted) ||
        langs.any((l) => l.split('-').first == base);
    if (!match) return false;
    tts.setCompletionHandler(onDone);
    tts.setCancelHandler(onDone);
    tts.setErrorHandler((_) => onDone());
    await tts.setLanguage(languageCode);
    await tts.setSpeechRate(0.45);
    await tts.speak(text);
    return true;
  }

  @override
  Future<void> stop() async => _tts?.stop();

  @override
  Future<void> dispose() async => _tts?.stop();
}
