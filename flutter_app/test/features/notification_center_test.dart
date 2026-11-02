import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mediroutine/core/api/api_client.dart';
import 'package:mediroutine/core/config/launch_options.dart';
import 'package:mediroutine/core/platform/reminders.dart';
import 'package:mediroutine/features/notifications/notification_center_sheet.dart';
import 'package:mediroutine/main.dart';
import 'package:mediroutine/models/app_notification.dart';
import 'package:mediroutine/store/app_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/fake_reminder_service.dart';

void main() {
  late AppStore store;
  const now = Duration.zero;

  Future<void> openCenter(
    WidgetTester tester, {
    ReminderService? reminders,
  }) async {
    SharedPreferences.setMockInitialValues({});
    store = AppStore(
      await SharedPreferences.getInstance(),
      clock: () => DateTime(2026, 10, 27, 14, 7).add(now),
    )..load();
    if (reminders != null) await store.attachReminders(reminders);
    tester.view.physicalSize = const Size(390 * 3, 1800 * 3);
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
    await tester.tap(find.byKey(const Key('home-bell')));
    await tester.pumpAndSettle();
    expect(find.byType(NotificationCenterSheet), findsOneWidget);
  }

  testWidgets('shows the seeded alerts like 09_notification_center.jpg', (
    tester,
  ) async {
    await openCenter(tester);
    expect(find.text('Notification Center'), findsOneWidget);
    expect(find.text('Clear All'), findsOneWidget);
    expect(find.text('Refill Medicine Stock'), findsOneWidget);
    expect(find.text('Fire Real Notification (2s)'), findsOneWidget);
    for (final f in ['All Alerts', 'Low Stock', 'Expiring Soon', 'Doctor']) {
      expect(find.text(f), findsOneWidget);
    }
    expect(find.text('Low Stock: Metformin 500 mg'), findsOneWidget);
    expect(find.text('30m ago'), findsOneWidget);
    expect(find.text('Medicine Expiry Warning: Paracetamol'), findsOneWidget);
    expect(find.text('2h ago'), findsOneWidget);
    expect(find.text('Doctor Appointment Tomorrow'), findsOneWidget);
    expect(find.text('Dose Reminder: Vitamin D3'), findsOneWidget);
    expect(find.text('1-Tap Quick Refill (+30 Pills)'), findsOneWidget);
    expect(find.text('Reorder Fresh Batch'), findsOneWidget);
    expect(find.text('Dismiss'), findsNWidgets(4));
  });

  testWidgets('filters show one category; empty category message', (
    tester,
  ) async {
    await openCenter(tester);
    await tester.ensureVisible(
      find.byKey(const Key('notif-filter-appointments')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('notif-filter-appointments')));
    await tester.pumpAndSettle();
    expect(find.text('Doctor Appointment Tomorrow'), findsOneWidget);
    expect(find.text('Low Stock: Metformin 500 mg'), findsNothing);

    store.notifications.removeWhere(
      (n) => n.type == NotificationType.doctorAppointment,
    );
    store.notifyListeners();
    await tester.pumpAndSettle();
    expect(find.text('No Alerts in this Category'), findsOneWidget);
  });

  testWidgets(
    '1-Tap Quick Refill adds 30 pills, removes the low-stock alert, confirms',
    (tester) async {
      await openCenter(tester);
      await tester.tap(find.byKey(const Key('notif-quick-refill')));
      await tester.pumpAndSettle();
      expect(find.text('Stock Updated'), findsOneWidget);
      expect(
        find.text('Successfully added 30 pills to stock!'),
        findsOneWidget,
      );
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      expect(store.medicines[3].stockCount, 34);
      expect(find.text('Low Stock: Metformin 500 mg'), findsNothing);
    },
  );

  testWidgets(
    'Reorder Fresh Batch refills Paracetamol and marks the alert read',
    (tester) async {
      await openCenter(tester);
      await tester.tap(find.byKey(const Key('notif-reorder')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      expect(store.medicines[0].stockCount, 54);
      expect(
        store.notifications
            .firstWhere((n) => n.type == NotificationType.expiryAlert)
            .isRead,
        isTrue,
      );
    },
  );

  testWidgets('Dismiss removes one; Clear All empties and resets the badge', (
    tester,
  ) async {
    await openCenter(tester);
    await tester.tap(find.byKey(const Key('notif-dismiss')).first);
    await tester.pumpAndSettle();
    expect(store.notifications, hasLength(3));

    await tester.tap(find.byKey(const Key('notif-clear-all')));
    await tester.pumpAndSettle();
    expect(store.notifications, isEmpty);
    expect(store.unreadNotificationsCount, 0);
    expect(find.text('No Alerts in this Category'), findsOneWidget);
    expect(find.text('Clear All'), findsNothing);
  });

  testWidgets('Done resets the bell badge and closes', (tester) async {
    await openCenter(tester);
    expect(store.unreadNotificationsCount, 3);
    await tester.tap(find.byKey(const Key('notif-done')));
    await tester.pumpAndSettle();
    expect(store.unreadNotificationsCount, 0);
    expect(find.byType(NotificationCenterSheet), findsNothing);
    expect(find.byKey(const Key('home-bell-badge')), findsNothing);
  });

  testWidgets('reminder status explains web tab-only behavior', (tester) async {
    final service = FakeReminderService(
      currentStatus: const ReminderStatus(
        permission: ReminderPermission.granted,
        inTabOnly: true,
      ),
    );
    await openCenter(tester, reminders: service);
    expect(find.text('Reminders'), findsOneWidget);
    expect(
      find.text(
        'Reminders only work while this tab is open. Use the Android app for reminders when the app is closed.',
      ),
      findsOneWidget,
    );
    expect(find.byKey(const Key('reminder-status-action')), findsNothing);
  });

  testWidgets('denied reminder status can request permission and refresh', (
    tester,
  ) async {
    final service = FakeReminderService(
      currentStatus: const ReminderStatus(
        permission: ReminderPermission.denied,
      ),
      permissionResult: const ReminderStatus(
        permission: ReminderPermission.granted,
        exactAllowed: true,
      ),
    );
    await openCenter(tester, reminders: service);
    expect(find.text('Reminders are off'), findsOneWidget);
    await tester.tap(find.byKey(const Key('reminder-status-action')));
    await tester.pumpAndSettle();
    expect(service.permissionRequests, 1);
    expect(find.text('Reminders are on'), findsOneWidget);
  });

  testWidgets('inexact status says reminders may be delayed', (tester) async {
    await openCenter(
      tester,
      reminders: FakeReminderService(
        currentStatus: const ReminderStatus(
          permission: ReminderPermission.granted,
          exactAllowed: false,
        ),
      ),
    );
    expect(
      find.text('Reminders may arrive a few minutes late.'),
      findsOneWidget,
    );
    expect(find.text('Allow exact alarms'), findsOneWidget);
  });

  testWidgets('exact reminders show as on without a permission action', (
    tester,
  ) async {
    await openCenter(
      tester,
      reminders: FakeReminderService(
        currentStatus: const ReminderStatus(
          permission: ReminderPermission.granted,
          exactAllowed: true,
        ),
      ),
    );
    expect(find.text('Reminders are on'), findsOneWidget);
    expect(find.byKey(const Key('reminder-status-action')), findsNothing);
  });

  testWidgets('time zone setup failure pauses reminders and offers retry', (
    tester,
  ) async {
    await openCenter(
      tester,
      reminders: FakeReminderService(
        currentStatus: const ReminderStatus(
          permission: ReminderPermission.granted,
          timeZoneReady: false,
        ),
      ),
    );
    expect(
      find.text(
        'The device time zone could not be read. Reminders are paused.',
      ),
      findsOneWidget,
    );
    expect(find.text('Retry reminders'), findsOneWidget);
  });

  testWidgets('Fire Real Notification forwards a safe test reminder', (
    tester,
  ) async {
    final service = FakeReminderService();
    await openCenter(tester, reminders: service);
    await tester.tap(find.byKey(const Key('notif-fire-real')));
    await tester.pumpAndSettle();
    expect(service.tests, hasLength(1));
    expect(service.tests.single.body, contains('This is a test reminder.'));
  });

  testWidgets('Refill Stock sheet: +30 and batch expiry renewed to +6 months', (
    tester,
  ) async {
    await openCenter(tester);
    await tester.tap(find.byKey(const Key('notif-refill-stock')));
    await tester.pumpAndSettle();
    expect(find.text('Refill Stock'), findsOneWidget);
    expect(find.text('ACTIVE MEDICINES INVENTORY'), findsOneWidget);
    final vitD = store.medicines[1];
    expect(find.text('Batch: VTD-2201'), findsOneWidget);
    await tester.tap(find.byKey(Key('refill-btn-${vitD.id}')));
    await tester.pumpAndSettle();
    expect(vitD.stockCount, 45);
    expect(
      vitD.expiryDate,
      DateTime(2027, 4, 27, 14, 7),
      reason: 'Swift always sets now + 6 months here',
    );
    expect(find.text('45 pills left'), findsOneWidget);
  });
}
