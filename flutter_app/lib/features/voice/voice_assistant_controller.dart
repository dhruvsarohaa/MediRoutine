import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';

import '../../core/api/ai_api.dart';
import '../../core/api/api_client.dart';
import '../../models/app_language.dart';
import '../../models/voice_interaction.dart';
import 'agent/voice_agent.dart';
import 'voice_logic.dart';
import 'voice_platform.dart';

enum VoiceState { idle, listening, transcribing, thinking, speaking, failed }

/// `VoiceAssistantEngine` (Services/VoiceAssistantEngine.swift): one conversation turn is
/// record -> transcribe (backend) -> ask (backend) -> speak. The providers (Groq, then Gemini) live
/// on the server, so no key is ever in the app.
///
/// Differences from Swift: no on-device speech recogniser fallback (Apple Speech has no
/// equivalent here); if transcription fails the user is asked to type; if the answer cannot be
/// fetched but the question contains an emergency phrase, a fixed "call 112" reply is shown.
class VoiceAssistantController extends ChangeNotifier {
  VoiceAssistantController({
    required this.api,
    required this.recorder,
    required this.speaker,
    required this.language,
    required this.onInteraction,
    DateTime Function()? clock,
    this.autoSpeakReplies = true,
    this.agent,
    this.userName,
    this.onFinished,
  }) : _clock = clock ?? DateTime.now;

  /// Tool-calling assistant (can read and change the app's data). Null: plain question answering.
  final VoiceAgent? agent;

  /// This phone's user name, for the assistant.
  final String Function()? userName;

  /// Called after an answer is ready (the sheet closes itself when the assistant opened a screen).
  final void Function()? onFinished;

  final AiApi api;
  final VoiceRecorder recorder;
  final VoiceSpeaker speaker;
  final void Function(VoiceHealthInteraction) onInteraction;
  final DateTime Function() _clock;
  bool autoSpeakReplies;

  /// The app language; changes take effect on the next question.
  AppLanguage language;

  static const maxHistoryTurns = 8;

  VoiceState _state = VoiceState.idle;
  VoiceState get state => _state;
  String transcript = '';
  String reply = '';
  String? errorMessage;

  /// Shown when a reply could not be spoken (e.g. no voice installed for the language).
  String? notice;

  bool get isListening => _state == VoiceState.listening;
  bool get isBusy =>
      _state == VoiceState.transcribing || _state == VoiceState.thinking;

  final List<ChatTurn> _history = [];
  final BytesBuilder _pcm = BytesBuilder(copy: false);
  RecordingMonitor _monitor = RecordingMonitor();
  Timer? _ticker;
  DateTime? _startedAt;
  bool _starting = false;
  bool _disposed = false;
  int _turn = 0; // invalidates in-flight work after cancel()

  void _set(VoiceState s, {String? error}) {
    _state = s;
    errorMessage = s == VoiceState.failed ? error : null;
    if (!_disposed) notifyListeners();
  }

  /// Mic button: start listening, stop and answer, or stop speaking.
  void toggleListening() {
    switch (_state) {
      case VoiceState.listening:
        finishListening();
      case VoiceState.speaking:
        stopSpeaking();
      case VoiceState.idle:
      case VoiceState.failed:
        startListening();
      case VoiceState.transcribing:
      case VoiceState.thinking:
        break;
    }
  }

  Future<void> startListening() async {
    if (_starting || _state == VoiceState.listening || isBusy) return;
    _starting = true;
    final turn = ++_turn;
    try {
      await speaker.stop();
      transcript = '';
      reply = '';
      notice = null;
      _pcm.clear();
      _monitor = RecordingMonitor();
      _startedAt = _clock();
      final granted = await recorder.start(_onAudio);
      if (turn != _turn) {
        await recorder.stop();
        return;
      }
      if (!granted) {
        _set(
          VoiceState.failed,
          error: "Microphone permission is required. Enable it in your device's app settings, or type your question.",
        );
        return;
      }
      _set(VoiceState.listening);
      _ticker = Timer.periodic(const Duration(milliseconds: 200), (_) {
        if (_monitor.shouldStop(_elapsed())) finishListening();
      });
    } catch (e) {
      _set(VoiceState.failed, error: 'Audio problem: $e');
    } finally {
      _starting = false;
    }
  }

  double _elapsed() =>
      _clock().difference(_startedAt ?? _clock()).inMilliseconds / 1000.0;

  void _onAudio(Uint8List chunk) {
    if (_state != VoiceState.listening) return;
    _pcm.add(chunk);
    _monitor.onChunk(peakAmplitude(chunk), _elapsed());
  }

  /// Stops recording and runs the rest of the turn.
  Future<void> finishListening() async {
    if (_state != VoiceState.listening) return;
    _ticker?.cancel();
    _ticker = null;
    final turn = _turn;
    _set(VoiceState.transcribing);
    await recorder.stop();
    if (turn != _turn) return;
    if (!_monitor.hadSpeech) {
      // Never send silence to speech-to-text: it hallucinates words.
      _set(
        VoiceState.failed,
        error: "I didn't hear anything. Please try again.",
      );
      return;
    }
    try {
      final text = await api.transcribe(pcm16ToWav(_pcm.takeBytes()));
      if (turn != _turn) return;
      transcript = text;
      await _answer(text, turn);
    } on ApiException catch (e) {
      if (turn != _turn) return;
      _set(
        VoiceState.failed,
        error:
            'Could not understand the recording (${e.message}). You can type your question instead.',
      );
    }
  }

  /// Typed (or suggested-chip) question: same pipeline minus recording.
  Future<void> ask(String text) async {
    final question = text.trim();
    if (question.isEmpty || isBusy || _state == VoiceState.listening) return;
    final turn = ++_turn;
    await speaker.stop();
    transcript = question;
    reply = '';
    notice = null;
    await _answer(question, turn);
  }

  Future<void> _answer(String question, int turn) async {
    _set(VoiceState.thinking);
    AssistantReply parsed;
    try {
      final outcome = await _askAgent(question);
      if (outcome != null) {
        parsed = AssistantReply(
          answer: outcome.answer,
          category: outcome.isEmergency ? 'Emergency' : 'General Health',
          isEmergency: outcome.isEmergency,
          action: outcome.actions.isEmpty ? null : outcome.actions.join('; '),
          languageCode: outcome.languageCode,
        );
      } else {
        parsed = await api.chat(
          question: question,
          history: List.of(_history),
          languageCode: language.code,
        );
      }
    } on ApiException catch (e) {
      if (turn != _turn) return;
      if (EmergencyDetector.contains(question)) {
        // The server could not answer, but never stay silent about a possible emergency.
        parsed = const AssistantReply(
          answer: 'This may be an emergency. Please call 112 now or go to the nearest hospital.',
          category: 'Emergency',
          isEmergency: true,
        );
      } else {
        _set(
          VoiceState.failed,
          error: 'The assistant is unavailable right now. ${e.message}',
        );
        return;
      }
    }
    if (turn != _turn) return;

    // Safety net: never rely only on the model (the server applies it too).
    var answer = parsed.answer;
    var category = parsed.category;
    var emergency = parsed.isEmergency;
    if (EmergencyDetector.contains(question) || emergency) {
      emergency = true;
      category = 'Emergency';
      if (!answer.contains('112')) {
        answer += ' Please call 112 for emergency help.';
      }
    }

    _history
      ..add(ChatTurn('user', question))
      ..add(ChatTurn('assistant', answer));
    if (_history.length > maxHistoryTurns * 2) {
      _history.removeRange(0, _history.length - maxHistoryTurns * 2);
    }

    reply = answer;
    onInteraction(
      VoiceHealthInteraction(
        userQuestion: question,
        spokenAnswer: answer,
        timestamp: _clock(),
        category: category,
        isEmergencyWarning: emergency,
        actionSuggestion: parsed.action,
      ),
    );

    if (!autoSpeakReplies) {
      _set(VoiceState.idle);
      onFinished?.call();
      return;
    }
    final code = speechLanguageCode(parsed.languageCode, language);
    _set(VoiceState.speaking);
    final spoke = await speaker.speak(answer, code, () {
      if (turn == _turn && _state == VoiceState.speaking) {
        _set(VoiceState.idle);
        onFinished?.call();
      }
    });
    if (!spoke && turn == _turn) {
      notice = 'No voice for this language is installed on this device, so the answer is shown as text only.';
      _set(VoiceState.idle);
    }
  }

  /// The tool-calling assistant, or null to use plain answering (no agent, or a server without
  /// `/ai/agent` yet).
  Future<AgentOutcome?> _askAgent(String question) async {
    final agent = this.agent;
    if (agent == null) return null;
    try {
      return await agent.ask(
        question: question,
        history: List.of(_history),
        languageCode: language.code,
        now: _clock(),
        userName: userName?.call() ?? '',
      );
    } on ApiException catch (e) {
      if (e.statusCode == 404) return null;
      rethrow;
    }
  }

  Future<void> stopSpeaking() async {
    await speaker.stop();
    if (_state == VoiceState.speaking) _set(VoiceState.idle);
  }

  /// Aborts whatever is in progress and returns to idle.
  Future<void> cancel() async {
    _turn++;
    _ticker?.cancel();
    _ticker = null;
    await recorder.stop();
    await speaker.stop();
    _set(VoiceState.idle);
  }

  void clearConversation() {
    _history.clear();
    transcript = '';
    reply = '';
    notice = null;
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _turn++;
    _ticker?.cancel();
    unawaited(recorder.stop());
    unawaited(speaker.dispose());
    super.dispose();
  }
}
