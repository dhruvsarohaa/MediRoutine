import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/platform/reference_launcher.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/pill_button.dart';
import '../../core/widgets/reference_widgets.dart';
import '../../core/widgets/sheet_scaffold.dart';
import '../../models/welfare.dart';
import '../../store/app_store.dart';

Future<void> showGovtSchemes(BuildContext context) =>
    showIosSheet(context, (_) => const GovtSchemesSheet());

/// GovtHealthSchemesView.swift:4-346. Source references, not current eligibility advice.
class GovtSchemesSheet extends StatefulWidget {
  const GovtSchemesSheet({super.key, this.launcher});
  final Future<bool> Function(Uri)? launcher;
  @override
  State<GovtSchemesSheet> createState() => _GovtSchemesSheetState();
}

class _GovtSchemesSheetState extends State<GovtSchemesSheet> {
  final search = TextEditingController();
  String category = 'All';
  static const categories = [
    'All',
    'Insurance',
    'Generic Meds',
    'Maternal/Child',
    'Elderly',
    'Digital Health',
  ];
  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

  void _detail(GovtHealthScheme s) => showIosSheet(
    context,
    (_) => SchemeDetailSheet(scheme: s, launcher: widget.launcher),
  );
  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final store = context.watch<AppStore>();
    final filtered = store.govtSchemes
        .where(
          (s) =>
              (category == 'All' || category == s.category) &&
              [
                s.name,
                s.acronym,
                s.summary,
              ].any((v) => v.toLowerCase().contains(search.text.toLowerCase())),
        )
        .toList();
    final hero = filtered.where((s) => s.acronym == 'AB-PMJAY');
    return ReferenceSheet(
      title: 'Govt Schemes',
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
        children: [
          GlassPanel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Expanded(
                      child: SectionLabel(
                        'GOVT. OF INDIA HEALTHCARE',
                        color: AppColors.welfareAmber,
                      ),
                    ),
                    Icon(
                      Icons.account_balance,
                      color: AppColors.welfareAmber,
                      size: 32,
                    ),
                  ],
                ),
                const Text(
                  'National Health Welfare',
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900),
                ),
                Text(
                  'Ayushman Bharat, Jan Aushadhi & Cashless Hospitalization',
                  style: TextStyle(fontSize: 12, color: p.secondary),
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: p.field,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: p.secondary.withValues(alpha: .15),
                    ),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.search,
                        size: 18,
                        color: AppColors.welfareAmber,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          key: const Key('scheme-search'),
                          controller: search,
                          onChanged: (_) => setState(() {}),
                          style: const TextStyle(fontSize: 13),
                          decoration: plainFieldDecoration(
                            'Search Ayushman, Jan Aushadhi, ABHA...',
                          ),
                        ),
                      ),
                      if (search.text.isNotEmpty)
                        GestureDetector(
                          onTap: () => setState(search.clear),
                          child: Icon(
                            Icons.cancel,
                            size: 18,
                            color: p.secondary,
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final c in categories)
                  Padding(
                    padding: const EdgeInsets.only(right: 7),
                    child: PillButton(
                      key: Key('scheme-category-$c'),
                      label: c,
                      fontSize: 11,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 7,
                      ),
                      foreground: c == category ? AppColors.onAccent : p.text,
                      background: c == category
                          ? AppColors.welfareAmber
                          : p.card,
                      onTap: () => setState(() => category = c),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          if (hero.isNotEmpty) ...[
            GestureDetector(
              key: const Key('scheme-hero'),
              onTap: () => _detail(hero.first),
              child: GlassPanel(
                gradient: AppColors.schemeGradient,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'SCHEME REFERENCE (medical review)',
                      style: mono(9, FontWeight.bold, AppColors.onAccent),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      hero.first.name,
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.bold,
                        color: AppColors.onAccent,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '${hero.first.coverageAmount} • source figure',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.onAccent,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      hero.first.summary,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 11,
                        height: 1.35,
                        color: AppColors.onAccent,
                      ),
                    ),
                    const Divider(color: AppColors.onAccent),
                    Row(
                      children: [
                        const Expanded(
                          child: Text(
                            'Source figures only',
                            style: TextStyle(
                              fontSize: 10,
                              color: AppColors.onAccent,
                            ),
                          ),
                        ),
                        PillButton(
                          label: 'How to Avail',
                          fontSize: 11,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          foreground: AppColors.welfareAmber,
                          background: p.card,
                          onTap: () => _detail(hero.first),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),
          ],
          if (filtered.isEmpty)
            const Padding(
              padding: EdgeInsets.all(24),
              child: Text('No schemes match this search.'),
            ),
          for (final s in filtered)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: GestureDetector(
                key: Key('scheme-${s.acronym}'),
                onTap: () => _detail(s),
                child: GlassPanel(
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: AppColors.fromHex(s.badgeColorHex)
                              .withValues(alpha: .12),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Icon(
                          _schemeIcon(s.category),
                          color: AppColors.fromHex(s.badgeColorHex),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Wrap(
                              spacing: 6,
                              children: [
                                Text(
                                  s.acronym,
                                  style: const TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                                Text(
                                  s.coverageAmount,
                                  style: TextStyle(
                                    fontSize: 10,
                                    color: AppColors.fromHex(s.badgeColorHex),
                                  ),
                                ),
                              ],
                            ),
                            Text(
                              s.name,
                              style: TextStyle(
                                fontSize: 11,
                                color: p.secondary,
                              ),
                            ),
                            Text(
                              s.ministry,
                              style: TextStyle(fontSize: 9, color: p.secondary),
                            ),
                          ],
                        ),
                      ),
                      Icon(Icons.chevron_right, color: p.secondary, size: 18),
                    ],
                  ),
                ),
              ),
            ),
          const ReviewText(
            'Source-app scheme figures; current terms and legal applicability are not verified.',
          ),
          const SizedBox(height: 14),
          GlassPanel(
            child: Row(
              children: [
                const Icon(Icons.phone, color: AppColors.neonGreen),
                const SizedBox(width: 10),
                const Expanded(
                  child: Text(
                    'Listed health helpline: 14555',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
                  ),
                ),
                PillButton(
                  label: 'Call',
                  foreground: AppColors.onAccent,
                  background: AppColors.neonGreen,
                  onTap: () => openReferenceUri(
                    context,
                    Uri(scheme: 'tel', path: '14555'),
                    launcher: widget.launcher,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          const GlassPanel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SectionLabel('Patient rights & price references'),
                SizedBox(height: 8),
                ReviewText(
                  'The source app lists NMC generic-prescription guidance, DPCO price ceilings, emergency stabilization and ABHA consent provisions. Current legal applicability is not verified here.',
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

IconData _schemeIcon(String c) => switch (c) {
  'Insurance' => Icons.shield,
  'Generic Meds' => Icons.medication,
  'Digital Health' => Icons.qr_code,
  'Maternal/Child' => Icons.favorite,
  _ => Icons.person,
};

/// GovtSchemeDetailView, GovtHealthSchemesView.swift:423 onward.
class SchemeDetailSheet extends StatefulWidget {
  const SchemeDetailSheet({super.key, required this.scheme, this.launcher});
  final GovtHealthScheme scheme;
  final Future<bool> Function(Uri)? launcher;
  @override
  State<SchemeDetailSheet> createState() => _SchemeDetailSheetState();
}

class _SchemeDetailSheetState extends State<SchemeDetailSheet> {
  final checked = <String>{};
  String _sourceText(String text) => text
      .replaceAll(
        'Direct integration with MediRoutine Medical History Vault',
        'No integration with MediRoutine Medical History Vault is implemented',
      )
      .replaceAll(
        ' or generate right inside MediRoutine',
        ' (creation is not available inside MediRoutine)',
      );
  @override
  Widget build(BuildContext context) {
    final s = widget.scheme;
    final color = AppColors.fromHex(s.badgeColorHex);
    return ReferenceSheet(
      title: s.acronym,
      accent: color,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          GlassPanel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SectionLabel('SOURCE SCHEME REFERENCE', color: color),
                Text(
                  s.name,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text(s.ministry),
                const SizedBox(height: 10),
                ReviewText(_sourceText(s.fullDescription)),
              ],
            ),
          ),
          const SizedBox(height: 14),
          GlassPanel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SectionLabel('Source benefits & coverage'),
                for (final b in s.keyBenefits)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: ReviewText(_sourceText(b)),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          GlassPanel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Reference checklist',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                Text(
                  '${checked.length} / ${s.eligibilityChecklist.length} checked — not an eligibility decision',
                  key: const Key('scheme-check-count'),
                  style: TextStyle(fontSize: 11, color: color),
                ),
                for (final item in s.eligibilityChecklist)
                  GestureDetector(
                    onTap: () => setState(() {
                      if (!checked.add(item)) checked.remove(item);
                    }),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 9),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            checked.contains(item)
                                ? Icons.check_box
                                : Icons.check_box_outline_blank,
                            color: color,
                            size: 20,
                          ),
                          const SizedBox(width: 8),
                          Expanded(child: ReviewText(item)),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          GlassPanel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SectionLabel('Documents listed in source'),
                for (final d in s.documentsRequired)
                  Padding(
                    padding: const EdgeInsets.only(top: 7),
                    child: Text(d, style: const TextStyle(fontSize: 12)),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          GlassPanel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SectionLabel('Source steps: How to Avail'),
                for (final step in s.stepsToAvail)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${step.id}. ${step.title}',
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        ReviewText(_sourceText(step.detail)),
                        if (step.tip != null) ReviewText(step.tip!),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          PillButton(
            label: 'Listed helpline (${s.tollFreeHelpline})',
            icon: Icons.phone,
            foreground: AppColors.onAccent,
            background: color,
            onTap: () => openReferenceUri(
              context,
              Uri(scheme: 'tel', path: s.tollFreeHelpline.replaceAll(' ', '')),
              launcher: widget.launcher,
            ),
          ),
          const SizedBox(height: 10),
          PillButton(
            label: 'Open listed portal',
            icon: Icons.open_in_new,
            foreground: color,
            background: color.withValues(alpha: .12),
            onTap: () => openReferenceUri(
              context,
              Uri.parse(s.officialPortalURL),
              launcher: widget.launcher,
            ),
          ),
        ],
      ),
    );
  }
}
