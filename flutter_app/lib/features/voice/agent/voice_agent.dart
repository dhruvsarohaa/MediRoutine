import 'dart:convert';

import '../../../core/api/ai_api.dart';
import 'agent_tools.dart';

/// What one question produced.
class AgentOutcome {
  const AgentOutcome({
    required this.answer,
    required this.actions,
    this.isEmergency = false,
    this.languageCode,
  });

  final String answer;

  /// What was done or declined, for the voice history ("Marked Vitamin D3 as taken").
  final List<String> actions;
  final bool isEmergency;
  final String? languageCode;
}

/// The tool-calling loop: ask the backend, run the actions it asks for (confirming changes with the
/// user), send the results back, until it answers. At most [maxRounds] calls per question.
class VoiceAgent {
  VoiceAgent({
    required this.api,
    required this.tools,
    required this.confirm,
    this.maxRounds = 5,
  });

  final AiApi api;
  final AgentTools tools;

  /// Shows the question ("Mark Paracetamol as taken?") and returns the user's answer.
  final Future<bool> Function(String question) confirm;
  final int maxRounds;

  Future<AgentOutcome> ask({
    required String question,
    required List<ChatTurn> history,
    required String languageCode,
    required DateTime now,
    required String userName,
  }) async {
    final messages = <Map<String, dynamic>>[
      for (final t in history) {'role': t.role, 'content': t.content},
      {'role': 'user', 'content': question},
    ];
    final actions = <String>[];
    tools.openedScreen = false;
    for (var round = 0; round < maxRounds; round++) {
      final step = await api.agentStep(
        messages: messages,
        languageCode: languageCode,
        now: now,
        userName: userName,
        // Read again each round: a confirmed change (a dose marked as taken) shows up at once.
        snapshot: tools.snapshot(),
      );
      if (step.answer != null) {
        return AgentOutcome(
          answer: step.answer!,
          actions: actions,
          isEmergency: step.isEmergency,
          languageCode: step.languageCode,
        );
      }
      messages.add(step.assistantMessage!);
      for (final call in step.toolCalls) {
        Object? result;
        if (tools.needsConfirmation(call.name)) {
          final ask = tools.confirmation(call.name, call.arguments);
          if (ask == null) {
            result = tools.run(
              call.name,
              call.arguments,
            ); // reports the problem
          } else if (await confirm(ask)) {
            result = tools.run(call.name, call.arguments);
            actions.add(ask.replaceFirst(RegExp(r'\?$'), ' (done)'));
          } else {
            result = {'status': 'cancelled by the user'};
            actions.add(ask.replaceFirst(RegExp(r'\?$'), ' (cancelled)'));
          }
        } else {
          result = tools.run(call.name, call.arguments);
        }
        messages.add({
          'role': 'tool',
          'tool_call_id': call.id,
          'content': jsonEncode(result),
        });
      }
    }
    return AgentOutcome(
      answer: actions.isEmpty
          ? 'Sorry, I could not finish that. Please try asking in a simpler way.'
          : 'Done: ${actions.join('; ')}.',
      actions: actions,
      languageCode: languageCode,
    );
  }
}
