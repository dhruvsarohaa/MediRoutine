import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mediroutine/core/api/api_client.dart';
import 'package:mediroutine/core/config/launch_options.dart';
import 'package:mediroutine/core/theme/ecg_heartbeat.dart';
import 'package:mediroutine/features/home/home_screen.dart';
import 'package:mediroutine/features/language/language_sheet.dart';
import 'package:mediroutine/main.dart';
import 'package:mediroutine/store/app_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late AppStore store;

  Future<void> pumpHome(WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    store = AppStore(
      await SharedPreferences.getInstance(),
      clock: () => DateTime(2026, 10, 27, 14, 7),
    )..load();
    tester.view.physicalSize = const Size(390 * 3, 2600 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MediRoutineApp(
        store: store,
        api: ApiClient(baseUrl: 'http://localhost:8000'),
        launch: const LaunchOptions(noSplash: true),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets(
    'header, strip, hero and tiles show the seeded state (01_home.jpg)',
    (tester) async {
      await pumpHome(tester);
      expect(find.byType(HomeScreen), findsOneWidget);
      expect(find.text('Good Afternoon,'), findsOneWidget);
      expect(find.text('Ayush'), findsWidgets);
      expect(find.text('LIVE'), findsOneWidget);
      expect(find.text('Stay healthy, stay happy!'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(const Key('home-bell-badge')),
          matching: find.text('3'),
        ),
        findsOneWidget,
      );
      expect(find.text('72'), findsOneWidget); // latest heart-rate vital
      expect(find.text('Sinus Rhythm'), findsOneWidget);
      // First medicine that is low or expiring: Paracetamol (expires in 7 days)
      expect(find.text('Paracetamol: Expires in 7 days!'), findsOneWidget);
      expect(find.byKey(const Key('home-next-card')), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(const Key('home-next-card')),
          matching: find.text('Vitamin D3 1000 IU'),
        ),
        findsOneWidget,
      );
      expect(find.text('NEXT MEDICINE'), findsOneWidget);
      // Calm card: a countdown ring around the pill (no fast beam or breathing halo).
      expect(find.byKey(const Key('home-countdown-ring')), findsOneWidget);
      expect(find.text('• Ayush'), findsOneWidget);
      for (final t in [
        'Govt Schemes',
        'Ayushman & More',
        'Med Vault',
        '4 Records',
        'Family Sync',
        '4 Profiles',
        'Insurance',
        '3 Policies',
        'Save on Meds',
        'Price examples',
        'Diet Plan',
        'Meal examples',
      ]) {
        expect(find.text(t), findsOneWidget, reason: t);
      }
      expect(find.text('1 of 4 completed'), findsOneWidget);
      expect(find.text('All (4)'), findsOneWidget);
      expect(find.text('Pending (3)'), findsOneWidget);
      expect(find.text('Taken (1)'), findsOneWidget);
      expect(find.text('Ask Voice'), findsOneWidget);
    },
  );

  testWidgets('filters narrow the list; empty filter message', (tester) async {
    await pumpHome(tester);
    await tester.tap(find.byKey(const Key('filter-taken')));
    await tester.pumpAndSettle();
    expect(find.text('Paracetamol 500 mg'), findsOneWidget);
    expect(find.text('Atorvastatin 10 mg'), findsNothing);

    await tester.tap(find.byKey(const Key('filter-pending')));
    await tester.pumpAndSettle();
    expect(find.text('Paracetamol 500 mg'), findsNothing);
    expect(find.text('Atorvastatin 10 mg'), findsOneWidget);
  });

  testWidgets(
    'Take Now marks the next dose, confirms, and moves to the next one',
    (tester) async {
      await pumpHome(tester);
      await tester.tap(find.byKey(const Key('home-take-now')));
      await tester.pumpAndSettle();
      expect(find.text('Dose Confirmed'), findsOneWidget);
      expect(
        find.text('Vitamin D3 1000 IU marked as successfully taken.'),
        findsOneWidget,
      );
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      expect(store.todaySchedule[1].isTaken, isTrue);
      expect(
        find.descendant(
          of: find.byKey(const Key('home-next-card')),
          matching: find.text('Atorvastatin 10 mg'),
        ),
        findsOneWidget,
      );
      expect(find.text('2 of 4 completed'), findsOneWidget);
    },
  );

  testWidgets('all taken shows the celebration card', (tester) async {
    await pumpHome(tester);
    store.markAllDosesTaken();
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('home-next-card')), findsNothing);
    expect(find.text('All Doses Completed!'), findsOneWidget);
  });

  testWidgets(
    '+30 Refill renews Paracetamol; the strip moves to Metformin (low stock)',
    (tester) async {
      await pumpHome(tester);
      await tester.tap(find.byKey(const Key('home-alert-refill')));
      await tester.pumpAndSettle();
      expect(store.medicines[0].stockCount, 54);
      expect(find.text('Metformin: 4 pills left'), findsOneWidget);
    },
  );

  testWidgets(
    'navigation: View All, Med Vault, Family, avatar; language pill opens the sheet',
    (tester) async {
      await pumpHome(tester);
      await tester.tap(find.byKey(const Key('home-view-all')));
      await tester.pumpAndSettle();
      expect(store.selectedTab, 1);

      store.selectedTab = 0;
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('tile-vault')));
      await tester.pumpAndSettle();
      expect(store.selectedTab, 3);

      store.selectedTab = 0;
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('tile-family')));
      await tester.pumpAndSettle();
      expect(store.selectedTab, 5);

      store.selectedTab = 0;
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('home-avatar')));
      await tester.pumpAndSettle();
      expect(store.selectedTab, 6);

      store.selectedTab = 0;
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('home-language')));
      await tester.pumpAndSettle();
      expect(find.byType(LanguageSheet), findsOneWidget);
    },
  );

  testWidgets('Ask Voice opens the voice assistant', (tester) async {
    await pumpHome(tester);
    await tester.tap(find.byKey(const Key('home-ask-voice')));
    await tester.pumpAndSettle();
    expect(find.text('Ask by Voice'), findsOneWidget);
    expect(find.text('MediRoutine Voice AI'), findsOneWidget);
  });

  testWidgets('Home SOS entry opens Emergency Help', (tester) async {
    await pumpHome(tester);
    await tester.tap(find.byKey(const Key('home-sos')));
    await tester.pumpAndSettle();
    expect(find.text('Emergency Help'), findsOneWidget);
    expect(find.byKey(const Key('sos-start')), findsOneWidget);
  });

  testWidgets('all S10 Home tiles open their real sheets', (tester) async {
    await pumpHome(tester);
    for (final item in [
      ('tile-govt', 'Govt Schemes'),
      ('tile-insurance', 'Health Insurance'),
      ('tile-savings', 'Save Money on Meds'),
      ('tile-diet', 'Diet Plan'),
    ]) {
      await tester.tap(find.byKey(Key(item.$1)));
      await tester.pumpAndSettle();
      expect(find.text(item.$2), findsWidgets);
      await tester.tap(find.text('Close').last);
      await tester.pumpAndSettle();
    }
  });

  test(
    'ECG wave keeps the Swift R-peak and baseline (AppTheme.swift:272-295)',
    () {
      expect(EcgHeartbeat.cardiacDeflection(0.37), closeTo(0.96, 0.06));
      expect(EcgHeartbeat.cardiacDeflection(0.0).abs(), lessThan(0.02));
      expect(
        EcgHeartbeat.cardiacDeflection(1.37),
        closeTo(EcgHeartbeat.cardiacDeflection(0.37), 1e-9),
      );
    },
  );
}
