import 'package:intl/intl.dart';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../emergency/emergency_sheet.dart';
import '../schemes/schemes_sheet.dart';
import '../insurance/insurance_sheet.dart';
import '../savings/savings_sheet.dart';
import '../diet/diet_sheet.dart';

import '../../core/platform/haptics.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/blister_pip.dart';
import '../../core/widgets/pressable.dart';
import '../../models/medicine.dart';
import '../../models/scheduled_dose.dart';
import '../../store/app_store.dart';
import '../../store/signatures.dart';
import '../language/language_sheet.dart';
import '../notifications/notification_center_sheet.dart';
import '../profile/pulse_scanner_sheet.dart';
import '../voice/voice_assistant_sheet.dart';
import '../schedule/dose_row_card.dart';
import 'heartbeat_card.dart';

/// Home tab, ported from `HomeDashboardView` (Views/HomeDashboardView.swift:3-517).
/// Number of times the screen's `build` ran; tests use it to prove unrelated store changes do not rebuild it.
@visibleForTesting
int debugHomeBuilds = 0;

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _filter = 0; // 0: All, 1: Pending, 2: Taken (:9)

  Palette get _p => Palette.of(context);

  /// `filteredDoses` (:13-22).
  List<ScheduledDose> _filtered(AppStore s) => switch (_filter) {
    1 => s.todaySchedule.where((d) => !d.isTaken).toList(),
    2 => s.todaySchedule.where((d) => d.isTaken).toList(),
    _ => s.todaySchedule,
  };

  /// `criticalMedicineAlert` (:25-27): first medicine that is low on stock or expiring soon.
  Medicine? _critical(AppStore s) {
    for (final m in s.medicines) {
      if (m.isLowStock || m.isExpiringSoon(s.now)) return m;
    }
    return null;
  }

  /// Screens that are ported in later slices: say which one instead of doing nothing.

  /// Take Now → toggle + "Dose Confirmed" alert (:266-270, :511-515).
  Future<void> _takeNow(AppStore store, ScheduledDose next) async {
    store.toggleDoseTaken(next.id);
    await showDialog<void>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(store.tr('Dose Confirmed')),
        content: Text('${next.medicineName} marked as successfully taken.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    context.select<AppStore, int>((s) => s.homeSignature);
    final store = context.read<AppStore>();
    debugHomeBuilds++;
    final critical = _critical(store);
    final next = store.nextMedicine();
    final allTaken = store.todaySchedule.every((d) => d.isTaken);
    final takenCount = store.todaySchedule.where((d) => d.isTaken).length;
    final filtered = _filtered(store);

    return Scaffold(
      backgroundColor: _p.screen,
      body: Stack(
        children: [
          SafeArea(
            bottom: false,
            child: SingleChildScrollView(
              padding: const EdgeInsets.only(top: 4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _header(store),
                  const SizedBox(height: 16),
                  // Its heartbeat animates all the time: keep those repaints out of the scrolling list.
                  RepaintBoundary(
                    child: HeartbeatCard(
                      onScan: () => showPulseScanner(context),
                    ),
                  ),
                  if (critical != null) ...[
                    const SizedBox(height: 16),
                    _alertStrip(store, critical),
                  ],
                  const SizedBox(height: 16),
                  // Taking a dose cross-fades (and lifts slightly) to the next one.
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 280),
                    switchInCurve: Curves.easeOutCubic,
                    switchOutCurve: Curves.easeInCubic,
                    transitionBuilder: (child, anim) => FadeTransition(
                      opacity: anim,
                      child: SlideTransition(
                        position: Tween(
                          begin: const Offset(0, 0.04),
                          end: Offset.zero,
                        ).animate(anim),
                        child: child,
                      ),
                    ),
                    child: next != null && !allTaken
                        ? _NextMedicineCard(
                            key: ValueKey('next-${next.id}'),
                            store: store,
                            next: next,
                            onTake: () => _takeNow(store, next),
                          )
                        : const _AllDoneCard(),
                  ),
                  const SizedBox(height: 16),
                  _section('Services', [
                    _FeatureTile(
                      key: const Key('tile-govt'),
                      title: 'Govt Schemes',
                      subtitle: 'Ayushman & More',
                      icon: Icons.account_balance,
                      color: const Color(0xFFF59E0B),
                      onTap: () => showGovtSchemes(context),
                    ),
                    _FeatureTile(
                      key: const Key('tile-vault'),
                      title: 'Med Vault',
                      subtitle: '${store.medicalDocuments.length} Records',
                      icon: Icons.folder,
                      color: const Color(0xFF0EA5E9), // AppTheme.infoBlue
                      onTap: () => store.selectedTab = 3,
                    ),
                    _FeatureTile(
                      key: const Key('tile-family'),
                      title: 'Family Sync',
                      subtitle: '${store.familyMembers.length} Profiles',
                      icon: Icons.group,
                      color: AppColors.quantumPurple,
                      onTap: () => store.selectedTab = 5,
                    ),
                  ]),
                  const SizedBox(height: 16),
                  _section('Health & Savings', [
                    _FeatureTile(
                      key: const Key('tile-insurance'),
                      title: 'Insurance',
                      subtitle: '${store.insurancePolicies.length} Policies',
                      icon: Icons.shield,
                      color: AppColors.cyberCyan,
                      onTap: () => showInsuranceVault(context),
                    ),
                    _FeatureTile(
                      key: const Key('tile-savings'),
                      title: 'Save on Meds',
                      subtitle: 'Price examples',
                      icon: Icons.sell,
                      color: AppColors.neonGreen,
                      onTap: () => showMedicineSavings(context),
                    ),
                    _FeatureTile(
                      key: const Key('tile-diet'),
                      title: 'Diet Plan',
                      subtitle: 'Meal examples',
                      icon: Icons.restaurant,
                      color: AppColors.alertOrange,
                      onTap: () => showDietPlan(context),
                    ),
                  ]),
                  const SizedBox(height: 16 + 12),
                  // Today's Schedule (:431-494)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    store.tr("Today's schedule"),
                                    style: TextStyle(
                                      fontSize: 17,
                                      fontWeight: FontWeight.w600,
                                      color: _p.text,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    '$takenCount of ${store.todaySchedule.length} taken',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w500,
                                      color: _p.secondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            GestureDetector(
                              key: const Key('home-view-all'),
                              onTap: () {
                                Haptics.light();
                                store.selectedTab = 1;
                              },
                              child: Row(
                                children: [
                                  Text(
                                    store.tr('View all'),
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.primaryRed,
                                    ),
                                  ),
                                  const SizedBox(width: 3),
                                  const Icon(
                                    Icons.chevron_right,
                                    size: 14,
                                    color: AppColors.primaryRed,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        // Scrolls instead of overflowing with large system fonts.
                        SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: [
                              _FilterChip(
                                key: const Key('filter-all'),
                                title: 'All (${store.todaySchedule.length})',
                                selected: _filter == 0,
                                onTap: () => setState(() => _filter = 0),
                              ),
                              const SizedBox(width: 6),
                              _FilterChip(
                                key: const Key('filter-pending'),
                                title:
                                    'Pending (${store.todaySchedule.length - takenCount})',
                                selected: _filter == 1,
                                onTap: () => setState(() => _filter = 1),
                              ),
                              const SizedBox(width: 6),
                              _FilterChip(
                                key: const Key('filter-taken'),
                                title: 'Taken ($takenCount)',
                                selected: _filter == 2,
                                onTap: () => setState(() => _filter = 2),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 10),
                        if (filtered.isEmpty)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 20),
                            child: Text(
                              'No medications match this filter.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w500,
                                color: _p.secondary,
                              ),
                            ),
                          )
                        else
                          for (final (i, dose) in filtered.indexed) ...[
                            if (i > 0) const SizedBox(height: 10),
                            DoseRowCard(
                              key: ValueKey('home-${dose.id}'),
                              dose: dose,
                              medicine: store.medicineById(dose.medicineId),
                              onToggle: () => store.toggleDoseTaken(dose.id),
                              onRefill: () => store.refillMedicine(
                                dose.medicineId,
                                amount: 30,
                              ),
                              onDelete: () =>
                                  store.deleteMedicine(dose.medicineId),
                            ),
                          ],
                      ],
                    ),
                  ),
                  const SizedBox(
                    height: 165,
                  ), // room for the Ask Voice pill (:496-497)
                ],
              ),
            ),
          ),
          // Floating Ask Voice (:502-507)
          Positioned(
            right: 20,
            bottom: 96 + MediaQuery.paddingOf(context).bottom,
            child: _AskVoiceButton(
              onTap: () {
                Haptics.medium();
                showVoiceAssistant(context);
              },
            ),
          ),
        ],
      ),
    );
  }

  // Header: who and which day, then SOS, language and notifications.
  Widget _header(AppStore store) {
    final p = _p;
    final name = store.userName.trim();
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: [
          Expanded(
            child: GestureDetector(
              key: const Key('home-avatar'),
              behavior: HitTestBehavior.opaque,
              onTap: () {
                Haptics.light();
                store.selectedTab = 6;
              },
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: p.well,
                      border: Border.all(color: p.hairline),
                    ),
                    child: Text(
                      name.isEmpty ? '?' : name.characters.first.toUpperCase(),
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: p.text,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Flexible(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          DateFormat('EEEE, d MMMM').format(store.now),
                          key: const Key('home-date'),
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 12, color: p.secondary),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          store.userName,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w600,
                            color: p.text,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 8),
          // SOS stays red: it means emergency.
          GestureDetector(
            key: const Key('home-sos'),
            onTap: () {
              Haptics.warning();
              showEmergencyHelp(context);
            },
            child: Container(
              height: 32,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: AppColors.primaryRed,
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Text(
                'SOS',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: Colors.white,
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          GestureDetector(
            key: const Key('home-language'),
            onTap: () {
              Haptics.light();
              showLanguageSheet(context);
            },
            child: Container(
              height: 32,
              padding: const EdgeInsets.symmetric(horizontal: 10),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: p.card,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: p.hairline),
              ),
              child: Text(
                store.currentLanguage.shortLabel,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: p.text,
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          GestureDetector(
            key: const Key('home-bell'),
            onTap: () {
              Haptics.light();
              showNotificationCenter(context);
            },
            child: SizedBox(
              width: 36,
              height: 36,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Positioned(
                    left: 2,
                    top: 2,
                    child: Container(
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        color: p.card,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: p.hairline),
                      ),
                      child: Icon(
                        Icons.notifications_none_rounded,
                        size: 18,
                        color: p.text,
                      ),
                    ),
                  ),
                  if (store.unreadNotificationsCount > 0)
                    Positioned(
                      right: -2,
                      top: -2,
                      child: Container(
                        key: const Key('home-bell-badge'),
                        constraints: const BoxConstraints(minWidth: 16),
                        height: 16,
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: AppColors.primaryRed,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: p.screen, width: 1.5),
                        ),
                        child: Text(
                          '${store.unreadNotificationsCount}',
                          style: figures(9, FontWeight.w600, Colors.white),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // Low stock / expiry note (:175-208)
  Widget _alertStrip(AppStore store, Medicine m) {
    final color = m.isLowStock ? AppColors.alertOrange : AppColors.primaryRed;
    final detail = m.isLowStock
        ? '${m.stockCount} pills left'
        : m.expiryStatusString(store.now).toLowerCase();
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: _p.isDark ? 0.14 : 0.08),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(shape: BoxShape.circle, color: color),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              '${m.name} ${m.isLowStock ? 'has' : ''} $detail'.replaceAll(
                '  ',
                ' ',
              ),
              key: const Key('home-alert-text'),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 13, color: _p.text),
            ),
          ),
          GestureDetector(
            key: const Key('home-alert-refill'),
            onTap: () => store.refillMedicine(m.id, amount: 30),
            child: Container(
              height: 28,
              padding: const EdgeInsets.symmetric(horizontal: 10),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: _p.card,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: _p.hairline),
              ),
              child: Text(
                'Refill 30',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: _p.text,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _section(String title, List<Widget> tiles) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: _p.text,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              for (final (i, t) in tiles.indexed) ...[
                if (i > 0) const SizedBox(width: 8),
                Expanded(child: t),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

/// The next dose: the screen's one rich moment. A red card with today's doses drawn as a blister
/// strip (taken ones pressed through, the next one ringed).
class _NextMedicineCard extends StatelessWidget {
  const _NextMedicineCard({
    super.key,
    required this.store,
    required this.next,
    required this.onTake,
  });

  final AppStore store;
  final ScheduledDose next;
  final VoidCallback onTake;

  @override
  Widget build(BuildContext context) {
    final doses = store.todaySchedule;
    final taken = doses.where((d) => d.isTaken).length;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Container(
        key: const Key('home-next-card'),
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          // A tone shift inside the brand red only.
          gradient: AppColors.heroRedGradient,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    '${store.tr('Next dose')} · ${next.assignedMemberName}',
                    style: TextStyle(
                      fontSize: 13,
                      color: Colors.white.withValues(alpha: 0.82),
                    ),
                  ),
                ),
                Text(
                  next.timeString,
                  key: const Key('home-next-time'),
                  style: figures(15, FontWeight.w600, Colors.white),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              next.medicineName,
              key: const Key('home-next-name'),
              style: const TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w600,
                color: Colors.white,
                height: 1.2,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              next.doseDescription,
              style: TextStyle(
                fontSize: 14,
                color: Colors.white.withValues(alpha: 0.85),
              ),
            ),
            const SizedBox(height: 20),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // The strip: one blister per dose today.
                      Container(
                        key: const Key('home-blister-strip'),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.22),
                          ),
                        ),
                        child: Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (final d in doses)
                              BlisterPip(
                                taken: d.isTaken,
                                size: 20,
                                onAccent: true,
                                highlight: d.id == next.id,
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        '$taken of ${doses.length} taken today',
                        style: figures(
                          12,
                          FontWeight.w400,
                          Colors.white.withValues(alpha: 0.8),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Pressable(
                  key: const Key('home-take-now'),
                  onTap: onTake,
                  child: Container(
                    height: 40,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      store.tr('Take Now'),
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: AppColors.primaryRed,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Shown when every dose today is taken.
class _AllDoneCard extends StatelessWidget {
  const _AllDoneCard() : super(key: const ValueKey('all-done'));

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final store = context.read<AppStore>();
    return Container(
      key: const Key('home-all-done'),
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.all(20),
      decoration: liquidGlassDecoration(radius: 20, dark: p.isDark),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            "All of today's doses are taken",
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w600,
              color: p.text,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Nothing left until tomorrow',
            style: TextStyle(fontSize: 13, color: p.secondary),
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 8,
            children: [
              for (final _ in store.todaySchedule)
                const BlisterPip(taken: true, size: 20),
            ],
          ),
        ],
      ),
    );
  }
}

/// Service shortcut: quiet surface, one line icon in the text color.
class _FeatureTile extends StatelessWidget {
  const _FeatureTile({
    super.key,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  // Kept for call-site compatibility; tiles no longer get their own colors.
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    return Pressable(
      onTap: () {
        Haptics.medium();
        onTap();
      },
      child: Container(
        height: 88,
        padding: const EdgeInsets.all(12),
        decoration: liquidGlassDecoration(radius: 14, dark: p.isDark),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 18, color: p.secondary),
            const Spacer(),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                title,
                maxLines: 1,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: p.text,
                ),
              ),
            ),
            const SizedBox(height: 2),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                subtitle,
                maxLines: 1,
                style: figures(11, FontWeight.w400, p.secondary),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Segmented filter: the selected one is a surface step, not a colored pill.
class _FilterChip extends StatelessWidget {
  const _FilterChip({
    super.key,
    required this.title,
    required this.selected,
    required this.onTap,
  });

  final String title;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    return GestureDetector(
      onTap: () {
        Haptics.light();
        onTap();
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        curve: Curves.easeOut,
        height: 32,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? p.text : p.card,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: selected ? p.text : p.hairline),
        ),
        child: Text(
          title,
          style: figures(
            12,
            FontWeight.w600,
            selected ? p.screen : p.secondary,
          ),
        ),
      ),
    );
  }
}

/// Floating voice button: frosted glass over the list, one mic in the brand red.
class _AskVoiceButton extends StatelessWidget {
  const _AskVoiceButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    return Semantics(
      button: true,
      label: 'Ask Voice',
      hint: 'Opens the voice assistant',
      child: KeyedSubtree(
        key: const Key('home-ask-voice'),
        // No live blur here: re-blurring the list on every scroll frame costs smoothness.
        child: Pressable(
          onTap: onTap,
          child: Container(
            height: 48,
            padding: const EdgeInsets.fromLTRB(6, 6, 16, 6),
            decoration: frostedGlass(
              dark: p.isDark,
              radius: 24,
            ).copyWith(color: p.card.withValues(alpha: 0.94)),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    color: AppColors.primaryRed,
                  ),
                  child: const Icon(
                    Icons.mic_none_rounded,
                    size: 18,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(width: 10),
                Text(
                  'Ask',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: p.text,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
