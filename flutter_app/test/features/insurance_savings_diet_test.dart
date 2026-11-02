import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:mediroutine/features/insurance/insurance_sheet.dart';
import 'package:mediroutine/features/savings/savings_sheet.dart';
import 'package:mediroutine/features/diet/diet_sheet.dart';
import 'package:mediroutine/store/app_store.dart';

void main() {
  late AppStore store;
  Future<void> setup(WidgetTester t, Widget screen, {bool dark = false}) async {
    SharedPreferences.setMockInitialValues({});
    store = AppStore(
      await SharedPreferences.getInstance(),
      clock: () => DateTime(2026, 11, 2),
    )..load();
    t.view.physicalSize = const Size(390, 1600);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      ChangeNotifierProvider.value(
        value: store,
        child: MaterialApp(
          theme: ThemeData(
            brightness: dark ? Brightness.dark : Brightness.light,
          ),
          home: Scaffold(body: screen),
        ),
      ),
    );
    await t.pumpAndSettle();
  }

  testWidgets(
    'policy form validates required fields then adds and displays reference e-card',
    (t) async {
      await setup(t, const InsuranceVaultSheet());
      await t.tap(find.text('Add Policy'));
      await t.pumpAndSettle();
      await t.tap(find.text('Save Policy'));
      await t.pumpAndSettle();
      expect(
        find.textContaining('Enter insurer, policy number'),
        findsOneWidget,
      );
      for (final pair in [
        ('insurer', 'Demo Insurer'),
        ('number', 'DEMO-123'),
        ('holder', 'Demo Person'),
      ]) {
        await t.enterText(find.byKey(Key('policy-${pair.$1}')), pair.$2);
      }
      await t.tap(find.text('Save Policy'));
      await t.pumpAndSettle();
      expect(store.insurancePolicies.first.policyNumber, 'DEMO-123');
      expect(find.text('DEMO-123'), findsOneWidget);
      await t.tap(find.text('Show Digital e-Card'));
      await t.pumpAndSettle();
      expect(find.text('Policy Reference'), findsOneWidget);
      expect(
        find.text('QR illustration only — not a scannable code'),
        findsOneWidget,
      );
      expect(find.byType(DropdownButton<String>), findsNothing);
    },
  );
  testWidgets('carousel selection and delete keep current details valid', (
    t,
  ) async {
    await setup(t, const InsuranceVaultSheet());
    final old = store.insurancePolicies[1];
    await t.drag(find.byType(PageView), const Offset(-380, 0));
    await t.pumpAndSettle();
    expect(find.text(old.tpaName), findsOneWidget);
    await t.scrollUntilVisible(
      find.text('Delete Policy from Vault'),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    await t.pumpAndSettle();
    await t.tap(find.text('Delete Policy from Vault'));
    await t.pumpAndSettle();
    await t.tap(find.text('Delete'));
    await t.pumpAndSettle();
    expect(store.insurancePolicies.any((p) => p.id == old.id), isFalse);
  });
  testWidgets('empty vault has an add action and no invalid detail access', (
    t,
  ) async {
    await setup(t, const InsuranceVaultSheet());
    for (final p in [...store.insurancePolicies]) {
      store.deleteInsurancePolicy(p.id);
    }
    await t.pumpAndSettle();
    expect(find.text('No Health Insurance Added Yet'), findsOneWidget);
    expect(find.text('Add First Policy'), findsOneWidget);
  });

  testWidgets('add policy uses app-styled fields and popup theme selection', (
    t,
  ) async {
    await setup(t, const AddPolicySheet());
    for (final field in t.widgetList<TextField>(find.byType(TextField))) {
      expect(field.decoration!.border, InputBorder.none);
      expect(field.decoration!.enabledBorder, InputBorder.none);
      expect(field.decoration!.labelText, isNull);
    }
    expect(find.byType(DropdownButton<String>), findsNothing);
    await t.scrollUntilVisible(
      find.text('Card Color Theme'),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    await t.pumpAndSettle();
    await t.tap(find.text('Sky Blue'));
    await t.pumpAndSettle();
    await t.tap(find.text('Emerald').last);
    await t.pumpAndSettle();
    expect(find.text('Emerald'), findsOneWidget);
  });

  testWidgets('TPA action hands the source number to the dialer launcher', (
    t,
  ) async {
    final opened = <Uri>[];
    await setup(
      t,
      InsuranceVaultSheet(
        launcher: (uri) async {
          opened.add(uri);
          return true;
        },
      ),
    );
    await t.tap(find.text('TPA call'));
    await t.pumpAndSettle();
    expect(opened.single.scheme, 'tel');
    expect(
      opened.single.path,
      store.insurancePolicies.first.cashlessHelpline.replaceAll(' ', ''),
    );
  });
  testWidgets(
    'savings search matches brand, generic and manufacturer; calculator responds',
    (t) async {
      await setup(t, const MedicineSavingsSheet());
      expect(find.text('₹24000 / year'), findsOneWidget);
      await t.drag(find.byKey(const Key('spend-slider')), const Offset(100, 0));
      await t.pumpAndSettle();
      expect(find.text('₹24000 / year'), findsNothing);
      await t.enterText(find.byKey(const Key('savings-search')), 'GSK');
      await t.pumpAndSettle();
      await t.scrollUntilVisible(
        find.text('Crocin 650 Advance'),
        250,
        scrollable: find.byType(Scrollable).first,
      );
      await t.pumpAndSettle();
      expect(find.text('Crocin 650 Advance'), findsOneWidget);
      expect(find.textContaining('Verified'), findsNothing);
    },
  );
  testWidgets(
    'diet selector changes source notes and hydration stops at 4000',
    (t) async {
      await setup(t, const DietPlanSheet());
      final before = store.vitals.map((v) => v.toJson()).toList();
      await t.tap(find.byKey(const Key('diet-condition-1')));
      await t.pumpAndSettle();
      expect(
        find.text('Low-Sodium BP source notes (medical review)'),
        findsOneWidget,
      );
      for (var i = 0; i < 15; i++) {
        await t.tap(find.text('250 mL'));
        await t.pump();
      }
      expect(find.text('4000 / 2500 mL'), findsOneWidget);
      expect(store.vitals.map((v) => v.toJson()).toList(), before);
    },
  );
  testWidgets('dark diet uses source labels without stock fields or tiles', (
    t,
  ) async {
    await setup(t, const DietPlanSheet(), dark: true);
    expect(find.textContaining('Source nutrition examples'), findsOneWidget);
    expect(find.byType(ListTile), findsNothing);
    expect(t.takeException(), isNull);
  });
}
