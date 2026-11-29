import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mediroutine/core/api/ai_api.dart';
import 'package:mediroutine/core/api/api_client.dart';
import 'package:mediroutine/features/voice/agent/agent_tools.dart';
import 'package:mediroutine/features/voice/agent/voice_agent.dart';
import 'package:mediroutine/store/app_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A scripted backend: each POST /ai/agent returns the next reply and records what the app sent.
class ScriptedBackend {
  ScriptedBackend(this.replies);
  final List<Map<String, dynamic>> replies;
  final sent = <Map<String, dynamic>>[];

  AiApi get api => AiApi(
    ApiClient(
      baseUrl: 'http://test',
      client: MockClient((req) async {
        expect(req.url.path, '/ai/agent');
        sent.add(jsonDecode(req.body) as Map<String, dynamic>);
        return http.Response(
          jsonEncode(replies.removeAt(0)),
          200,
          headers: {'content-type': 'application/json'},
        );
      }),
    ),
  );
}

Map<String, dynamic> calls(List<(String, Map<String, dynamic>)> c) => {
  'tool_calls': [
    for (final (i, call) in c.indexed)
      {'id': 'c$i', 'name': call.$1, 'arguments': call.$2},
  ],
  'assistant_message': {
    'role': 'assistant',
    'content': null,
    'tool_calls': [
      for (final (i, call) in c.indexed)
        {
          'id': 'c$i',
          'type': 'function',
          'function': {'name': call.$1, 'arguments': jsonEncode(call.$2)},
        },
    ],
  },
};

Map<String, dynamic> answer(String text) => {'answer': text};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late AppStore store;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    store = AppStore(
      await SharedPreferences.getInstance(),
      clock: () => DateTime(2026, 10, 27, 14, 7),
    )..load();
  });

  Future<AgentOutcome> ask(
    ScriptedBackend backend, {
    bool confirmWith = true,
    List<String>? asked,
  }) =>
      VoiceAgent(
        api: backend.api,
        tools: AgentTools(store),
        confirm: (q) async {
          asked?.add(q);
          return confirmWith;
        },
      ).ask(
        question: 'question',
        history: const [],
        languageCode: 'en-IN',
        now: store.now,
        userName: 'Ayush',
      );

  test('sends a fresh snapshot of today and the medicines each round', () async {
    final dose = store.todaySchedule.firstWhere((d) => !d.isTaken);
    final backend = ScriptedBackend([
      calls([
        ('mark_dose', {'dose_id': dose.id, 'taken': true}),
      ]),
      answer('Done.'),
    ]);
    await ask(backend);

    Map<dynamic, dynamic> doseIn(Map<String, dynamic> sent) =>
        ((sent['snapshot'] as Map)['today_schedule'] as List)
            .cast<Map<dynamic, dynamic>>()
            .firstWhere((d) => d['id'] == dose.id);
    expect(doseIn(backend.sent[0])['taken'], isFalse);
    expect(doseIn(backend.sent[1])['taken'], isTrue); // after the confirmed change
    expect(
      (backend.sent[0]['snapshot'] as Map)['medicines'],
      hasLength(store.medicines.length),
    );
  });

  test('reads, asks to confirm a change, runs it and answers', () async {
    final dose = store.todaySchedule.firstWhere((d) => !d.isTaken);
    final backend = ScriptedBackend([
      calls([('get_today_schedule', {})]),
      calls([
        ('mark_dose', {'dose_id': dose.id, 'taken': true}),
      ]),
      answer('Marked as taken.'),
    ]);
    final asked = <String>[];
    final out = await ask(backend, asked: asked);

    expect(out.answer, 'Marked as taken.');
    expect(
      store.todaySchedule.firstWhere((d) => d.id == dose.id).isTaken,
      isTrue,
    );
    expect(asked.single, contains(dose.medicineName));
    expect(out.actions.single, endsWith('(done)'));
    // the schedule went back to the model as a tool result, with the right call id
    final toolMsg = (backend.sent[1]['messages'] as List).last as Map;
    expect(toolMsg['role'], 'tool');
    expect(toolMsg['tool_call_id'], 'c0');
    expect(toolMsg['content'], contains(dose.id));
    expect(backend.sent.first['user_name'], 'Ayush');
  });

  test('saying no changes nothing and tells the model', () async {
    final dose = store.todaySchedule.firstWhere((d) => !d.isTaken);
    final backend = ScriptedBackend([
      calls([
        ('mark_dose', {'dose_id': dose.id, 'taken': true}),
      ]),
      answer('Okay, I left it.'),
    ]);
    final out = await ask(backend, confirmWith: false);
    expect(
      store.todaySchedule.firstWhere((d) => d.id == dose.id).isTaken,
      isFalse,
    );
    expect(out.actions.single, endsWith('(cancelled)'));
    final toolMsg = (backend.sent[1]['messages'] as List).last as Map;
    expect(toolMsg['content'], contains('cancelled'));
  });

  test(
    'an invalid change is reported to the model without asking the user',
    () async {
      final backend = ScriptedBackend([
        calls([
          (
            'add_medicine',
            {'name': 'Zinc', 'dosage': '50 mg'},
          ), // no form/time/...
        ]),
        answer('What time should I set?'),
      ]);
      final asked = <String>[];
      final before = store.medicines.length;
      final out = await ask(backend, asked: asked);
      expect(asked, isEmpty);
      expect(store.medicines.length, before);
      expect(out.answer, 'What time should I set?');
      final toolMsg = (backend.sent[1]['messages'] as List).last as Map;
      expect(toolMsg['content'], contains('ask the user'));
    },
  );

  test(
    'add a medicine exactly as said, refill, add family, open a screen',
    () async {
      final med = store.medicines.first;
      final stock = med.stockCount;
      final backend = ScriptedBackend([
        calls([
          (
            'add_medicine',
            {
              'name': 'Zinc',
              'dosage': '50 mg',
              'form': 'tablet',
              'quantity': 1,
              'timing': 'After food',
              'time': '20:30',
              'member_name': 'Ayush',
            },
          ),
          ('refill_medicine', {'medicine_id': med.id, 'amount': 10}),
          (
            'add_family_member',
            {
              'name': 'Asha',
              'relation': 'Mother',
              'age': 60,
              'condition': 'BP',
            },
          ),
          ('open_screen', {'screen': 'schedule'}),
        ]),
        answer('All done.'),
      ]);
      final tools = AgentTools(store);
      final out =
          await VoiceAgent(
            api: backend.api,
            tools: tools,
            confirm: (_) async => true,
          ).ask(
            question: 'q',
            history: const [],
            languageCode: 'en-IN',
            now: store.now,
            userName: 'Ayush',
          );
      final zinc = store.medicines.firstWhere((m) => m.name == 'Zinc');
      expect(zinc.dosage, '50 mg');
      final dose = store.todaySchedule.firstWhere(
        (d) => d.medicineId == zinc.id,
      );
      expect(dose.scheduledTime.hour, 20);
      expect(dose.scheduledTime.minute, 30);
      expect(med.stockCount, stock + 10);
      expect(store.familyMembers.any((m) => m.name == 'Asha'), isTrue);
      expect(store.selectedTab, 1);
      expect(tools.openedScreen, isTrue);
      expect(out.actions, hasLength(3)); // open_screen needs no confirmation
    },
  );

  test('read tools return the data the model needs', () {
    final tools = AgentTools(store);
    final schedule = tools.run('get_today_schedule', {}) as List;
    expect(schedule, hasLength(store.todaySchedule.length));
    expect(
      (schedule.first as Map).keys,
      containsAll(['id', 'time', 'medicine', 'taken']),
    );
    final meds = tools.run('get_medicines', {}) as List;
    expect((meds.first as Map)['pills_left'], store.medicines.first.stockCount);
    expect(tools.run('get_vitals', {}), isNotEmpty);
    expect(tools.run('get_family_members', {}), isNotEmpty);
    expect(tools.run('get_documents', {}), isNotEmpty);
    expect((tools.run('get_doctor_summary', {}) as Map)['summary'], isNotEmpty);
    expect(tools.run('delete_everything', {}), {
      'error': 'unknown action delete_everything',
    });
  });

  test('stops after the round limit', () async {
    final backend = ScriptedBackend([
      for (var i = 0; i < 5; i++) calls([('get_medicines', {})]),
    ]);
    final out = await ask(backend);
    expect(backend.sent, hasLength(5));
    expect(out.answer, contains('could not finish'));
  });

  test('an emergency answer from the server is passed through', () async {
    final backend = ScriptedBackend([
      {'answer': 'Please call 112 now.', 'is_emergency': true},
    ]);
    final out = await ask(backend);
    expect(out.isEmergency, isTrue);
  });
}
