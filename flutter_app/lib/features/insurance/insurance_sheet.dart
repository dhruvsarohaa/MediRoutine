import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/platform/reference_launcher.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/form_section.dart';
import '../../core/widgets/pill_button.dart';
import '../../core/widgets/reference_widgets.dart';
import '../../core/widgets/sheet_scaffold.dart';
import '../../models/insurance_policy.dart';
import '../../store/app_store.dart';

Future<void> showInsuranceVault(BuildContext context) =>
    showIosSheet(context, (_) => const InsuranceVaultSheet());

/// HealthInsuranceVaultView.swift:3-149: saved policy carousel and selected details.
class InsuranceVaultSheet extends StatefulWidget {
  const InsuranceVaultSheet({super.key, this.launcher});
  final Future<bool> Function(Uri)? launcher;
  @override
  State<InsuranceVaultSheet> createState() => _InsuranceVaultSheetState();
}

class _InsuranceVaultSheetState extends State<InsuranceVaultSheet> {
  int selected = 0;
  String signature = '';
  Future<void> _add() async {
    await showIosSheet(context, (_) => const AddPolicySheet());
    if (mounted) setState(() => selected = 0);
  }

  Future<void> _delete(HealthInsurancePolicy policy) async {
    await showIosSheet(
      context,
      (ctx) => SizedBox(
        height: 240,
        child: IosSheetScaffold(
          title: 'Delete saved policy?',
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              children: [
                Text(policy.policyNumber),
                const SizedBox(height: 18),
                Row(
                  children: [
                    Expanded(
                      child: PillButton(
                        label: 'Cancel',
                        foreground: Palette.of(ctx).text,
                        onTap: () => Navigator.pop(ctx),
                      ),
                    ),
                    Expanded(
                      child: PillButton(
                        label: 'Delete',
                        foreground: AppColors.primaryRed,
                        onTap: () {
                          context.read<AppStore>().deleteInsurancePolicy(
                            policy.id,
                          );
                          Navigator.pop(ctx);
                        },
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _card(HealthInsurancePolicy p) =>
      showIosSheet(context, (_) => InsuranceECard(policy: p));
  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final p = Palette.of(context);
    final policies = store.insurancePolicies;
    final nextSignature = policies.map((p) => p.id).join();
    if (signature != nextSignature) {
      selected = 0;
      signature = nextSignature;
    }
    if (selected >= policies.length) {
      selected = policies.isEmpty ? 0 : policies.length - 1;
    }
    final active = policies.isEmpty ? null : policies[selected];
    return ReferenceSheet(
      title: 'Health Insurance',
      icon: Icons.shield,
      accent: AppColors.cyberCyan,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
        children: [
          Row(
            children: [
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SectionLabel(
                      'HEALTH INSURANCE VAULT',
                      color: AppColors.cyberCyan,
                    ),
                    Text(
                      'Saved Cover & Cards',
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              PillButton(
                label: 'Add Policy',
                icon: Icons.add_circle,
                foreground: AppColors.onAccent,
                background: AppColors.primaryRed,
                onTap: _add,
              ),
            ],
          ),
          const SizedBox(height: 20),
          if (active == null)
            GlassPanel(
              child: Column(
                children: [
                  Icon(Icons.shield_outlined, color: p.secondary, size: 40),
                  const Text('No Health Insurance Added Yet'),
                  Text(
                    'Save a reference to your policy details on this device.',
                    style: TextStyle(color: p.secondary),
                  ),
                  const SizedBox(height: 14),
                  PillButton(
                    label: 'Add First Policy',
                    foreground: AppColors.onAccent,
                    background: AppColors.primaryRed,
                    onTap: _add,
                  ),
                ],
              ),
            )
          else ...[
            SizedBox(
              height: 210,
              child: Stack(
                children: [
                  PageView.builder(
                    key: ValueKey(policies.map((p) => p.id).join()),
                    itemCount: policies.length,
                    onPageChanged: (i) => setState(() => selected = i),
                    itemBuilder: (_, i) => InsuranceReferenceCard(
                      policy: policies[i],
                      now: store.now,
                      onTap: () => _card(policies[i]),
                    ),
                  ),
                  Positioned(
                    bottom: 10,
                    left: 0,
                    right: 0,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        for (var i = 0; i < policies.length; i++)
                          Container(
                            width: 6,
                            height: 6,
                            margin: const EdgeInsets.symmetric(horizontal: 4),
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: AppColors.onAccent.withValues(
                                alpha: i == selected ? 1 : .4,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: PillButton(
                    label: 'Show Digital e-Card',
                    icon: Icons.qr_code,
                    foreground: AppColors.onAccent,
                    background: AppColors.cyberCyan,
                    onTap: () => _card(active),
                  ),
                ),
                const SizedBox(width: 10),
                PillButton(
                  label: 'TPA call',
                  icon: Icons.phone,
                  foreground: AppColors.onAccent,
                  background: AppColors.neonGreen,
                  onTap: () => openReferenceUri(
                    context,
                    Uri(
                      scheme: 'tel',
                      path: active.cashlessHelpline.replaceAll(' ', ''),
                    ),
                    launcher: widget.launcher,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            GlassPanel(
              child: Column(
                children: [
                  for (final item in [
                    (
                      'Third Party Administrator (TPA)',
                      active.tpaName,
                      Icons.business,
                    ),
                    ('TPA Member ID', active.tpaIdNumber, Icons.badge),
                    (
                      'Network Hospitals (source count)',
                      '${active.networkHospitalsCount} hospitals',
                      Icons.local_hospital,
                    ),
                    ('Room Rent Terms', active.roomRentLimit, Icons.bed),
                    ('Copay Terms', active.copayPercentage, Icons.percent),
                    (
                      'Pre/Post Hospitalization',
                      '${active.preHospitalizationDays} Days Pre • ${active.postHospitalizationDays} Days Post',
                      Icons.calendar_month,
                    ),
                  ]) ...[
                    ReferenceLine(item.$1, item.$2, icon: item.$3),
                    if (item.$3 != Icons.calendar_month)
                      Divider(
                        height: 1,
                        color: p.secondary.withValues(alpha: .15),
                      ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 14),
            GlassPanel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SectionLabel('COVERED FAMILY MEMBERS (entered)'),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 7,
                    children: [
                      for (final member in active.coveredMembers)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 7,
                          ),
                          decoration: BoxDecoration(
                            color: p.secondary.withValues(alpha: .1),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            member,
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            PillButton(
              label: 'Delete Policy from Vault',
              icon: Icons.delete,
              foreground: AppColors.primaryRed,
              onTap: () => _delete(active),
            ),
          ],
          const SizedBox(height: 18),
          const GlassPanel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Source cashless claim guide',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
                SizedBox(height: 8),
                ReviewText(
                  'The source guide lists planned admission notice, emergency e-card presentation, photo ID and pre-authorization. Approval and cashless terms depend on the insurer and are not verified by this app.',
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// InsuranceCard3DView, HealthInsuranceVaultView.swift:152-262, reference only.
class InsuranceReferenceCard extends StatelessWidget {
  const InsuranceReferenceCard({
    super.key,
    required this.policy,
    required this.now,
    this.onTap,
  });
  final HealthInsurancePolicy policy;
  final DateTime now;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => Semantics(
    button: onTap != null,
    child: GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          gradient: LinearGradient(
            colors: [
              AppColors.fromHex(policy.cardColorHex),
              Palette.dark.screen,
            ],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          children: [
            Positioned(
              right: -65,
              top: -45,
              child: Container(
                width: 200,
                height: 200,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppColors.onAccent.withValues(alpha: .08),
                ),
              ),
            ),
            Column(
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
                            policy.insurerName.toUpperCase(),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12,
                              height: 1.2,
                              fontWeight: FontWeight.w600,
                              color: AppColors.onAccent,
                            ),
                          ),
                          Text(
                            policy.planName,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 10,
                              height: 1.2,
                              color: AppColors.onAccent.withValues(alpha: .85),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    const Icon(Icons.contactless, color: AppColors.onAccent),
                    const SizedBox(width: 6),
                    Container(
                      width: 28,
                      height: 20,
                      decoration: BoxDecoration(
                        color: AppColors.welfareAmber,
                        borderRadius: BorderRadius.circular(4),
                        border: Border.all(
                          color: AppColors.onAccent.withValues(alpha: .3),
                        ),
                      ),
                    ),
                  ],
                ),
                const Spacer(),
                Text(
                  policy.policyNumber,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: mono(16, FontWeight.w600, AppColors.onAccent),
                ),
                const Spacer(),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'INSURED MEMBER',
                            style: mono(8, FontWeight.w600, AppColors.onAccent),
                          ),
                          Text(
                            policy.policyHolderName,
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: AppColors.onAccent,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          'SUM INSURED (entered)',
                          style: mono(8, FontWeight.w600, AppColors.onAccent),
                        ),
                        Text(
                          policy.sumInsured,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: AppColors.onAccent,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  'Valid till ${policy.validTillFormatted} • ${policy.daysLeft(now)} days left',
                  style: const TextStyle(
                    fontSize: 9,
                    color: AppColors.onAccent,
                  ),
                ),
                const SizedBox(height: 10),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}

/// DigitalInsuranceECardModal, HealthInsuranceVaultView.swift:439-482.
class InsuranceECard extends StatelessWidget {
  const InsuranceECard({super.key, required this.policy});
  final HealthInsurancePolicy policy;
  @override
  Widget build(BuildContext context) => ReferenceSheet(
    title: 'Policy Reference',
    icon: Icons.shield,
    accent: AppColors.cyberCyan,
    child: ListView(
      padding: const EdgeInsets.all(20),
      children: [
        const SectionLabel(
          'SAVED REFERENCE • NOT PROOF OF COVER',
          color: AppColors.cyberCyan,
        ),
        const SizedBox(height: 16),
        SizedBox(
          height: 210,
          child: InsuranceReferenceCard(
            policy: policy,
            now: context.read<AppStore>().now,
          ),
        ),
        const SizedBox(height: 24),
        const Icon(Icons.qr_code, size: 120),
        const SizedBox(height: 8),
        const Text(
          'QR illustration only — not a scannable code',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 12),
        ),
        const SizedBox(height: 12),
        Text('Policy: ${policy.policyNumber}', textAlign: TextAlign.center),
        const SizedBox(height: 14),
        const ReviewText(
          'No insurer verification or hospital approval is performed.',
        ),
      ],
    ),
  );
}

/// AddNewInsurancePolicySheet, HealthInsuranceVaultView.swift:485-end.
class AddPolicySheet extends StatefulWidget {
  const AddPolicySheet({super.key});
  @override
  State<AddPolicySheet> createState() => _AddPolicySheetState();
}

class _AddPolicySheetState extends State<AddPolicySheet> {
  final fields = <String, TextEditingController>{
    for (final entry in {
      'insurer': '',
      'number': '',
      'plan': '',
      'holder': '',
      'sum': '₹10,00,000',
      'tpa': '',
      'tpaId': '',
      'phone': '',
      'hospitals': '12000',
      'room': 'Single Private A/C Room',
      'copay': '0%',
      'members': 'Self, Spouse, Children',
    }.entries)
      entry.key: TextEditingController(text: entry.value),
  };
  String theme = 'Sky Blue';
  bool invalid = false;
  static const themes = {
    'Sky Blue': '0284C7',
    'Purple': '7C3AED',
    'Emerald': '059669',
    'Crimson': 'DC2626',
    'Amber': 'EA580C',
  };
  @override
  void dispose() {
    for (final c in fields.values) {
      c.dispose();
    }
    super.dispose();
  }

  String text(String key, [String fallback = '']) =>
      fields[key]!.text.trim().isEmpty ? fallback : fields[key]!.text.trim();
  void _save() {
    final network = int.tryParse(text('hospitals', '10000'));
    if (text('insurer').isEmpty ||
        text('number').isEmpty ||
        text('holder').isEmpty ||
        network == null ||
        network < 0) {
      setState(() => invalid = true);
      return;
    }
    final store = context.read<AppStore>();
    final members = text('members')
        .split(',')
        .map((m) => m.trim())
        .where((m) => m.isNotEmpty)
        .toList();
    store.addInsurancePolicy(
      HealthInsurancePolicy(
        insurerName: text('insurer'),
        policyNumber: text('number'),
        planName: text('plan', 'Standard Mediclaim'),
        policyHolderName: text('holder'),
        sumInsured: text('sum', '₹10,00,000'),
        remainingBalance: text('sum', '₹10,00,000'),
        validFrom: store.now.subtract(const Duration(days: 90)),
        validTill: store.now.add(const Duration(days: 275)),
        tpaName: text('tpa', 'In-House Cashless Desk'),
        tpaIdNumber: text('tpaId').isEmpty
            ? store.newInsuranceTpaId()
            : text('tpaId'),
        cashlessHelpline: text('phone', '1800 425 2255'),
        networkHospitalsCount: network,
        coveredMembers: members.isEmpty ? [text('holder')] : members,
        roomRentLimit: text('room', 'Single Private Room'),
        copayPercentage: text('copay', '0%'),
        cardColorHex: themes[theme]!,
      ),
    );
    Navigator.pop(context);
  }

  Widget field(String key, String hint) => TextField(
    key: Key('policy-$key'),
    controller: fields[key],
    keyboardType: key == 'hospitals'
        ? TextInputType.number
        : key == 'phone'
        ? TextInputType.phone
        : TextInputType.text,
    style: const TextStyle(fontSize: 16),
    decoration: plainFieldDecoration(hint),
  );
  @override
  Widget build(BuildContext context) => SizedBox(
    height: MediaQuery.sizeOf(context).height * .94,
    child: IosSheetScaffold(
      title: 'Add Insurance',
      leading: SheetPillButton(
        label: 'Cancel',
        onTap: () => Navigator.pop(context),
      ),
      trailing: SheetPillButton(
        label: 'Save Policy',
        color: AppColors.primaryRed,
        fontSize: 13,
        onTap: _save,
      ),
      child: ListView(
        padding: const EdgeInsets.only(top: 8, bottom: 24),
        children: [
          FormSection(
            header: 'Insurance Company & Plan',
            children: [
              field('insurer', 'Insurer (e.g. Star Health / HDFC ERGO)'),
              field('number', 'Policy Number'),
              field('plan', 'Plan Name'),
              field('holder', 'Primary Insured Member Name'),
              field('sum', 'Sum Insured'),
            ],
          ),
          if (invalid)
            const Padding(
              padding: EdgeInsets.fromLTRB(32, 0, 32, 14),
              child: Text(
                'Enter insurer, policy number, holder and a valid hospital count.',
                style: TextStyle(fontSize: 13, color: AppColors.primaryRed),
              ),
            ),
          FormSection(
            header: 'TPA & Cashless Details',
            children: [
              field('tpa', 'TPA Name'),
              field('tpaId', 'TPA Member ID'),
              field('phone', 'Helpline Number'),
              field('hospitals', 'Network Hospitals Count'),
              field('room', 'Room Rent Terms'),
              field('copay', 'Copay'),
            ],
          ),
          FormSection(
            header: 'Members & Card Theme',
            children: [
              field('members', 'Members (comma separated)'),
              Row(
                children: [
                  const Expanded(child: Text('Card Color Theme')),
                  PopupChoice(
                    value: theme,
                    values: themes.keys.toList(),
                    onSelected: (v) => setState(() => theme = v),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    ),
  );
}
