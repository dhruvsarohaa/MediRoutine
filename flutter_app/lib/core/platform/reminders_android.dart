import 'dart:async';

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'reminders.dart';

/// Android reminders with `flutter_local_notifications` 22.3.3 (verified on pub.dev and against the
/// installed source): a daily repeating notification per dose, with Taken / Skip buttons.
///
/// Both buttons open the app (`showsUserInterface`) so the answer is handled in the same isolate
/// that owns the data. Swift's Skip button ran in the background; here it brings the app forward.
class AndroidReminderService implements ReminderService {
  AndroidReminderService([FlutterLocalNotificationsPlugin? plugin])
    : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  final FlutterLocalNotificationsPlugin _plugin;
  void Function(ReminderRequest due)? _onDue;
  final _timers = <Timer>[];

  static const _channelId = 'medicine_reminders';

  AndroidFlutterLocalNotificationsPlugin? get _android => _plugin
      .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >();

  @override
  Future<void> init({
    required void Function(ReminderResponse response) onResponse,
    void Function(ReminderRequest due)? onDue,
  }) async {
    _onDue = onDue;
    tzdata.initializeTimeZones();
    try {
      final zone = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(zone.identifier));
    } on Object {
      // keep the default (UTC): reminders would then follow UTC, so say so in the log
    }
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      ),
      onDidReceiveNotificationResponse: (r) {
        final parsed = ReminderResponse.parse(r.payload, r.actionId);
        if (parsed != null) onResponse(parsed);
      },
    );
    await _android?.createNotificationChannel(
      const AndroidNotificationChannel(
        _channelId,
        'Medicine reminders',
        description: 'Daily reminders for your scheduled doses',
        importance: Importance.max,
      ),
    );
    // The app may have been started by tapping a reminder or one of its buttons.
    final launch = await _plugin.getNotificationAppLaunchDetails();
    final r = launch?.notificationResponse;
    if (launch?.didNotificationLaunchApp == true && r != null) {
      final parsed = ReminderResponse.parse(r.payload, r.actionId);
      if (parsed != null) onResponse(parsed);
    }
  }

  @override
  Future<ReminderStatus> status() async {
    final enabled = await _android?.areNotificationsEnabled() ?? false;
    final exact = await _android?.canScheduleExactNotifications() ?? false;
    return ReminderStatus(
      permission: enabled
          ? ReminderPermission.granted
          : ReminderPermission.denied,
      exactAllowed: exact,
    );
  }

  @override
  Future<ReminderStatus> requestPermission() async {
    await _android?.requestNotificationsPermission();
    await _android?.requestExactAlarmsPermission();
    return status();
  }

  NotificationDetails get _details => const NotificationDetails(
    android: AndroidNotificationDetails(
      _channelId,
      'Medicine reminders',
      channelDescription: 'Daily reminders for your scheduled doses',
      importance: Importance.max,
      priority: Priority.high,
      category: AndroidNotificationCategory.reminder,
      actions: [
        AndroidNotificationAction(
          ReminderResponse.takenActionId,
          '✓ Taken',
          showsUserInterface: true,
        ),
        AndroidNotificationAction(
          ReminderResponse.skipActionId,
          '✕ Skip',
          showsUserInterface: true,
        ),
      ],
    ),
  );

  @override
  Future<void> scheduleAll(List<ReminderRequest> reminders) async {
    await _plugin.cancelAllPendingNotifications();
    final status = await this.status();
    if (status.permission != ReminderPermission.granted) return;
    final mode = status.exactAllowed
        ? AndroidScheduleMode.exactAllowWhileIdle
        : AndroidScheduleMode.inexactAllowWhileIdle;
    final now = tz.TZDateTime.now(tz.local);
    for (final r in reminders) {
      final next = nextFireTime(now, r.hour, r.minute, startTomorrow: r.startTomorrow);
      await _plugin.zonedSchedule(
        id: r.id,
        scheduledDate: tz.TZDateTime(
          tz.local,
          next.year,
          next.month,
          next.day,
          next.hour,
          next.minute,
        ),
        notificationDetails: _details,
        androidScheduleMode: mode,
        title: r.title,
        body: r.body,
        payload: r.payload,
        matchDateTimeComponents: DateTimeComponents.time,
      );
    }
  }

  @override
  Future<void> fireTest(ReminderRequest reminder, Duration delay) async {
    var status = await this.status();
    if (status.permission != ReminderPermission.granted) {
      status = await requestPermission();
      if (status.permission != ReminderPermission.granted) return;
    }
    _timers.add(
      Timer(delay, () async {
        await _plugin.show(
          id: reminder.id,
          title: reminder.title,
          body: reminder.body,
          notificationDetails: _details,
          payload: reminder.payload,
        );
        _onDue?.call(reminder);
      }),
    );
  }

  @override
  Future<void> dispose() async {
    for (final t in _timers) {
      t.cancel();
    }
  }
}
