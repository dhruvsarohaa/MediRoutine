import 'dart:convert';
import 'dart:typed_data';

import 'api_client.dart';

/// One turn of the conversation sent as context (`ChatTurn`, VoiceAssistantModels.swift:61-65).
class ChatTurn {
  const ChatTurn(this.role, this.content);

  final String role; // 'user' | 'assistant'
  final String content;

  Map<String, String> toJson() => {'role': role, 'content': content};
}

/// Response of `POST /ai/chat` (Backend/ai.py `ChatResponse`).
class AssistantReply {
  const AssistantReply({
    required this.answer,
    required this.category,
    required this.isEmergency,
    this.action,
    this.languageCode,
  });

  final String answer;
  final String category;
  final bool isEmergency;
  final String? action;
  final String? languageCode;

  factory AssistantReply.fromJson(Map<String, dynamic> j) {
    final answer = (j['answer'] as String?)?.trim() ?? '';
    if (answer.isEmpty) {
      throw ApiException('The assistant returned an empty answer.');
    }
    final action = (j['action'] as String?)?.trim();
    return AssistantReply(
      answer: answer,
      category: (j['category'] as String?) ?? 'General Health',
      isEmergency: j['is_emergency'] as bool? ?? false,
      action: (action == null || action.isEmpty) ? null : action,
      languageCode: j['language_code'] as String?,
    );
  }
}

/// Client for the backend's AI proxy. The API keys stay on the server.
class AiApi {
  AiApi(this._client);

  final ApiClient _client;

  Future<AssistantReply> chat({
    required String question,
    required List<ChatTurn> history,
    required String languageCode,
  }) async {
    final json = await _client.postJson('/ai/chat', {
      'question': question,
      'history': [for (final t in history) t.toJson()],
      'language_code': languageCode,
    }, timeout: const Duration(seconds: 60));
    return AssistantReply.fromJson(json);
  }

  Future<String> transcribe(
    Uint8List audio, {
    String mimeType = 'audio/wav',
  }) async {
    final json = await _client.postJson('/ai/transcribe', {
      'audio_base64': base64Encode(audio),
      'mime_type': mimeType,
    }, timeout: const Duration(seconds: 90));
    final text = (json['text'] as String?)?.trim() ?? '';
    if (text.isEmpty) {
      throw ApiException('The assistant returned an empty transcript.');
    }
    return text;
  }
}
