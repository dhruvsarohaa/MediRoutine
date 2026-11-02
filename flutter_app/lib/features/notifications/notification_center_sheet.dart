import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/platform/haptics.dart';
import '../../core/platform/reminders.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/pill_button.dart';
import '../../core/widgets/sheet_scaffold.dart';
import '../../models/app_notification.dart';
import '../../store/app_store.dart';
import 'notification_style.dart';
import 'refill_inventory_sheet.dart';

/// `store.showingNotificationCenter = true` (Home bell).
Future<void> showNotificationCenter(BuildContext context) =>
    showIosSheet(context, (_) => const NotificationCenterSheet());

/// Filter pills (NotificationCenterView.swift:13-18).
enum NotificationFilter {
  all('All Alerts'),
  lowStock('Low Stock'),
  expiry('Expiring Soon'),
  appointments('Doctor');

  const NotificationFilter(this.label);

  final String label;
}

/// `NotificationCenterView` (Views/NotificationCenterView.swift:3-208).
class NotificationCenterSheet extends StatefulWidget {
  const NotificationCenterSheet({super.key});

  @override
  State<NotificationCenterSheet> createState() =>
      _NotificationCenterSheetState();
}

class _NotificationCenterSheetState extends State<NotificationCenterSheet> {
  NotificationFilter _filter = NotificationFilter.all;

  /// `filteredNotifications` (:20-31).
  List<AppNotification> _filtered(AppStore s) => switch (_filter) {
    NotificationFilter.all => s.notifications,
    NotificationFilter.lowStock =>
      s.notifications
          .where((n) => n.type == NotificationType.lowStock)
          .toList(),
    NotificationFilter.expiry =>
      s.notifications
          .where((n) => n.type == NotificationType.expiryAlert)
          .toList(),
    NotificationFilter.appointments =>
      s.notifications
          .where((n) => n.type == NotificationType.doctorAppointment)
          .toList(),
  };

  Future<void> _stockUpdated(String message) => showDialog<void>(
    context: context,
    builder: (c) => AlertDialog(
      title: const Text('Stock Updated'),
      content: Text(message),
      actions: [
        PillButton(
          label: 'OK',
          foreground: AppColors.primaryRed,
          onTap: () => Navigator.pop(c),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final p = Palette.of(context);
    final items = _filtered(store);

    return IosSheetScaffold(
      title: 'Notification Center',
      leading: store.notifications.isEmpty
          ? null
          : SheetPillButton(
              key: const Key('notif-clear-all'),
              label: 'Clear All',
              color: p.secondary,
              fontSize: 14,
              weight: FontWeight.w600,
              onTap: store.clearAllNotifications,
            ),
      trailing: SheetPillButton(
        key: const Key('notif-done'),
        label: 'Done',
        bold: true,
        onTap: () {
          store.markNotificationsSeen();
          Navigator.of(context).pop();
        },
      ),
      child: Column(
        children: [
          _ReminderStatusCard(store: store),
          // Quick action bar (:41-97)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
            child: Row(
              children: [
                GestureDetector(
                  key: const Key('notif-refill-stock'),
                  onTap: () {
                    Haptics.medium();
                    showIosSheet(context, (_) => const RefillInventorySheet());
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: p.isDark ? const Color(0xFF182032) : Colors.white,
                      borderRadius: BorderRadius.circular(100),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.05),
                          blurRadius: 8,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.add_circle,
                          size: 18,
                          color: AppColors.neonGreen,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          'Refill Medicine Stock',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                            color: p.text,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: GestureDetector(
                      key: const Key('notif-fire-real'),
                      onTap: () {
                        Haptics.medium();
                        store.fireTestReminder();
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 7,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.primaryRed.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(100),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.notifications_active,
                              size: 16,
                              color: AppColors.primaryRed,
                            ),
                            SizedBox(width: 5),
                            Flexible(
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  'Fire Real Notification (2s)',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                    color: AppColors.primaryRed,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          // Filter pills (:100-121)
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              children: [
                for (final f in NotificationFilter.values) ...[
                  GestureDetector(
                    key: Key('notif-filter-${f.name}'),
                    onTap: () {
                      setState(() => _filter = f);
                      Haptics.light();
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: _filter == f
                            ? AppColors.primaryRed
                            : (p.isDark
                                  ? const Color(0xFF1A2234)
                                  : Colors.white),
                        borderRadius: BorderRadius.circular(100),
                      ),
                      child: Text(
                        f.label,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: _filter == f ? Colors.white : p.text,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                ],
              ],
            ),
          ),
          const SizedBox(height: 12),
          // List (:124-162)
          Expanded(
            child: items.isEmpty
                ? _Empty(p: p)
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 40),
                    itemCount: items.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 12),
                    itemBuilder: (_, i) {
                      final n = items[i];
                      return NotificationCard(
                        key: ValueKey(n.id),
                        notification: n,
                        now: store.now,
                        onRefill: (medId) {
                          store.refillMedicine(medId, amount: 30);
                          store.markNotificationRead(n.id);
                          _stockUpdated(
                            'Successfully added 30 pills to stock!',
                          );
                        },
                        onDismiss: () => store.dismissNotification(n.id),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

class _ReminderStatusCard extends StatelessWidget {
  const _ReminderStatusCard({required this.store});

  final AppStore store;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final status = store.reminderStatus;
    final String message;
    final String? action;
    final IconData icon;
    if (status.inTabOnly) {
      message = 'Reminders only work while this tab is open. Use the Android app for reminders when the app is closed.';
      action = null;
      icon = Icons.language;
    } else if (status.permission == ReminderPermission.granted &&
        !status.timeZoneReady) {
      message = 'The device time zone could not be read. Reminders are paused.';
      action = 'Retry reminders';
      icon = Icons.schedule;
    } else if (status.permission == ReminderPermission.granted &&
        status.exactAllowed) {
      message = 'Reminders are on';
      action = null;
      icon = Icons.notifications_active;
    } else if (status.permission == ReminderPermission.granted) {
      message = 'Reminders may arrive a few minutes late.';
      action = 'Allow exact alarms';
      icon = Icons.alarm;
    } else if (status.permission == ReminderPermission.denied) {
      message = 'Reminders are off';
      action = 'Allow reminders';
      icon = Icons.notifications_off;
    } else {
      message = 'Reminders are not available on this platform.';
      action = null;
      icon = Icons.notifications_off;
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 8),
      child: Container(
        key: const Key('reminder-status-card'),
        padding: const EdgeInsets.all(12),
        decoration: liquidGlassDecoration(
          radius: 16,
          elevation: 2,
          dark: p.isDark,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(icon, color: AppColors.cyberCyan, size: 20),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Reminders',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                          color: p.text,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        message,
                        style: TextStyle(fontSize: 12, color: p.secondary),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (action != null) ...[
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerRight,
                child: PillButton(
                  key: const Key('reminder-status-action'),
                  label: action,
                  foreground: AppColors.primaryRed,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 7,
                  ),
                  onTap: store.requestReminderPermission,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty({required this.p});

  final Palette p;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(30, 40, 30, 0),
      child: Column(
        children: [
          Icon(
            Icons.notifications_off_outlined,
            size: 40,
            color: p.secondary.withValues(alpha: 0.5),
          ),
          const SizedBox(height: 12),
          Text(
            'No Alerts in this Category',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.bold,
              color: p.text,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'All your medications, refill triggers, and clinical updates are up to date.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w500,
              color: p.secondary,
            ),
          ),
        ],
      ),
    );
  }
}

/// `NotificationCardRow` (:216-299).
class NotificationCard extends StatelessWidget {
  const NotificationCard({
    super.key,
    required this.notification,
    required this.now,
    required this.onRefill,
    required this.onDismiss,
  });

  final AppNotification notification;
  final DateTime now;
  final ValueChanged<String> onRefill;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final n = notification;
    final medId = n.relatedMedicineId;
    Widget? action;
    if (n.type == NotificationType.lowStock && medId != null) {
      action = _ActionPill(
        key: const Key('notif-quick-refill'),
        icon: Icons.add_circle,
        label: '1-Tap Quick Refill (+30 Pills)',
        color: AppColors.neonGreen,
        onTap: () => onRefill(medId),
      );
    } else if (n.type == NotificationType.expiryAlert && medId != null) {
      action = _ActionPill(
        key: const Key('notif-reorder'),
        icon: Icons.sync,
        label: 'Reorder Fresh Batch',
        color: AppColors.alertOrange,
        onTap: () => onRefill(medId),
      );
    }

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: liquidGlassDecoration(
        radius: 16,
        elevation: 4,
        dark: p.isDark,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: n.type.color.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(n.type.icon, size: 22, color: n.type.color),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Text(
                            n.title,
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.bold,
                              color: p.text,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          n.timeAgoString(now),
                          style: mono(11, FontWeight.w500, p.secondary),
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      n.message,
                      style: TextStyle(
                        fontSize: 13,
                        height: 1.35,
                        color: p.secondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          // Dismiss keeps its natural width; the action pill gets all the rest (a Flexible next to an
          // Expanded would split the row 50/50 and truncate the label).
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              if (action != null)
                Flexible(child: action)
              else
                const SizedBox.shrink(),
              const SizedBox(width: 12),
              GestureDetector(
                key: const Key('notif-dismiss'),
                onTap: onDismiss,
                child: Text(
                  'Dismiss',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: p.secondary,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ActionPill extends StatelessWidget {
  const _ActionPill({
    super.key,
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(100),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 15, color: Colors.white),
            const SizedBox(width: 5),
            Flexible(
              child: Text(
                label,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
