import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/reference_widgets.dart';
import '../../core/widgets/sheet_scaffold.dart';
import '../../models/welfare.dart';
import '../../store/app_store.dart';
import '../../store/welfare_seed_data.dart';

Future<void> showMedicineSavings(BuildContext context) =>
    showIosSheet(context, (_) => const MedicineSavingsSheet());

/// MedicineSavingsGuideView.swift:3-327. Source prices, not current quotes or equivalence checks.
class MedicineSavingsSheet extends StatefulWidget {
  const MedicineSavingsSheet({super.key});
  @override
  State<MedicineSavingsSheet> createState() => _MedicineSavingsSheetState();
}

class _MedicineSavingsSheetState extends State<MedicineSavingsSheet> {
  final search = TextEditingController();
  double spend = 2500;
  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final rows = context
        .watch<AppStore>()
        .medicineSavings
        .where(
          (m) => [
            m.brandedName,
            m.genericName,
            m.manufacturer,
          ].any((v) => v.toLowerCase().contains(search.text.toLowerCase())),
        )
        .toList();
    return ReferenceSheet(
      title: 'Save Money on Meds',
      icon: Icons.sell,
      accent: AppColors.neonGreen,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
        children: [
          GlassPanel(
            gradient: AppColors.savingsGradient,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'PHARMACY PRICE EXAMPLES',
                            style: mono(
                              11,
                              FontWeight.bold,
                              AppColors.neonGreen,
                            ),
                          ),
                          const Text(
                            'Savings illustration',
                            style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w900,
                              color: AppColors.onAccent,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Icon(
                      Icons.sell,
                      color: AppColors.neonGreen,
                      size: 28,
                    ),
                  ],
                ),
                Divider(
                  height: 20,
                  color: AppColors.onAccent.withValues(alpha: .15),
                ),
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  spacing: 12,
                  children: [
                    const Text(
                      'Example annual difference:',
                      style: TextStyle(fontSize: 12, color: AppColors.onAccent),
                    ),
                    Text(
                      '₹${annualSavingsExample(spend).truncate()} / year',
                      key: const Key('annual-example'),
                      style: const TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w900,
                        color: AppColors.neonGreen,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Monthly medicine spend:',
                        style: TextStyle(
                          fontSize: 11,
                          color: AppColors.onAccent,
                        ),
                      ),
                    ),
                    Text(
                      '₹${spend.truncate()} / mo',
                      style: mono(12, FontWeight.bold, AppColors.onAccent),
                    ),
                  ],
                ),
                SliderTheme(
                  data: SliderTheme.of(context).copyWith(
                    activeTrackColor: AppColors.neonGreen,
                    inactiveTrackColor: AppColors.neonGreen.withValues(
                      alpha: .15,
                    ),
                    thumbColor: AppColors.onAccent,
                    overlayColor: AppColors.neonGreen.withValues(alpha: .12),
                    trackHeight: 5,
                  ),
                  child: Slider(
                    key: const Key('spend-slider'),
                    value: spend,
                    min: 500,
                    max: 10000,
                    divisions: 38,
                    onChanged: (v) => setState(() => spend = v),
                  ),
                ),
                const Text(
                  '80% assumption only (medical review)',
                  style: TextStyle(fontSize: 10, color: AppColors.onAccent),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          GlassPanel(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(
              children: [
                Icon(Icons.search, color: p.secondary, size: 19),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    key: const Key('savings-search'),
                    controller: search,
                    onChanged: (_) => setState(() {}),
                    style: const TextStyle(fontSize: 13),
                    decoration: plainFieldDecoration(
                      'Search Crocin, Glycomet, Telma...',
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          GlassPanel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  '5 Source Savings Notes (medical review)',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 10),
                for (final (i, tip) in kSavingsTips.indexed)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        CircleAvatar(
                          radius: 10,
                          backgroundColor: AppColors.alertOrange,
                          child: Text(
                            '${i + 1}',
                            style: const TextStyle(
                              fontSize: 10,
                              color: AppColors.onAccent,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                i == 4 ? '90-day bulk example' : tip['title']!,
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              ReviewText(_tip(i)),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              const Expanded(
                child: SectionLabel('PRICE EXAMPLES (medical review)'),
              ),
              Text(
                '${rows.length} examples',
                style: TextStyle(fontSize: 11, color: AppColors.neonGreen),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (rows.isEmpty) const Text('No price examples match this search.'),
          for (final m in rows)
            Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: _PriceCard(item: m),
            ),
        ],
      ),
    );
  }

  String _tip(int i) => switch (i) {
    0 => 'Generic-name guidance in source; NMC mandate not verified.',
    1 => 'PMBJP source example; prices and equivalence not verified.',
    2 => 'Jan Aushadhi Sugam is listed; no inventory lookup here.',
    3 => 'Source note on salts and bundles; no recommendation here.',
    _ => 'Source claims a 15% bulk rebate; unverified.',
  };
}

class _PriceCard extends StatelessWidget {
  const _PriceCard({required this.item});
  final MedicinePriceComparison item;
  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final m = item;
    return GlassPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      m.brandedName,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(
                      'Generic Salt: ${m.genericName}',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.cyberCyan,
                      ),
                    ),
                    Text(
                      'Mfg: ${m.manufacturer} • ${m.packageSize}',
                      style: TextStyle(fontSize: 10, color: p.secondary),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  color: AppColors.neonGreen,
                  borderRadius: BorderRadius.circular(30),
                ),
                child: Column(
                  children: [
                    const Text(
                      'DIFFERENCE',
                      style: TextStyle(fontSize: 8, color: AppColors.onAccent),
                    ),
                    Text(
                      '${m.savingsPercentage}%',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w900,
                        color: AppColors.onAccent,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const Divider(),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Brand example',
                      style: TextStyle(fontSize: 10, color: p.secondary),
                    ),
                    Text(
                      '₹${m.brandedPrice.toStringAsFixed(2)}',
                      style: const TextStyle(
                        fontSize: 15,
                        color: AppColors.primaryRed,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(Icons.arrow_forward, size: 16, color: p.secondary),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Generic example',
                      style: TextStyle(fontSize: 10, color: p.secondary),
                    ),
                    Text(
                      '₹${m.genericPrice.toStringAsFixed(2)}',
                      style: const TextStyle(
                        fontSize: 16,
                        color: AppColors.neonGreen,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ],
                ),
              ),
              Text(
                '₹${m.savingsAmount.toStringAsFixed(2)}\ndifference',
                style: const TextStyle(
                  fontSize: 11,
                  color: AppColors.neonGreen,
                ),
                textAlign: TextAlign.right,
              ),
            ],
          ),
          const SizedBox(height: 10),
          ReviewText(
            'Static source price comparison for ${m.packageSize}; prices and therapeutic equivalence are not verified.',
          ),
        ],
      ),
    );
  }
}
