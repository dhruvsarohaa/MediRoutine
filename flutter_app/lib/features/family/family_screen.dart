import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/sheet_scaffold.dart';
import '../../core/widgets/form_section.dart';
import '../../core/widgets/pill_button.dart';
import '../../models/family_member.dart';
import '../../store/app_store.dart';
import 'family_sync_sheet.dart';

InputDecoration _plainInput(String hint) => InputDecoration(
  hintText: hint,
  border: InputBorder.none,
  enabledBorder: InputBorder.none,
  focusedBorder: InputBorder.none,
  disabledBorder: InputBorder.none,
  errorBorder: InputBorder.none,
  focusedErrorBorder: InputBorder.none,
  isDense: true,
  contentPadding: EdgeInsets.zero,
);

class _RelationPicker extends StatelessWidget {
  const _RelationPicker({required this.value, required this.onChanged});
  final String value;
  final ValueChanged<String> onChanged;
  @override
  Widget build(BuildContext context) => PopupMenuButton<String>(
    onSelected: onChanged,
    itemBuilder: (_) => [
      for (final r in [
        'Mother',
        'Father',
        'Spouse',
        'Child',
        'Grandparent',
        'Brother',
        'Sister',
        'Guardian',
      ])
        PopupMenuItem(value: r, child: Text(r)),
    ],
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          value,
          style: TextStyle(fontSize: 17, color: Palette.of(context).secondary),
        ),
        const SizedBox(width: 4),
        Icon(Icons.unfold_more, size: 18, color: Palette.of(context).secondary),
      ],
    ),
  );
}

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
                    fontWeight: FontWeight.w600,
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
          const FamilySyncCard(),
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
                    content: Text(store.memberLabel(member)),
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
                              store.memberLabel(member),
                              style: const TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w600,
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
                            fontWeight: FontWeight.w600,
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
                          fontWeight: FontWeight.w600,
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
            context.read<AppStore>().memberLabel(m),
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w600),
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
              Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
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

  Widget _validation(String text) => Text(
    text,
    style: const TextStyle(color: AppColors.primaryRed, fontSize: 13),
  );
  Widget _memberInput(
    TextEditingController controller,
    String hint,
    String fieldKey, {
    TextInputType? keyboard,
  }) => TextField(
    key: Key(fieldKey),
    controller: controller,
    keyboardType: keyboard,
    style: TextStyle(fontSize: 17, color: Palette.of(context).text),
    decoration: _plainInput(hint),
  );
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
            preserveHeaderCase: true,
            radius: 24,
            headerStyle: mono(
              12,
              FontWeight.w600,
              Palette.of(context).secondary,
            ),
            children: [
              _memberInput(name, 'Full Name', 'member-name'),
              if (widget.member == null) ...[
                Row(
                  children: [
                    const Expanded(child: Text('Relationship')),
                    _RelationPicker(
                      value: relation,
                      onChanged: (v) => setState(() => relation = v),
                    ),
                  ],
                ),
                _memberInput(
                  age,
                  'Age',
                  'member-age',
                  keyboard: TextInputType.number,
                ),
              ],
              _memberInput(
                phone,
                'Phone Number',
                'member-phone',
                keyboard: TextInputType.phone,
              ),
            ],
          ),
          if (submitted)
            Padding(
              padding: const EdgeInsets.fromLTRB(32, 0, 32, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (name.text.trim().isEmpty) _validation('Enter a name'),
                  if (int.tryParse(age.text) == null ||
                      (int.tryParse(age.text) ?? -1) < 0 ||
                      (int.tryParse(age.text) ?? 121) > 120)
                    _validation('Enter an age from 0 to 120'),
                  if (!RegExp(r'^\+?[0-9 ()-]{7,20}$')
                          .hasMatch(phone.text.trim()) ||
                      phone.text.replaceAll(RegExp(r'\D'), '').length < 7)
                    _validation('Enter a valid phone number'),
                ],
              ),
            ),
          FormSection(
            header: 'Medical Conditions & Profile',
            preserveHeaderCase: true,
            radius: 24,
            headerStyle: mono(
              12,
              FontWeight.w600,
              Palette.of(context).secondary,
            ),
            children: [
              _memberInput(condition, 'Primary Condition', 'member-condition'),
              if (widget.member != null)
                _memberInput(notes, 'Medical Notes', 'member-notes'),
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

  Widget _label(String text) => Text(
    text,
    style: mono(10, FontWeight.w600, Palette.of(context).secondary),
  );
  Widget _greyBox(Widget child) => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: Palette.of(context).secondary.withValues(alpha: .08),
      borderRadius: BorderRadius.circular(12),
    ),
    child: child,
  );
  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    return SizedBox(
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
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          children: [
            Container(
              height: 32,
              padding: const EdgeInsets.all(2),
              decoration: BoxDecoration(
                color: p.secondary.withValues(alpha: .12),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Row(
                children: [
                  for (final item in [
                    (false, 'Pair with OTP'),
                    (true, 'Share My OTP'),
                  ])
                    Expanded(
                      child: Semantics(
                        button: true,
                        selected: sharing == item.$1,
                        child: GestureDetector(
                          onTap: () => setState(() => sharing = item.$1),
                          child: Container(
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: sharing == item.$1 ? p.card : null,
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              item.$2,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: sharing == item.$1
                                    ? FontWeight.w600
                                    : FontWeight.w500,
                                color: p.text,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Text(
              'DEMO: no codes are verified, nothing is linked or sent',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, color: p.secondary),
            ),
            const SizedBox(height: 18),
            Text(
              sharing ? 'Demo code' : 'Enter 6-Digit Family Link Code',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: p.text,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              sharing ? 'Static example code for this demonstration.' : 'Enter the 6-digit sync code displayed on your family member\'s MediRoutine app.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: p.secondary),
            ),
            const SizedBox(height: 18),
            if (sharing)
              const Text(
                '841-209',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 28, fontWeight: FontWeight.w600),
              )
            else
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var i = 0; i < 6; i++)
                    Flexible(
                      child: Container(
                        width: 44,
                        height: 52,
                        margin: const EdgeInsets.symmetric(horizontal: 4),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: p.field,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: AppColors.cyberCyan.withValues(alpha: .4),
                            width: 1.5,
                          ),
                        ),
                        child: TextField(
                          key: Key('otp-digit-$i'),
                          controller: digits[i],
                          keyboardType: TextInputType.number,
                          maxLength: 1,
                          textAlign: TextAlign.center,
                          decoration: _plainInput('').copyWith(counterText: ''),
                          style: mono(22, FontWeight.w600, p.text),
                        ),
                      ),
                    ),
                ],
              ),
            const SizedBox(height: 18),
            if (!sharing) ...[
              Container(
                padding: const EdgeInsets.all(16),
                decoration: liquidGlassDecoration(
                  dark: p.isDark,
                  radius: 16,
                  elevation: 2,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _label('FAMILY MEMBER NAME'),
                    const SizedBox(height: 5),
                    _greyBox(
                      TextField(
                        key: const Key('otp-name'),
                        decoration: _plainInput('e.g. Sarita Devi'),
                        style: TextStyle(fontSize: 14, color: p.text),
                      ),
                    ),
                    const SizedBox(height: 14),
                    _label('RELATIONSHIP'),
                    const SizedBox(height: 5),
                    _greyBox(
                      _RelationPicker(
                        value: relation,
                        onChanged: (v) => setState(() => relation = v),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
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
            const SizedBox(height: 20),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: liquidGlassDecoration(
                dark: p.isDark,
                radius: 18,
                elevation: 2,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.verified_user,
                        size: 20,
                        color: AppColors.neonGreen,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Family link demonstration',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: p.text,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  for (final text in [
                    'DEMO: no codes are verified, nothing is linked or sent',
                    'Codes shown here are static examples.',
                    'No caregiver alerts or emergency messages are sent.',
                    'Health records are not synchronized.',
                  ])
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '\u2022  ',
                            style: TextStyle(color: p.secondary),
                          ),
                          Expanded(
                            child: Text(
                              text,
                              style: TextStyle(
                                fontSize: 12,
                                color: p.secondary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
