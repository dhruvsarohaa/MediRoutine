import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/platform/haptics.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/sheet_scaffold.dart';
import '../../store/app_store.dart';

/// `RefillInventorySheetView` (Views/NotificationCenterView.swift:302-373): every medicine with
/// stock, expiry and batch, and a "+30 Refill" that also renews the batch expiry.
class RefillInventorySheet extends StatelessWidget {
  const RefillInventorySheet({super.key});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final p = Palette.of(context);
    return IosSheetScaffold(
      title: 'Refill Stock',
      trailing: SheetPillButton(
        label: 'Done',
        bold: true,
        onTap: () => Navigator.of(context).pop(),
      ),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 30),
        children: [
          // List Section header (:310)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: Text(
              'ACTIVE MEDICINES INVENTORY',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: p.secondary,
                letterSpacing: 0.3,
              ),
            ),
          ),
          Container(
            decoration: BoxDecoration(
              color: p.field,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              children: [
                for (final (i, med) in store.medicines.indexed) ...[
                  if (i > 0)
                    Divider(
                      height: 1,
                      indent: 16,
                      color: p.secondary.withValues(alpha: 0.2),
                    ),
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    med.name,
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.bold,
                                      color: p.text,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    '${med.dosage} • ${med.assignedMemberName}',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w500,
                                      color: p.secondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(
                                  '${med.stockCount} pills left',
                                  key: Key('refill-stock-${med.id}'),
                                  style: mono(
                                    13,
                                    FontWeight.bold,
                                    med.isLowStock
                                        ? AppColors.alertOrange
                                        : AppColors.neonGreen,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  med.expiryStatusString(store.now),
                                  style: mono(
                                    10,
                                    FontWeight.w600,
                                    med.isExpiringSoon(store.now)
                                        ? AppColors.primaryRed
                                        : p.secondary,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                'Batch: ${med.batchNumber}',
                                style: mono(11, FontWeight.w400, p.secondary),
                              ),
                            ),
                            GestureDetector(
                              key: Key('refill-btn-${med.id}'),
                              onTap: () {
                                store.refillAndRenewBatch(med.id);
                                Haptics.success();
                              },
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 6,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.primaryRed,
                                  borderRadius: BorderRadius.circular(100),
                                ),
                                child: const Text(
                                  '+30 Refill',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
