import 'package:flutter_test/flutter_test.dart';
import 'package:mediroutine/core/platform/reminders.dart';
import 'package:mediroutine/core/platform/reminders_web.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

void main() {
  setUpAll(tzdata.initializeTimeZones);

  test('reminder ids are stable, non-negative 31-bit values', () {
    final id = reminderIdFor('dose-abc');
    expect(reminderIdFor('dose-abc'), id);
    expect(reminderIdFor('dose-def'), isNot(id));
    expect(id, inInclusiveRange(0, 0x7fffffff));
  });

  test('next local fire time handles equality, past time and rollover', () {
    final before = DateTime(2026, 12, 31, 7, 59);
    expect(nextFireTime(before, 8, 0), DateTime(2026, 12, 31, 8));
    expect(
      nextFireTime(DateTime(2026, 12, 31, 8), 8, 0),
      DateTime(2027, 1, 1, 8),
    );
    expect(
      nextFireTime(DateTime(2026, 12, 31, 8, 1), 8, 0),
      DateTime(2027, 1, 1, 8),
    );
    expect(
      nextFireTime(before, 8, 0, startTomorrow: true),
      DateTime(2027, 1, 1, 8),
    );
  });

  test('zoned schedule preserves wall-clock hour through DST changes', () {
    final location = tz.getLocation('America/New_York');
    final beforeSpring = tz.TZDateTime(location, 2026, 3, 7, 9);
    final spring = nextZonedFireTime(beforeSpring, 8, 0);
    expect(spring.year, 2026);
    expect(spring.month, 3);
    expect(spring.day, 8);
    expect(spring.hour, 8);

    final beforeFall = tz.TZDateTime(location, 2026, 10, 31, 9);
    final fall = nextZonedFireTime(beforeFall, 8, 0);
    expect(fall.year, 2026);
    expect(fall.month, 11);
    expect(fall.day, 1);
    expect(fall.hour, 8);
    expect(fall.location, location);
  });

  test(
    'response parser accepts actions and safely rejects foreign payloads',
    () {
      const payload = '{"doseId":"dose-1","medicineName":"Vitamin D"}';
      expect(
        ReminderResponse.parse(payload, ReminderResponse.takenActionId)?.action,
        ReminderAction.taken,
      );
      expect(
        ReminderResponse.parse(payload, ReminderResponse.skipActionId)?.action,
        ReminderAction.skipped,
      );
      expect(
        ReminderResponse.parse(payload, null)?.action,
        ReminderAction.open,
      );
      expect(ReminderResponse.parse('{bad json', null), isNull);
      expect(ReminderResponse.parse(null, null), isNull);
      expect(ReminderResponse.parse('[]', null), isNull);
    },
  );

  test('web reminders fire once per minute, queue simultaneous doses, and skip taken', () async {
    var now = DateTime(2026, 3, 8, 8, 0);
    final due = <String>[];
    final service = InTabReminderService(clock: () => now);
    addTearDown(service.dispose);
    await service.init(
      onResponse: (_) {},
      onDue: (reminder) => due.add(reminder.doseId),
    );
    await service.scheduleAll([
      _request('a', 8, startTomorrow: false),
      _request('b', 8, startTomorrow: false),
      _request('c', 8, startTomorrow: true),
    ]);

    service.check();
    service.check();
    service.check();
    expect(due, ['a', 'b']);

    now = now.add(const Duration(days: 1));
    service.check();
    expect(due, ['a', 'b', 'a']);
    expect((await service.status()).inTabOnly, isTrue);
  });

  test('web test reminder uses the injected due callback', () async {
    final due = <String>[];
    final service = InTabReminderService();
    addTearDown(service.dispose);
    await service.init(
      onResponse: (_) {},
      onDue: (reminder) => due.add(reminder.doseId),
    );
    await service.fireTest(_request('test-dose', 8), Duration.zero);
    await Future<void>.delayed(const Duration(milliseconds: 10));
    expect(due, ['test-dose']);
  });
}

ReminderRequest _request(
  String doseId,
  int hour, {
  bool startTomorrow = false,
}) => ReminderRequest(
  id: reminderIdFor(doseId),
  doseId: doseId,
  medicineId: 'med-$doseId',
  medicineName: 'Medicine $doseId',
  title: 'Time for Medicine $doseId',
  body: 'Test reminder.',
  hour: hour,
  minute: 0,
  startTomorrow: startTomorrow,
);
