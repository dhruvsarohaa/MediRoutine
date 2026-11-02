@Tags(['golden'])
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mediroutine/core/theme/app_theme.dart';
import 'package:mediroutine/features/schedule/add_medicine_sheet.dart';
import 'package:mediroutine/features/schedule/schedule_screen.dart';
import 'package:mediroutine/store/app_store.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// High-resolution renders for side-by-side comparison with `migration/screenshots/ios/`.
/// Uses the real bundled fonts (Nunito + Material icons) instead of the test font.
///
/// Regenerate:  flutter test --tags golden --run-skipped --update-goldens test/golden
Future<void> loadAppFonts() async {
  final manifest = jsonDecode(await rootBundle.loadString('FontManifest.json')) as List;
  for (final family in manifest.cast<Map<String, dynamic>>()) {
    final loader = FontLoader(family['family'] as String);
    for (final font in (family['fonts'] as List).cast<Map<String, dynamic>>()) {
      loader.addFont(rootBundle.load(font['asset'] as String));
    }
    await loader.load();
  }
  // The app uses the platform 'monospace' family for times (SF Mono on iOS). The test engine has
  // none, so borrow the local OS monospace font for these renders only (not bundled, not committed).
  for (final path in ['C:/Windows/Fonts/consola.ttf', '/System/Library/Fonts/SFNSMono.ttf', '/usr/share/fonts/truetype/dejavu/DejaVuSansMono.ttf']) {
    final file = File(path);
    if (file.existsSync()) {
      await (FontLoader('monospace')..addFont(Future.value(ByteData.sublistView(file.readAsBytesSync())))).load();
      break;
    }
  }
}

void main() {
  late AppStore store;

  setUpAll(loadAppFonts);

  Future<void> pumpApp(WidgetTester tester, Widget home) async {
    SharedPreferences.setMockInitialValues({});
    store = AppStore(await SharedPreferences.getInstance(), clock: () => DateTime(2026, 10, 27, 14, 7))..load();
    tester.view.physicalSize = const Size(390 * 2, 844 * 2);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ChangeNotifierProvider.value(
      value: store,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          fontFamily: AppFonts.rounded,
          colorScheme: ColorScheme.fromSeed(seedColor: AppColors.primaryRed),
          scaffoldBackgroundColor: AppColors.screenBackgroundLight,
        ),
        home: home,
      ),
    ));
    await tester.pumpAndSettle();
  }

  testWidgets('S1 Schedule (compare 04_schedule.jpg)', (tester) async {
    await pumpApp(tester, const ScheduleScreen());
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('renders/s1_schedule.png'));
  });

  testWidgets('S2 Add Medicine (compare 10_add_medicine.jpg)', (tester) async {
    await pumpApp(tester, const Scaffold(body: SizedBox.expand()));
    showAddMedicineSheet(tester.element(find.byType(Scaffold)));
    await tester.pumpAndSettle();
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('renders/s2_add_medicine.png'));
  });
}
