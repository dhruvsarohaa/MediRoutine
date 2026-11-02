import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:mediroutine/features/family/family_screen.dart';
import 'package:mediroutine/store/app_store.dart';

void main() {
  late AppStore store;
  final launched = <Uri>[];
  Future<void> setup(WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    store = AppStore(await SharedPreferences.getInstance())..load();
    launched.clear();
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: store,
        child: MaterialApp(
          home: Scaffold(
            body: FamilyScreen(
              launcher: (uri) async {
                launched.add(uri);
                return true;
              },
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('add, edit and delete a family member', (tester) async {
    await setup(tester);
    await tester.tap(find.text('Add'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, 'Full Name'),
      'Test Member',
    );
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(store.familyMembers.last.name, 'Test Member');
    await tester.scrollUntilVisible(find.text('Test Member (Mother)'), 300);
    await tester.tap(find.text('Test Member (Mother)'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Edit Profile'), 200);
    await tester.tap(find.text('Edit Profile'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, 'Full Name'),
      'Edited',
    );
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(store.familyMembers.last.name, 'Edited');
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Edited (Mother)'), 300);
    await tester.longPress(find.text('Edited (Mother)'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Remove'));
    await tester.pumpAndSettle();
    expect(store.familyMembers.any((m) => m.name == 'Edited'), isFalse);
  });
  testWidgets('profile launches call and SMS using the member number', (
    tester,
  ) async {
    await setup(tester);
    final m = store.familyMembers.first;
    await tester.tap(find.text(m.displayNameWithRelation));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Call'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Message'));
    await tester.pumpAndSettle();
    expect(launched.map((u) => u.scheme), ['tel', 'sms']);
    expect(launched.first.path, m.phoneNumber.replaceAll(' ', ''));
  });
  testWidgets('OTP demo accepts input and relation, share mode is static', (
    tester,
  ) async {
    await setup(tester);
    await tester.tap(find.text('OTP Link'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('otp-digit-0')), '1');
    await tester.tap(find.text('Mother').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Father').last);
    await tester.pumpAndSettle();
    expect(find.text('Father'), findsOneWidget);
    await tester.tap(find.text('Verify & Pair Device'));
    await tester.pump();
    expect(find.text('Demo only: no device was paired.'), findsOneWidget);
    await tester.tap(find.text('Share My OTP'));
    await tester.pumpAndSettle();
    expect(find.text('841-209'), findsOneWidget);
  });
  testWidgets('invalid member inputs show errors and keep the sheet open', (
    tester,
  ) async {
    await setup(tester);
    await tester.tap(find.text('Add'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('member-age')), 'abc');
    await tester.enterText(find.byKey(const Key('member-phone')), 'bad');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text('Enter a name'), findsOneWidget);
    expect(find.text('Enter an age from 0 to 120'), findsOneWidget);
    expect(find.text('Enter a valid phone number'), findsOneWidget);
    expect(find.text('Add Family Member'), findsOneWidget);
  });
  testWidgets('family summary avoids asserting live health synchronization', (
    tester,
  ) async {
    await setup(tester);
    await tester.scrollUntilVisible(find.text('Saved on this device'), 300);
    expect(find.text('Saved on this device'), findsOneWidget);
  });

  void expectPlainInputs(WidgetTester tester) {
    for (final field in tester.widgetList<TextField>(find.byType(TextField))) {
      expect(field.decoration!.border, InputBorder.none);
      expect(field.decoration!.enabledBorder, InputBorder.none);
      expect(field.decoration!.focusedBorder, InputBorder.none);
      expect(field.decoration!.labelText, isNull);
      expect(field.decoration!.isDense, isTrue);
      expect(field.decoration!.contentPadding, EdgeInsets.zero);
    }
    expect(find.byType(DropdownButton<String>), findsNothing);
  }

  testWidgets('Add and Edit use borderless fields and popup pickers', (
    tester,
  ) async {
    await setup(tester);
    await tester.tap(find.text('Add'));
    await tester.pumpAndSettle();
    expectPlainInputs(tester);
    await tester.tap(find.text('Mother'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Father').last);
    await tester.pumpAndSettle();
    expect(find.text('Father'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.text(store.familyMembers.first.displayNameWithRelation),
    );
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Edit Profile'), 200);
    await tester.tap(find.text('Edit Profile'));
    await tester.pumpAndSettle();
    expectPlainInputs(tester);
  });

  testWidgets('OTP uses borderless fields and popup relationship picker', (
    tester,
  ) async {
    await setup(tester);
    await tester.tap(find.text('OTP Link'));
    await tester.pumpAndSettle();
    expectPlainInputs(tester);
    expect(find.text('FAMILY MEMBER NAME'), findsOneWidget);
    expect(find.text('RELATIONSHIP'), findsOneWidget);
  });
}
