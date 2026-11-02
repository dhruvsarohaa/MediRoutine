import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:mediroutine/core/platform/reminders.dart';
import 'package:mediroutine/core/sync/sync_service.dart';
import 'package:mediroutine/models/medicine.dart';
import 'package:mediroutine/store/app_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/fake_sync.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeCloud cloud;
  late AppStore a;
  late AppStore b;
  late FakeSyncService syncA;
  late FakeSyncService syncB;
  late NoopReminderService remindersB;
  final clock = DateTime(2026, 10, 27, 14, 7);

  Future<AppStore> phone(FakeSyncService sync, NoopReminderService r) async {
    SharedPreferences.setMockInitialValues({});
    final store = AppStore(
      await SharedPreferences.getInstance(),
      clock: () => clock,
      random: Random(1),
    )..load();
    await store.attachReminders(r);
    await store.attachSync(sync);
    return store;
  }

  setUp(() async {
    cloud = FakeCloud();
    syncA = FakeSyncService(cloud);
    syncB = FakeSyncService(cloud);
    remindersB = NoopReminderService();
    a = await phone(syncA, NoopReminderService());
    b = await phone(syncB, remindersB);
  });

  test(
    'joining replaces the second phone\'s data with the family\'s',
    () async {
      // Phone B starts with its own different data.
      b.deleteMedicine(b.medicines.first.id);
      final code = await a.createFamily();
      await b.joinFamily(code);
      expect(
        [for (final m in b.medicines) m.id],
        [for (final m in a.medicines) m.id],
      );
      expect(
        [for (final d in b.todaySchedule) d.id],
        [for (final d in a.todaySchedule) d.id],
      );
      expect(b.familyMembers.length, a.familyMembers.length);
      expect(b.emergencyContacts.length, a.emergencyContacts.length);
      expect(b.sync.familyCode, a.sync.familyCode);
    },
  );

  test(
    'a dose taken on one phone is taken on the other, with a notification',
    () async {
      await b.joinFamily(await a.createFamily());
      final dose = a.todaySchedule.firstWhere((d) => !d.isTaken);
      a.toggleDoseTaken(dose.id);
      final onB = b.todaySchedule.firstWhere((d) => d.id == dose.id);
      expect(onB.isTaken, isTrue);
      expect(onB.takenAt, isNotNull);
      // stock went down on both
      expect(
        b.medicines.firstWhere((m) => m.id == dose.medicineId).stockCount,
        a.medicines.firstWhere((m) => m.id == dose.medicineId).stockCount,
      );
      expect(
        remindersB.shown.single.body,
        '${dose.assignedMemberName} took ${dose.medicineName}',
      );
      // and un-taking it comes back too (no notification for that)
      a.toggleDoseTaken(dose.id);
      expect(
        b.todaySchedule.firstWhere((d) => d.id == dose.id).isTaken,
        isFalse,
      );
      expect(remindersB.shown, hasLength(1));
    },
  );

  test(
    'each phone keeps its own name; the family sees who took the dose',
    () async {
      a.userName = 'Asha';
      b.userName = 'Ravi';
      await b.joinFamily(await a.createFamily());
      expect(a.userName, 'Asha'); // names are not shared
      expect(b.userName, 'Ravi');
      final dose = a.todaySchedule.firstWhere((d) => !d.isTaken);
      a.toggleDoseTaken(dose.id);
      expect(
        b.todaySchedule.firstWhere((d) => d.id == dose.id).takenByName,
        'Asha',
      );
      expect(remindersB.shown.last.body, 'Asha took ${dose.medicineName}');
      final other = b.todaySchedule.firstWhere((d) => !d.isTaken);
      b.toggleDoseTaken(other.id);
      expect(
        a.todaySchedule.firstWhere((d) => d.id == other.id).takenByName,
        'Ravi',
      );
      expect(a.userName, 'Asha');
    },
  );

  test(
    'medicines added and deleted show up on the other phone, both ways',
    () async {
      await b.joinFamily(await a.createFamily());
      a.addMedicine(
        name: 'Zinc',
        dosage: '50 mg',
        form: MedicineForm.tablet,
        quantity: 1,
        timing: MealTiming.afterFood,
        time: DateTime(2026, 10, 27, 20),
        memberName: 'Ayush',
      );
      final zinc = a.medicines.last;
      expect(b.medicines.any((m) => m.id == zinc.id), isTrue);
      expect(b.todaySchedule.any((d) => d.medicineId == zinc.id), isTrue);
      // sorted by time on the receiving phone
      final times = [for (final d in b.todaySchedule) d.scheduledTime];
      expect([...times]..sort(), times);

      // the other direction
      b.refillMedicine(zinc.id, amount: 10);
      expect(
        a.medicines.firstWhere((m) => m.id == zinc.id).stockCount,
        b.medicines.firstWhere((m) => m.id == zinc.id).stockCount,
      );

      b.deleteMedicine(zinc.id);
      expect(a.medicines.any((m) => m.id == zinc.id), isFalse);
      expect(a.todaySchedule.any((d) => d.medicineId == zinc.id), isFalse);
    },
  );

  test('family members and emergency contacts sync', () async {
    await b.joinFamily(await a.createFamily());
    a.addFamilyMember(
      name: 'Asha',
      relation: 'Mother',
      age: 60,
      condition: 'General',
      phone: '9999999999',
    );
    expect(b.familyMembers.any((m) => m.name == 'Asha'), isTrue);
    b.deleteFamilyMember(
      b.familyMembers.firstWhere((m) => m.name == 'Asha').id,
    );
    expect(a.familyMembers.any((m) => m.name == 'Asha'), isFalse);
  });

  test('changes that came from the family are not uploaded again', () async {
    await b.joinFamily(await a.createFamily());
    final before = syncB.pushed;
    a.toggleDoseTaken(a.todaySchedule.first.id);
    expect(syncB.pushed, before, reason: 'B only applied the change');
  });

  test('leaving stops the sharing; a bad code is refused', () async {
    final code = await a.createFamily();
    await b.joinFamily(code);
    await b.leaveFamily();
    expect(b.sync.familyCode, isNull);
    a.toggleDoseTaken(a.todaySchedule.first.id);
    expect(b.todaySchedule.first.isTaken, isNot(a.todaySchedule.first.isTaken));
    expect(() => b.joinFamily('NOPE-NOPE'), throwsA(isA<SyncException>()));
  });

  test('without sync available, creating a family says so', () async {
    SharedPreferences.setMockInitialValues({});
    final solo = AppStore(await SharedPreferences.getInstance())..load();
    expect(solo.createFamily(), throwsA(isA<SyncException>()));
  });

  test('"You" follows each phone; a joining phone adds its person', () async {
    a.userName = 'Ayush';
    b.userName = 'Madhav';
    await b.joinFamily(await a.createFamily());
    b.ensureThisPhoneInFamily();
    final madhav = a.familyMembers.firstWhere((m) => m.name == 'Madhav');
    final ayush = a.familyMembers.firstWhere((m) => m.name == 'Ayush');
    expect(a.memberLabel(ayush), 'Ayush (You)');
    expect(
      b.memberLabel(ayush),
      'Ayush (Family)',
    ); // seed relation "You" is not Madhav
    expect(b.memberLabel(madhav), 'Madhav (You)');
    expect(a.memberLabel(madhav), 'Madhav (Family)');
    expect(madhav.subtitle, 'General'); // no "Age 0"
    // calling it again does not add a duplicate
    b.ensureThisPhoneInFamily();
    expect(b.familyMembers.where((m) => m.name == 'Madhav'), hasLength(1));
  });

  test(
    'the sample family is removed once, on both phones and in the cloud',
    () async {
      final code = await a.createFamily();
      await b.joinFamily(code);
      a.addFamilyMember(
        name: 'Rohan',
        relation: 'Uncle',
        age: 40,
        condition: 'General',
        phone: '1',
      ); // a real Rohan stays
      a.removeDemoFamilyOnce();
      for (final s in [a, b]) {
        expect([
          for (final m in s.familyMembers) '${m.name}/${m.relation}',
        ], unorderedEquals(['Ayush/You', 'Rohan/Uncle']));
        expect(s.medicines.any((m) => m.name == 'Metformin'), isFalse);
        expect(
          s.todaySchedule.any((d) => d.assignedMemberName == 'Rohan'),
          isFalse,
        );
        expect(
          s.emergencyContacts.any((c) => c.phone == '+91 98200 11223'),
          isFalse,
        );
      }
      final family = cloud.families[code]!;
      expect(family['family']!.length, 2);
      expect(family['medicines']!.length, a.medicines.length);
      // runs only once: adding the sample-looking member back is kept
      a.addFamilyMember(
        name: 'Aarav',
        relation: 'Brother',
        age: 10,
        condition: 'Allergy',
        phone: '2',
      );
      a.removeDemoFamilyOnce();
      expect(a.familyMembers.any((m) => m.name == 'Aarav'), isTrue);
    },
  );

  group('invite codes', () {
    test('generated codes are 8 valid characters and round-trip', () {
      final code = generateFamilyCode(Random(3));
      expect(code, hasLength(8));
      expect(normalizeFamilyCode(code), code);
      expect(normalizeFamilyCode(formatFamilyCode(code).toLowerCase()), code);
    });

    test('invalid codes are rejected', () {
      expect(normalizeFamilyCode('ABC'), isNull);
      expect(normalizeFamilyCode('ABCD-EFG0'), isNull); // 0 is not used
      expect(normalizeFamilyCode(''), isNull);
    });
  });
}
