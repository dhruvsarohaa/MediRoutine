import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mediroutine/features/schedule/schedule_screen.dart';
import 'package:mediroutine/store/app_store.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/fake_reminder_service.dart';

void main() {
  late AppStore store;

  Future<void> pumpSchedule(
    WidgetTester tester, {
    FakeReminderService? reminders,
  }) async {
    SharedPreferences.setMockInitialValues({});
    store = AppStore(
      await SharedPreferences.getInstance(),
      clock: () => DateTime(2026, 10, 27, 14, 7),
    )..load();
    if (reminders != null) await store.attachReminders(reminders);
    tester.view.physicalSize = const Size(390 * 3, 1600 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: store,
        child: const MaterialApp(home: ScheduleScreen()),
      ),
    );
  }

  testWidgets('shows the seeded doses like the iOS screenshot', (tester) async {
    await pumpSchedule(tester);

    expect(find.text('Medicine Schedule'), findsOneWidget);
    expect(find.text('Tue, 27 Oct 2026'), findsOneWidget);
    expect(find.text('4 scheduled'), findsOneWidget);
    for (final name in [
      'Paracetamol 500 mg',
      'Vitamin D3 1000 IU',
      'Atorvastatin 10 mg',
      'Metformin 500 mg',
    ]) {
      expect(find.text(name), findsOneWidget);
    }
    expect(find.textContaining('· Rohan'), findsOneWidget);
    // Paracetamol (expires in 7 days) and Metformin (stock 4) carry the alert dot.
    expect(find.byKey(const Key('dose-alert-dot')), findsNWidgets(2));
  });

  testWidgets('member filter and search narrow the list; empty state shows', (
    tester,
  ) async {
    await pumpSchedule(tester);

    await tester.tap(find.byKey(const Key('member-chip-Rohan')));
    await tester.pump();
    expect(find.text('1 scheduled'), findsOneWidget);
    expect(find.text('Metformin 500 mg'), findsOneWidget);

    await tester.tap(find.byKey(const Key('member-chip-All')));
    await tester.enterText(find.byKey(const Key('schedule-search')), 'capsule');
    await tester.pump();
    expect(find.text('1 scheduled'), findsOneWidget);
    expect(find.text('Vitamin D3 1000 IU'), findsOneWidget);

    await tester.enterText(find.byKey(const Key('schedule-search')), 'zzz');
    await tester.pump();
    expect(find.text('No medications match your filter.'), findsOneWidget);
  });

  testWidgets('day chips only change the header (as iOS: Mon = today+0)', (
    tester,
  ) async {
    await pumpSchedule(tester);
    await tester.tap(find.byKey(const Key('day-chip-Wed')));
    await tester.pump();
    expect(find.text('Thu, 29 Oct 2026'), findsOneWidget);
    expect(find.text('4 scheduled'), findsOneWidget);
  });

  testWidgets('Test Push forwards a safe reminder to the platform service', (
    tester,
  ) async {
    final reminders = FakeReminderService();
    await pumpSchedule(tester, reminders: reminders);
    await tester.tap(find.text('Test Push'));
    await tester.pumpAndSettle();
    expect(reminders.tests, hasLength(1));
    expect(reminders.tests.single.body, contains('This is a test reminder.'));
  });

  testWidgets(
    'tapping the check toggles the dose and Take All marks everything',
    (tester) async {
      await pumpSchedule(tester);
      final vitD = store.todaySchedule[1];

      await tester.tap(find.byKey(Key('toggle-${vitD.id}')));
      await tester.pump();
      expect(vitD.isTaken, isTrue);

      await tester.tap(find.text('Take All'));
      await tester.pump();
      expect(store.todaySchedule.every((d) => d.isTaken), isTrue);
    },
  );
}
