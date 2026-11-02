import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:mediroutine/features/schemes/schemes_sheet.dart';
import 'package:mediroutine/store/app_store.dart';

void main() {
  late AppStore store;
  final opened = <Uri>[];
  Future<void> setup(WidgetTester t) async {
    SharedPreferences.setMockInitialValues({});
    store = AppStore(await SharedPreferences.getInstance())..load();
    opened.clear();
    t.view.physicalSize = const Size(390, 1600);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      ChangeNotifierProvider.value(
        value: store,
        child: MaterialApp(
          home: Scaffold(
            body: GovtSchemesSheet(
              launcher: (uri) async {
                opened.add(uri);
                return true;
              },
            ),
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
  }

  testWidgets('category filters and name/acronym/summary search compose', (
    t,
  ) async {
    await setup(t);
    expect(store.govtSchemes, hasLength(6));
    await t.tap(find.byKey(const Key('scheme-category-Generic Meds')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('scheme-PMBJP')), findsOneWidget);
    expect(find.byKey(const Key('scheme-hero')), findsNothing);
    await t.enterText(find.byKey(const Key('scheme-search')), 'no match');
    await t.pumpAndSettle();
    expect(find.text('No schemes match this search.'), findsOneWidget);
    await t.tap(find.byKey(const Key('scheme-category-All')));
    await t.enterText(find.byKey(const Key('scheme-search')), 'abha');
    await t.pumpAndSettle();
    expect(find.byKey(const Key('scheme-ABHA')), findsOneWidget);
    expect(find.byKey(const Key('scheme-hero')), findsNothing);
    await t.enterText(
      find.byKey(const Key('scheme-search')),
      'paperless sharing',
    );
    await t.pumpAndSettle();
    expect(find.byKey(const Key('scheme-ABHA')), findsOneWidget);
  });
  testWidgets(
    'checklist counts checked criteria without certifying eligibility',
    (t) async {
      await setup(t);
      await t.tap(find.byKey(const Key('scheme-ABHA')));
      await t.pumpAndSettle();
      final criterion = store.govtSchemes[2].eligibilityChecklist.first;
      await t.scrollUntilVisible(
        find.text('$criterion (medical review)'),
        300,
        scrollable: find
            .descendant(
              of: find.byType(SchemeDetailSheet),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await t.pumpAndSettle();
      await t.tap(find.text('$criterion (medical review)'));
      await t.pumpAndSettle();
      expect(
        find.text('1 / 3 checked — not an eligibility decision'),
        findsOneWidget,
      );
      expect(find.textContaining('Congratulations'), findsNothing);
    },
  );
}
