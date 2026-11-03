import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../core/theme/medicine_form_icon.dart';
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
    final tint = medicine != null
        ? AppColors.fromHex(medicine!.colorHex)
        : AppColors.primaryRed;
    final med = medicine;
    final now = context.read<AppStore>().now;
    final showDot = med != null && (med.isLowStock || med.isExpiringSoon(now));

    return GestureDetector(
      onLongPress: () => _showActions(context),
      onSecondaryTap: () => _showActions(context),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        // iOS 26 path of `.liquidGlass` (AppTheme.swift:89-97): glass + neutral shadow, no accent border.
        decoration: liquidGlassDecoration(
          radius: 16,
          elevation: 3,
          dark: p.isDark,
        ),
        child: Row(
          children: [
            // Medicine form icon in a tinted circle
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: (taken ? AppColors.neonGreen : tint).withValues(
                  alpha: taken ? 0.15 : 0.12,
                ),
              ),
              alignment: Alignment.center,
              child: MedicineFormIcon(
                form: med?.form ?? MedicineForm.tablet,
                size: 20,
                color: taken ? AppColors.neonGreen : tint,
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
                            fontWeight: FontWeight.bold,
                            color: taken ? p.secondary : p.text,
                            decoration: taken
                                ? TextDecoration.lineThrough
                                : null,
                            decorationColor: p.secondary.withValues(alpha: 0.5),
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
                  const SizedBox(height: 3),
                  // SwiftUI HStack(spacing: 6): one row; only the description may wrap (as "1 tablet •
                  // After dinner" does in the iOS screenshot).
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          dose.doseDescription,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                            color: p.secondary,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        '•',
                        style: TextStyle(
                          color: p.secondary.withValues(alpha: 0.5),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Icon(
                        Icons.schedule,
                        size: 11,
                        color: taken ? p.secondary : AppColors.primaryRed,
                      ),
                      const SizedBox(width: 3),
                      Text(
                        dose.timeString,
                        style: mono(
                          11,
                          FontWeight.bold,
                          taken ? p.secondary : AppColors.primaryRed,
                        ),
                      ),
                      if (!context.read<AppStore>().isMyDose(dose)) ...[
                        const SizedBox(width: 6),
                        Text(
                          '(${dose.assignedMemberName})',
                          style: const TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                            color: AppColors.quantumPurple,
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            // Checkmark toggle
            Semantics(
              button: true,
              checked: taken,
              label: taken
                  ? 'Mark ${dose.medicineName} not taken'
                  : 'Mark ${dose.medicineName} taken',
              child: GestureDetector(
                key: Key('toggle-${dose.id}'),
                onTap: onToggle,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 250),
                  curve: Curves.easeOutBack,
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: taken ? AppColors.neonGreen : Colors.transparent,
                    border: Border.all(
                      color: taken
                          ? AppColors.neonGreen
                          : p.secondary.withValues(alpha: 0.35),
                      width: 2,
                    ),
                    boxShadow: taken
                        ? [
                            BoxShadow(
                              color: AppColors.neonGreen.withValues(alpha: 0.4),
                              blurRadius: 10,
                            ),
                          ]
                        : null,
                  ),
                  child: taken
                      ? const Icon(
                          Icons.check_rounded,
                          size: 18,
                          color: Colors.white,
                          weight: 900,
                        )
                      : null,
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
