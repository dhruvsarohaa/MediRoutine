import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/platform/haptics.dart';
import '../../core/theme/app_theme.dart';
import '../../models/scheduled_dose.dart';
import '../../store/app_store.dart';
import '../../store/signatures.dart';
import 'add_medicine_sheet.dart';
import 'dose_row_card.dart';

/// Schedule tab, ported from `MedicineScheduleView` (Views/MedicineScheduleView.swift).
/// Number of times the screen's `build` ran; tests use it to prove unrelated store changes do not rebuild it.
@visibleForTesting
int debugScheduleBuilds = 0;

class ScheduleScreen extends StatefulWidget {
  const ScheduleScreen({super.key});

  @override
  State<ScheduleScreen> createState() => _ScheduleScreenState();
}

class _ScheduleScreenState extends State<ScheduleScreen> {
  static const days = [
    'Today',
    'Mon',
    'Tue',
    'Wed',
    'Thu',
    'Fri',
    'Sat',
    'Sun',
  ]; // :9

  int _selectedDayIndex = 0;
  String _selectedMember = 'All';
  final _search = TextEditingController();

  Palette get _p => Palette.of(context);

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  /// `formattedSelectedDate` (:11-19). Kept exactly as iOS (your decision): the chips only change
  /// this header; "Mon" means today+0, "Tue" today+1, … regardless of the real weekday.
  String _formattedSelectedDate(DateTime now) {
    final offset = _selectedDayIndex == 0 ? 0 : _selectedDayIndex - 1;
    return DateFormat('EEE, d MMM yyyy')
        .format(now.add(Duration(days: offset)));
  }

  /// `filteredSchedule` (:21-29).
  List<ScheduledDose> _filtered(AppStore store) {
    final q = _search.text.toLowerCase();
    return store.todaySchedule.where((dose) {
      final matchesMember =
          _selectedMember == 'All' ||
          dose.assignedMemberName == _selectedMember;
      final matchesSearch =
          q.isEmpty ||
          dose.medicineName.toLowerCase().contains(q) ||
          dose.doseDescription.toLowerCase().contains(q);
      return matchesMember && matchesSearch;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    context.select<AppStore, int>((s) => s.scheduleScreenSignature);
    final store = context.read<AppStore>();
    debugScheduleBuilds++;
    final filtered = _filtered(store);

    return Scaffold(
      backgroundColor: _p.screen,
      body: SafeArea(
        bottom: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.only(top: 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _header(store),
              const SizedBox(height: 20),
              _searchBar(),
              const SizedBox(height: 20),
              _dayChips(),
              const SizedBox(height: 20),
              _memberChips(store),
              const SizedBox(height: 24),
              _dateRow(store, filtered.length),
              const SizedBox(height: 20),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: filtered.isEmpty
                    ? const _EmptyState()
                    : Column(
                        children: [
                          for (final (i, dose) in filtered.indexed) ...[
                            if (i > 0) const SizedBox(height: 14),
                            DoseRowCard(
                              key: ValueKey(dose.id),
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
              const SizedBox(height: 20),
              _ReminderPromoCard(
                title: store.tr('Set custom reminder for any medicine.'),
              ),
              const SizedBox(height: 24),
              _addMedicineButton(store),
              const SizedBox(
                height: 120,
              ), // room for the dock (MedicineScheduleView:290-291)
            ],
          ),
        ),
      ),
    );
  }

  // MARK: Header (:35-95)
  Widget _header(AppStore store) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // HStack(spacing: 8) { Text; Circle }: the dot sits beside the (wrapped) title block,
                // vertically centred, as in the iOS screenshot.
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(
                      child: Text(
                        store.tr('Medicine Schedule'),
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w600,
                          color: _p.text,
                          height: 1.15,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      width: 7,
                      height: 7,
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        color: AppColors.cyberCyan,
                        boxShadow: [
                          BoxShadow(color: AppColors.cyberCyan, blurRadius: 8),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  store.tr('Never miss a dose'),
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: _p.secondary,
                  ),
                ),
              ],
            ),
          ),
          _PillButton(
            icon: Icons.notification_add,
            label: 'Test Push',
            color: AppColors.cyberCyan,
            fontSize: 12,
            horizontal: 9,
            onTap: () {
              Haptics.medium();
              store.fireTestReminder();
            },
          ),
          const SizedBox(width: 8),
          _PillButton(
            icon: Icons.check_circle,
            label: 'Take All',
            color: AppColors.neonGreen,
            fontSize: 13,
            horizontal: 12,
            onTap: store.markAllDosesTaken,
          ),
        ],
      ),
    );
  }

  // MARK: Search (:98-124)
  Widget _searchBar() {
    final active = _search.text.isNotEmpty;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
        decoration: BoxDecoration(
          color: _p.card,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: active
                ? AppColors.cyberCyan
                : _p.secondary.withValues(alpha: 0.12),
            width: 1.2,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.04),
              blurRadius: 12,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Row(
          children: [
            const Icon(
              Icons.search,
              size: 20,
              color: AppColors.cyberCyan,
              weight: 700,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: TextField(
                key: const Key('schedule-search'),
                controller: _search,
                onChanged: (_) => setState(() {}),
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w500,
                  color: _p.text,
                ),
                decoration: InputDecoration(
                  hintText: 'Search medicine, dosage or condition...',
                  hintStyle: TextStyle(
                    color: _p.secondary.withValues(alpha: 0.5),
                  ),
                  border: InputBorder.none,
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(vertical: 12),
                ),
              ),
            ),
            if (active)
              GestureDetector(
                onTap: () => setState(_search.clear),
                child: Icon(Icons.cancel, color: _p.secondary, size: 18),
              ),
          ],
        ),
      ),
    );
  }

  // MARK: Day selector (:127-154)
  Widget _dayChips() {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 20),
      clipBehavior: Clip.none,
      child: Row(
        children: [
          for (var i = 0; i < days.length; i++) ...[
            if (i > 0) const SizedBox(width: 10),
            GestureDetector(
              key: Key('day-chip-${days[i]}'),
              onTap: () {
                setState(() => _selectedDayIndex = i);
                Haptics.light();
              },
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 250),
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: _selectedDayIndex == i
                      ? AppColors.primaryRed
                      : _p.card,
                  borderRadius: BorderRadius.circular(100),
                  border: Border.all(
                    color: _selectedDayIndex == i
                        ? Colors.transparent
                        : _p.secondary.withValues(alpha: 0.15),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: _selectedDayIndex == i
                          ? AppColors.primaryRed.withValues(alpha: 0.35)
                          : Colors.black.withValues(alpha: 0.03),
                      blurRadius: 12,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: Text(
                  days[i],
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: _selectedDayIndex == i ? Colors.white : _p.text,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  // MARK: Family member filter (:157-187)
  Widget _memberChips(AppStore store) {
    final members = ['All', ...store.familyMembers.map((m) => m.name)];
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Row(
        children: [
          for (var i = 0; i < members.length; i++) ...[
            if (i > 0) const SizedBox(width: 8),
            _memberChip(members[i]),
          ],
        ],
      ),
    );
  }

  Widget _memberChip(String member) {
    final selected = _selectedMember == member;
    final fg = selected ? AppColors.cyberCyan : _p.secondary;
    return GestureDetector(
      key: Key('member-chip-$member'),
      onTap: () {
        setState(() => _selectedMember = member);
        Haptics.light();
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: selected
              ? AppColors.cyberCyan.withValues(alpha: 0.2)
              : _p.secondary.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(100),
          border: Border.all(
            color: selected ? AppColors.cyberCyan : Colors.transparent,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (member != 'All') ...[
              Icon(Icons.account_circle_outlined, size: 14, color: fg),
              const SizedBox(width: 5),
            ],
            Text(
              member,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: fg,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // MARK: Selected date row (:190-206)
  Widget _dateRow(AppStore store, int count) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Row(
        children: [
          const Icon(
            Icons.edit_calendar,
            size: 18,
            color: AppColors.primaryRed,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              _formattedSelectedDate(store.now),
              key: const Key('schedule-date'),
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: _p.text,
              ),
            ),
          ),
          Text(
            '$count scheduled',
            style: mono(12, FontWeight.w600, _p.secondary),
          ),
        ],
      ),
    );
  }

  // MARK: "+ Add Medicine" (:269-288)
  Widget _addMedicineButton(AppStore store) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: GestureDetector(
        key: const Key('schedule-add-medicine'),
        onTap: () => showAddMedicineSheet(context),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 16),
          decoration: BoxDecoration(
            gradient: AppColors.heroRedGradient,
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                color: AppColors.primaryRed.withValues(alpha: 0.4),
                blurRadius: 24,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.add_circle, size: 22, color: Colors.white),
              const SizedBox(width: 10),
              Text(
                store.tr('+ Add Medicine'),
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w600,
                  color: Colors.white,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PillButton extends StatelessWidget {
  const _PillButton({
    required this.icon,
    required this.label,
    required this.color,
    required this.fontSize,
    required this.horizontal,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color color;
  final double fontSize;
  final double horizontal;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: horizontal, vertical: 7),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(100),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: fontSize + 2, color: color),
            const SizedBox(width: 4),
            Text(
              label,
              style: TextStyle(
                fontSize: fontSize,
                fontWeight: FontWeight.w600,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// MARK: Empty state (:210-219)
class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 36),
      child: Column(
        children: [
          Icon(
            Icons.medication_outlined,
            size: 40,
            color: p.secondary.withValues(alpha: 0.5),
          ),
          const SizedBox(height: 12),
          Text(
            'No medications match your filter.',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w500,
              color: p.secondary,
            ),
          ),
        ],
      ),
    );
  }
}

// MARK: Custom reminder promo card (:234-266)
class _ReminderPromoCard extends StatelessWidget {
  const _ReminderPromoCard({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 20),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: p.promo,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: const Color(0xFFFBBF24).withValues(alpha: 0.4),
        ),
      ),
      child: Row(
        children: [
          const CircleAvatar(
            radius: 24,
            backgroundColor: Color(0xFFFEF3C7),
            child: Icon(
              Icons.notification_important,
              size: 24,
              color: Color(0xFFD97706),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: p.text,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  'Add custom timing, refill alerts and stock warnings',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: p.secondary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
