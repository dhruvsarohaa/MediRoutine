import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/sheet_scaffold.dart';
import '../../core/widgets/form_section.dart';
import '../../core/widgets/pill_button.dart';
import '../../models/family_member.dart';
import '../../store/app_store.dart';

/// Family list (Views/FamilySyncView.swift:3-204).
class FamilyScreen extends StatelessWidget {
  const FamilyScreen({super.key, this.launcher});
  final Future<bool> Function(Uri)? launcher;

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final p = Palette.of(context);
    return SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 130),
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Row(
              children: [
                PillButton(
                  label: 'Profile',
                  icon: Icons.chevron_left,
                  foreground: AppColors.primaryRed,
                  background: AppColors.primaryRed.withValues(alpha: .12),
                  onTap: () => store.selectedTab = 6,
                ),
                const SizedBox(width: 38),
                PillButton(
                  label: 'OTP Link',
                  icon: Icons.key,
                  foreground: AppColors.cyberCyan,
                  background: AppColors.cyberCyan.withValues(alpha: .15),
                  onTap: () => showIosSheet(context, (_) => const _OtpSheet()),
                ),
                const SizedBox(width: 8),
                PillButton(
                  label: 'Add',
                  icon: Icons.person_add_alt_1,
                  foreground: Colors.white,
                  gradient: AppColors.heroRedGradient,
                  shadow: AppColors.primaryRed.withValues(alpha: .35),
                  onTap: () =>
                      showIosSheet(context, (_) => const _MemberSheet()),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              Flexible(
                child: Text(
                  store.tr('Family Members'),
                  style: const TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                width: 8,
                height: 8,
                decoration: const BoxDecoration(
                  color: AppColors.cyberCyan,
                  shape: BoxShape.circle,
                ),
              ),
            ],
          ),
          Text(
            store.tr('Connect. Care. Together.'),
            style: TextStyle(color: p.secondary),
          ),
          const SizedBox(height: 22),
          for (final member in store.familyMembers) ...[
            Container(
              margin: const EdgeInsets.only(bottom: 14),
              decoration: liquidGlassDecoration(dark: p.isDark, elevation: 2),
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) =>
                        _MemberProfile(id: member.id, launcher: launcher),
                  ),
                ),
                onLongPress: () => showDialog<void>(
                  context: context,
                  builder: (ctx) => AlertDialog(
                    title: const Text('Remove member?'),
                    content: Text(member.displayNameWithRelation),
                    actions: [
                      PillButton(
                        label: 'Cancel',
                        foreground: p.text,
                        background: p.card,
                        onTap: () => Navigator.pop(ctx),
                      ),
                      PillButton(
                        label: 'Remove',
                        foreground: AppColors.primaryRed,
                        background: p.card,
                        onTap: () {
                          store.deleteFamilyMember(member.id);
                          Navigator.pop(ctx);
                        },
                      ),
                    ],
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      CircleAvatar(
                        backgroundColor: AppColors.fromHex(
                          member.avatarColorHex,
                        ).withValues(alpha: .18),
                        child: Icon(
                          Icons.account_circle,
                          color: AppColors.fromHex(member.avatarColorHex),
                          size: 30,
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              member.displayNameWithRelation,
                              style: const TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            Text(
                              member.subtitle,
                              style: TextStyle(
                                fontSize: 13,
                                color: p.secondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (member.phoneNumber.isNotEmpty)
                        CircleAction(
                          label: 'Call ${member.name}',
                          color: AppColors.neonGreen,
                          foreground: Colors.white,
                          icon: Icons.phone,
                          onTap: () => _contact(
                            context,
                            'tel',
                            member.phoneNumber,
                            launcher,
                          ),
                        ),
                      const SizedBox(width: 10),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.neonGreen.withValues(alpha: .14),
                          borderRadius: BorderRadius.circular(100),
                        ),
                        child: Text(
                          '${member.medicationsCount} meds',
                          style: const TextStyle(
                            color: AppColors.neonGreen,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      const Icon(Icons.chevron_right),
                    ],
                  ),
                ),
              ),
            ),
          ],
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: AppColors.neonGreen.withValues(alpha: .1),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: AppColors.neonGreen.withValues(alpha: .3),
              ),
            ),
            child: Row(
              children: [
                CircleAvatar(
                  backgroundColor: AppColors.neonGreen.withValues(alpha: .18),
                  child: const Icon(
                    Icons.verified_user,
                    color: AppColors.neonGreen,
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Family members',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                      ),
                      Text(
                        'Saved on this device',
                        style: TextStyle(color: p.secondary, fontSize: 13),
                      ),
                    ],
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

Future<void> _contact(
  BuildContext context,
  String scheme,
  String phone,
  Future<bool> Function(Uri)? launcher,
) async {
  final uri = Uri(scheme: scheme, path: phone.replaceAll(' ', ''));
  try {
    if (await (launcher ?? launchUrl)(uri)) return;
  } catch (_) {
    /* Show a fallback below. */
  }
  if (context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Unable to open $scheme for $phone')),
    );
  }
}

/// Family member profile (Views/FamilyMemberProfileView.swift:3-210).
class _MemberProfile extends StatefulWidget {
  const _MemberProfile({required this.id, this.launcher});
  final String id;
  final Future<bool> Function(Uri)? launcher;
  @override
  State<_MemberProfile> createState() => _MemberProfileState();
}

class _MemberProfileState extends State<_MemberProfile> {
  bool meds = false;
  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final matches = store.familyMembers.where((m) => m.id == widget.id);
    if (matches.isEmpty) {
      return const Scaffold(body: Center(child: Text('Member removed')));
    }
    final m = matches.first;
    final memberMeds = store.medicines.where(
      (med) =>
          med.assignedMemberName == m.name || med.assignedMemberName == 'All',
    );
    return Scaffold(
      appBar: AppBar(title: const Text('Family Member')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          CircleAvatar(
            radius: 45,
            backgroundColor: AppColors.fromHex(m.avatarColorHex),
            child: const Icon(Icons.person, color: Colors.white, size: 46),
          ),
          const SizedBox(height: 12),
          Text(
            m.displayNameWithRelation,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w900),
          ),
          Text(m.subtitle, textAlign: TextAlign.center),
          Text(m.phoneNumber, textAlign: TextAlign.center),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              PillButton(
                label: 'Call',
                icon: Icons.phone,
                foreground: Colors.white,
                background: AppColors.neonGreen,
                onTap: () =>
                    _contact(context, 'tel', m.phoneNumber, widget.launcher),
              ),
              const SizedBox(width: 16),
              PillButton(
                label: 'Message',
                icon: Icons.message,
                foreground: Colors.white,
                background: AppColors.cyberCyan,
                onTap: () =>
                    _contact(context, 'sms', m.phoneNumber, widget.launcher),
              ),
            ],
          ),
          Row(
            children: [
              Expanded(
                child: PillButton(
                  label: 'Health Telemetry',
                  foreground: Palette.of(context).text,
                  background: !meds
                      ? Palette.of(context).card
                      : Palette.of(context).screen,
                  onTap: () => setState(() => meds = false),
                ),
              ),
              Expanded(
                child: PillButton(
                  label: 'Medications',
                  foreground: Palette.of(context).text,
                  background: meds
                      ? Palette.of(context).card
                      : Palette.of(context).screen,
                  onTap: () => setState(() => meds = true),
                ),
              ),
            ],
          ),
          if (meds) ...[
            if (memberMeds.isEmpty)
              const Text('No specific medications assigned to this member.'),
            for (final med in memberMeds)
              _ProfileRow(
                title: med.name,
                subtitle: med.doseDescription,
                trailing: '${med.stockCount} left',
              ),
          ] else ...[
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 8),
              child: Text(
                'Example readings only — not this member’s measurements',
              ),
            ),
            for (final item in [
              ('Blood Pressure', '118/76 mmHg', 'Optimal'),
              ('Heart Rate', '74 bpm', 'Normal'),
              ('Blood Sugar', '92 mg/dL', 'Normal'),
            ])
              Container(
                margin: const EdgeInsets.only(bottom: 12),
                decoration: liquidGlassDecoration(
                  dark: Palette.of(context).isDark,
                ),
                child: _ProfileRow(
                  title: item.$1,
                  subtitle: item.$2,
                  trailing: '${item.$3} (demo)',
                ),
              ),
            _ProfileRow(
              title: 'Primary Condition',
              subtitle: m.primaryCondition,
            ),
            _ProfileRow(
              title: 'Clinical Notes',
              subtitle: m.notes.isEmpty
                  ? 'No special precautions registered'
                  : m.notes,
            ),
          ],
          PillButton(
            label: 'Edit Profile',
            foreground: Colors.white,
            gradient: AppColors.heroRedGradient,
            onTap: () => showIosSheet(context, (_) => _MemberSheet(member: m)),
          ),
        ],
      ),
    );
  }
}

class _ProfileRow extends StatelessWidget {
  const _ProfileRow({
    required this.title,
    required this.subtitle,
    this.trailing,
  });
  final String title, subtitle;
  final String? trailing;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(16),
    child: Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
              Text(subtitle),
            ],
          ),
        ),
        if (trailing != null)
          Text(
            trailing!,
            style: TextStyle(color: Palette.of(context).secondary),
          ),
      ],
    ),
  );
}

/// Add/edit forms (FamilySyncView.swift:207-275; FamilyMemberProfileView.swift:259-310).
class _MemberSheet extends StatefulWidget {
  const _MemberSheet({this.member});
  final FamilyMember? member;
  @override
  State<_MemberSheet> createState() => _MemberSheetState();
}

class _MemberSheetState extends State<_MemberSheet> {
  late final name = TextEditingController(text: widget.member?.name ?? '');
  late final age = TextEditingController(text: '${widget.member?.age ?? 45}');
  late final phone = TextEditingController(
    text: widget.member?.phoneNumber ?? '+91 98765 43210',
  );
  late final condition = TextEditingController(
    text: widget.member?.primaryCondition ?? 'General Wellness',
  );
  late final notes = TextEditingController(text: widget.member?.notes ?? '');
  String relation = 'Mother';
  bool submitted = false;
  @override
  void dispose() {
    name.dispose();
    age.dispose();
    phone.dispose();
    condition.dispose();
    notes.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizedBox(
    height: MediaQuery.sizeOf(context).height * .9,
    child: IosSheetScaffold(
      title: widget.member == null ? 'Add Family Member' : 'Edit Profile',
      leading: SheetPillButton(
        label: 'Cancel',
        onTap: () => Navigator.pop(context),
      ),
      trailing: SheetPillButton(
        label: 'Save',
        color: AppColors.primaryRed,
        onTap: () {
          final a = int.tryParse(age.text);
          setState(() => submitted = true);
          if (name.text.trim().isEmpty ||
              a == null ||
              a < 0 ||
              a > 120 ||
              !RegExp(r'^\+?[0-9 ()-]{7,20}$').hasMatch(phone.text.trim()) ||
              phone.text.replaceAll(RegExp(r'\D'), '').length < 7) {
            return;
          }
          final store = context.read<AppStore>();
          final m = widget.member;
          if (m == null) {
            store.addFamilyMember(
              name: name.text.trim(),
              relation: relation,
              age: a,
              condition: condition.text,
              phone: phone.text,
            );
          } else {
            m.name = name.text.trim();
            m.phoneNumber = phone.text;
            m.primaryCondition = condition.text;
            m.notes = notes.text;
            store.updateFamilyMember(m);
          }
          Navigator.pop(context);
        },
      ),
      child: ListView(
        padding: const EdgeInsets.only(top: 8, bottom: 24),
        children: [
          FormSection(
            header: 'Personal Details',
            children: [
              TextField(
                controller: name,
                decoration: InputDecoration(
                  labelText: 'Full Name',
                  border: InputBorder.none,
                  errorText: submitted && name.text.trim().isEmpty
                      ? 'Enter a name'
                      : null,
                ),
              ),
              if (widget.member == null) ...[
                Row(
                  children: [
                    const Expanded(child: Text('Relationship')),
                    DropdownButton<String>(
                      value: relation,
                      items:
                          [
                                'Father',
                                'Mother',
                                'Spouse',
                                'Child',
                                'Brother',
                                'Sister',
                                'Grandparent',
                              ]
                              .map(
                                (e) =>
                                    DropdownMenuItem(value: e, child: Text(e)),
                              )
                              .toList(),
                      onChanged: (v) => setState(() => relation = v!),
                    ),
                  ],
                ),
                TextField(
                  controller: age,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    labelText: 'Age',
                    border: InputBorder.none,
                    errorText:
                        submitted &&
                            (int.tryParse(age.text) == null ||
                                int.parse(age.text) < 0 ||
                                int.parse(age.text) > 120)
                        ? 'Enter an age from 0 to 120'
                        : null,
                  ),
                ),
              ],
              TextField(
                controller: phone,
                keyboardType: TextInputType.phone,
                decoration: InputDecoration(
                  labelText: 'Phone Number',
                  border: InputBorder.none,
                  errorText:
                      submitted &&
                          (!RegExp(r'^\+?[0-9 ()-]{7,20}$')
                                  .hasMatch(phone.text.trim()) ||
                              phone.text.replaceAll(RegExp(r'\D'), '').length <
                                  7)
                      ? 'Enter a valid phone number'
                      : null,
                ),
              ),
            ],
          ),
          FormSection(
            header: 'Medical Conditions & Profile',
            children: [
              TextField(
                controller: condition,
                decoration: const InputDecoration(
                  labelText: 'Primary Condition',
                  border: InputBorder.none,
                ),
              ),
              if (widget.member != null)
                TextField(
                  controller: notes,
                  decoration: const InputDecoration(
                    labelText: 'Medical Notes',
                    border: InputBorder.none,
                  ),
                ),
            ],
          ),
        ],
      ),
    ),
  );
}

/// Static pairing demonstration (FamilySyncView.swift:278-585).
class _OtpSheet extends StatefulWidget {
  const _OtpSheet();
  @override
  State<_OtpSheet> createState() => _OtpSheetState();
}

class _OtpSheetState extends State<_OtpSheet> {
  bool sharing = false;
  String relation = 'Mother';
  final digits = '782904'
      .split('')
      .map((d) => TextEditingController(text: d))
      .toList();
  @override
  void dispose() {
    for (final digit in digits) {
      digit.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizedBox(
    height: MediaQuery.sizeOf(context).height * .9,
    child: IosSheetScaffold(
      title: 'Family Sync OTP Link',
      titleIcon: const Icon(Icons.key, color: AppColors.cyberCyan, size: 20),
      leading: SheetPillButton(
        label: 'Close',
        color: AppColors.cyberCyan,
        onTap: () => Navigator.pop(context),
      ),
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const Text('DEMO: codes do not link devices or send data.'),
          Container(
            decoration: BoxDecoration(
              color: Palette.of(context).secondary.withValues(alpha: .1),
              borderRadius: BorderRadius.circular(30),
            ),
            child: Row(
              children: [
                Expanded(
                  child: PillButton(
                    label: 'Pair with OTP',
                    foreground: Palette.of(context).text,
                    background: sharing
                        ? Palette.of(context).screen
                        : Palette.of(context).card,
                    onTap: () => setState(() => sharing = false),
                  ),
                ),
                Expanded(
                  child: PillButton(
                    label: 'Share My OTP',
                    foreground: Palette.of(context).text,
                    background: sharing
                        ? Palette.of(context).card
                        : Palette.of(context).screen,
                    onTap: () => setState(() => sharing = true),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 22),
          Text(
            sharing ? 'Demo code' : 'Enter 6-Digit Family Link Code',
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 20),
          if (sharing)
            const Text(
              '841-209',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold),
            )
          else
            Row(
              children: [
                for (var i = 0; i < 6; i++)
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: TextField(
                        key: Key('otp-digit-$i'),
                        controller: digits[i],
                        keyboardType: TextInputType.number,
                        maxLength: 1,
                        textAlign: TextAlign.center,
                        decoration: InputDecoration(
                          counterText: '',
                          filled: true,
                          fillColor: Palette.of(context).field,
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide(color: AppColors.cyberCyan),
                          ),
                        ),
                        style: const TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          const SizedBox(height: 24),
          if (!sharing) ...[
            Container(
              padding: const EdgeInsets.all(16),
              decoration: liquidGlassDecoration(
                dark: Palette.of(context).isDark,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const TextField(
                    decoration: InputDecoration(
                      labelText: 'Family member name',
                    ),
                  ),
                  const SizedBox(height: 16),
                  DropdownButton<String>(
                    value: relation,
                    items:
                        [
                              'Mother',
                              'Father',
                              'Spouse',
                              'Child',
                              'Grandparent',
                              'Brother',
                              'Sister',
                              'Guardian',
                            ]
                            .map(
                              (value) => DropdownMenuItem(
                                value: value,
                                child: Text(value),
                              ),
                            )
                            .toList(),
                    onChanged: (value) => setState(() => relation = value!),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            PillButton(
              label: 'Verify & Pair Device',
              foreground: Colors.white,
              background: AppColors.cyberCyan,
              padding: const EdgeInsets.symmetric(vertical: 16),
              onTap: () => ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Demo only: no device was paired.'),
                ),
              ),
            ),
          ],
          const SizedBox(height: 24),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: liquidGlassDecoration(dark: Palette.of(context).isDark),
            child: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Family link demonstration',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                SizedBox(height: 8),
                Text(
                  'This demonstration does not verify a code, synchronize records, send alerts, or connect caregivers.',
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}
