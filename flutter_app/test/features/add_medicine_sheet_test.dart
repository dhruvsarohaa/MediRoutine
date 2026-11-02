import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mediroutine/features/schedule/schedule_screen.dart';
import 'package:mediroutine/models/medicine.dart';
import 'package:mediroutine/store/app_store.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late AppStore store;

  Future<void> openSheet(WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    store = AppStore(
      await SharedPreferences.getInstance(),
      clock: () => DateTime(2026, 10, 27, 14, 7),
    )..load();
    tester.view.physicalSize = const Size(390 * 3, 1800 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: store,
        child: const MaterialApp(home: ScheduleScreen()),
      ),
    );
    await tester.ensureVisible(find.byKey(const Key('schedule-add-medicine')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('schedule-add-medicine')));
    await tester.pumpAndSettle();
  }

  Future<void> tapVisible(WidgetTester tester, Finder f) async {
    await tester.ensureVisible(f);
    await tester.pumpAndSettle();
    await tester.tap(f);
    await tester.pumpAndSettle();
  }

  testWidgets('opens with the iOS defaults', (tester) async {
    await openSheet(tester);
    expect(find.text('Add Medicine'), findsOneWidget);
    expect(find.text('Cancel'), findsOneWidget);
    expect(find.text('Quick & Easy Medicine Setup'), findsOneWidget);
    expect(find.text('500 mg'), findsOneWidget);
    expect(find.text('1 tablet'), findsOneWidget);
    expect(find.text('After food'), findsOneWidget);
    expect(find.text('Daily'), findsOneWidget);
    expect(find.text('2:07 PM'), findsOneWidget);
    for (final m in ['Rohan', 'Sunita', 'Ayush', 'Aarav']) {
      expect(find.byKey(Key('assign-$m')), findsOneWidget);
    }
  });

  testWidgets(
    'Save is disabled until a name is entered (spaces do not count)',
    (tester) async {
      await openSheet(tester);
      final before = store.medicines.length;

      await tapVisible(tester, find.byKey(const Key('add-med-save')));
      expect(store.medicines.length, before);

      await tester.enterText(find.byKey(const Key('add-med-name')), '   ');
      await tapVisible(tester, find.byKey(const Key('add-med-save')));
      expect(store.medicines.length, before);
    },
  );

  testWidgets('stepper is limited to 1...10 and follows the form', (
    tester,
  ) async {
    await openSheet(tester);
    await tapVisible(tester, find.byKey(const Key('stepper-minus')));
    expect(find.text('1 tablet'), findsOneWidget);
    for (var i = 0; i < 12; i++) {
      await tester.tap(find.byKey(const Key('stepper-plus')));
    }
    await tester.pump();
    expect(find.text('10 tablet'), findsOneWidget);

    await tapVisible(tester, find.byKey(const Key('form-capsule')));
    expect(find.text('10 capsule'), findsOneWidget);
  });

  testWidgets(
    'full flow: chip, dosage, form, timing, member -> new dose on Schedule',
    (tester) async {
      await openSheet(tester);

      await tapVisible(tester, find.byKey(const Key('popular-Cetirizine')));
      await tapVisible(tester, find.byKey(const Key('add-med-dosage')));
      await tester.tap(find.text('10 mg').last);
      await tester.pumpAndSettle();
      await tapVisible(tester, find.byKey(const Key('stepper-plus')));
      await tapVisible(tester, find.byKey(const Key('form-drops')));
      await tapVisible(tester, find.byKey(const Key('add-med-timing')));
      await tester.tap(find.text('Before sleep').last);
      await tester.pumpAndSettle();
      await tapVisible(tester, find.byKey(const Key('assign-Sunita')));

      await tapVisible(tester, find.byKey(const Key('add-med-save')));

      final med = store.medicines.last;
      expect(
        (
          med.name,
          med.dosage,
          med.form,
          med.quantityPerDose,
          med.timing,
          med.assignedMemberName,
        ),
        (
          'Cetirizine',
          '10 mg',
          MedicineForm.drops,
          2,
          MealTiming.beforeSleep,
          'Sunita',
        ),
      );
      expect(find.text('Add Medicine'), findsNothing, reason: 'sheet closed');
      expect(find.text('Cetirizine 10 mg'), findsOneWidget);
      expect(find.text('5 scheduled'), findsOneWidget);
    },
  );

  testWidgets('Cancel closes without saving', (tester) async {
    await openSheet(tester);
    final before = store.medicines.length;
    await tester.enterText(find.byKey(const Key('add-med-name')), 'Ibuprofen');
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(store.medicines.length, before);
    expect(find.text('Quick & Easy Medicine Setup'), findsNothing);
  });
}
