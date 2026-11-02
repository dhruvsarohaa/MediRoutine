import 'dart:async';

import 'reminders.dart';

/// Web reminders: **no parity with Android.** A browser tab cannot be woken when it is closed, so
/// reminders fire only while the MediRoutine tab is open (checked every 20 seconds); the app then
/// shows its own reminder card with Taken / Skip. The UI says this plainly.
class InTabReminderService implements ReminderService {
  InTabReminderService({DateTime Function()? clock})
    : _clock = clock ?? DateTime.now;

  final DateTime Function() _clock;
  List<ReminderRequest> _reminders = const [];
  Timer? _ticker;
  final _firedMinute = <int, String>{};
  void Function(ReminderRequest due)? _onDue;
  final _timers = <Timer>[];

  @override
  Future<void> init({
    required void Function(ReminderResponse response) onResponse,
    void Function(ReminderRequest due)? onDue,
  }) async {
    _onDue = onDue;
    _ticker = Timer.periodic(const Duration(seconds: 20), (_) => check());
  }

  /// Fires reminders whose hour and minute is the current minute (once per day and minute).
  void check() {
    final now = _clock();
    final stamp = '${now.year}-${now.month}-${now.day} ${now.hour}:${now.minute}';
    for (final r in _reminders) {
      if (r.hour != now.hour || r.minute != now.minute) continue;
      // A dose already taken today starts tomorrow.
      if (r.startTomorrow) continue;
      if (_firedMinute[r.id] == stamp) continue;
      _firedMinute[r.id] = stamp;
      _onDue?.call(r);
    }
  }

  @override
  Future<ReminderStatus> status() async => const ReminderStatus(
    permission: ReminderPermission.granted,
    inTabOnly: true,
  );

  @override
  Future<ReminderStatus> requestPermission() => status();

  @override
  Future<void> scheduleAll(List<ReminderRequest> reminders) async =>
      _reminders = List.of(reminders);

  @override
  Future<void> fireTest(ReminderRequest reminder, Duration delay) async {
    _timers.add(Timer(delay, () => _onDue?.call(reminder)));
  }

  @override
  Future<void> dispose() async {
    _ticker?.cancel();
    for (final t in _timers) {
      t.cancel();
    }
  }
}
