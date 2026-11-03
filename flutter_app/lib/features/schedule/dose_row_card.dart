import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../core/theme/medicine_form_icon.dart';
import '../../core/widgets/blister_pip.dart';
import '../../models/medicine.dart';
import '../../models/scheduled_dose.dart';
import '../../store/app_store.dart';

/// `SleekLiquidDoseRowCard` (Views/HomeDashboardView.swift:735-871), used by the Schedule tab
/// as `FuturisticDoseRowCard`. Long-press opens the actions SwiftUI shows in `.contextMenu`.
class DoseRowCard extends StatelessWidget {
  const DoseRowCard({
    super.key,
    required this.dose,
    required this.medicine,
    required this.onToggle,
    required this.onRefill,
    required this.onDelete,
  });

  final ScheduledDose dose;
  final Medicine? medicine;
  final VoidCallback onToggle;
  final VoidCallback onRefill;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final taken = dose.isTaken;
    final p = Palette.of(context);
    final med = medicine;
    final now = context.read<AppStore>().now;
    final showDot = med != null && (med.isLowStock || med.isExpiringSoon(now));

    return GestureDetector(
      onLongPress: () => _showActions(context),
      onSecondaryTap: () => _showActions(context),
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
        decoration: liquidGlassDecoration(radius: 14, dark: p.isDark),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: p.well,
                borderRadius: BorderRadius.circular(10),
              ),
              alignment: Alignment.center,
              child: MedicineFormIcon(
                form: med?.form ?? MedicineForm.tablet,
                size: 18,
                color: taken ? p.muted : p.secondary,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          dose.medicineName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: taken ? p.secondary : p.text,
                          ),
                        ),
                      ),
                      if (showDot) ...[
                        const SizedBox(width: 6),
                        Container(
                          key: const Key('dose-alert-dot'),
                          width: 6,
                          height: 6,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: med.isLowStock
                                ? AppColors.alertOrange
                                : AppColors.primaryRed,
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Text(
                        dose.timeString,
                        style: figures(
                          12,
                          FontWeight.w600,
                          taken ? p.muted : p.text,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          [
                            dose.doseDescription,
                            // Whose dose, when it is not this phone's person.
                            if (dose.assignedMemberName !=
                                context.read<AppStore>().userName)
                              dose.assignedMemberName,
                          ].join(' · '),
                          maxLines: 2,
                          style: TextStyle(fontSize: 12, color: p.secondary),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Semantics(
              button: true,
              checked: taken,
              label: taken
                  ? 'Mark ${dose.medicineName} not taken'
                  : 'Mark ${dose.medicineName} taken',
              child: GestureDetector(
                key: Key('toggle-${dose.id}'),
                behavior: HitTestBehavior.opaque,
                onTap: onToggle,
                child: Padding(
                  padding: const EdgeInsets.all(4),
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 200),
                    switchInCurve: Curves.easeOutBack,
                    transitionBuilder: (child, anim) => ScaleTransition(
                      scale: Tween(begin: 0.8, end: 1.0).animate(anim),
                      child: FadeTransition(opacity: anim, child: child),
                    ),
                    child: BlisterPip(
                      key: ValueKey(taken),
                      taken: taken,
                      size: 28,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showActions(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (medicine != null)
              ListTile(
                leading: const Icon(Icons.add_circle),
                title: const Text('Refill Stock (+30 pills)'),
                onTap: () {
                  Navigator.pop(sheetContext);
                  onRefill();
                },
              ),
            ListTile(
              leading: const Icon(Icons.delete, color: AppColors.primaryRed),
              title: const Text(
                'Delete Medicine',
                style: TextStyle(color: AppColors.primaryRed),
              ),
              onTap: () {
                Navigator.pop(sheetContext);
                onDelete();
              },
            ),
          ],
        ),
      ),
    );
  }
}
