import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/sheet_scaffold.dart';
import '../../core/widgets/form_section.dart';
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
          Row(
            children: [
              TextButton(
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                ),
                onPressed: () => store.selectedTab = 6,
                child: const Text('‹ Profile'),
              ),
              const Spacer(),
              TextButton(
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                ),
                onPressed: () =>
                    showIosSheet(context, (_) => const _OtpSheet()),
                child: const Text('OTP Link'),
              ),
              FilledButton(
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                ),
                onPressed: () =>
                    showIosSheet(context, (_) => const _MemberSheet()),
                child: const Text('Add'),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Text(
            store.tr('Family Members'),
            style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w900),
          ),
          Text(
            store.tr('Connect. Care. Together.'),
            style: TextStyle(color: p.secondary),
          ),
          const SizedBox(height: 22),
          for (final member in store.familyMembers) ...[
            Container(
              margin: const EdgeInsets.only(bottom: 14),
              decoration: liquidGlassDecoration(dark: p.isDark),
              child: Material(
                color: Colors.transparent,
                child: ListTile(
                  contentPadding: const EdgeInsets.all(16),
                  leading: CircleAvatar(
                    backgroundColor: AppColors.fromHex(member.avatarColorHex)
                        .withValues(alpha: .18),
                    child: Icon(
                      Icons.account_circle,
                      color: AppColors.fromHex(member.avatarColorHex),
                      size: 30,
                    ),
                  ),
                  title: Text(
                    member.displayNameWithRelation,
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  subtitle: Text(member.subtitle),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (member.phoneNumber.isNotEmpty)
                        IconButton(
                          onPressed: () => _contact(
                            context,
                            'tel',
                            member.phoneNumber,
                            launcher,
                          ),
                          icon: const Icon(
                            Icons.phone,
                            color: AppColors.neonGreen,
                          ),
                        ),
                      Text(
                        '${member.medicationsCount} meds',
                        style: const TextStyle(
                          color: AppColors.neonGreen,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const Icon(Icons.chevron_right),
                    ],
                  ),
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
                        TextButton(
                          onPressed: () => Navigator.pop(ctx),
                          child: const Text('Cancel'),
                        ),
                        TextButton(
                          onPressed: () {
                            store.deleteFamilyMember(member.id);
                            Navigator.pop(ctx);
                          },
                          child: const Text('Remove'),
                        ),
                      ],
                    ),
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
            ),
            child: const Text(
              'Family members saved on this device',
              style: TextStyle(fontWeight: FontWeight.bold),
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
              TextButton.icon(
                onPressed: () =>
                    _contact(context, 'tel', m.phoneNumber, widget.launcher),
                icon: const Icon(Icons.phone),
                label: const Text('Call'),
              ),
              TextButton.icon(
                onPressed: () =>
                    _contact(context, 'sms', m.phoneNumber, widget.launcher),
                icon: const Icon(Icons.message),
                label: const Text('Message'),
              ),
            ],
          ),
          Row(
            children: [
              Expanded(
                child: TextButton(
                  onPressed: () => setState(() => meds = false),
                  child: const Text('Health Telemetry'),
                ),
              ),
              Expanded(
                child: TextButton(
                  onPressed: () => setState(() => meds = true),
                  child: const Text('Medications'),
                ),
              ),
            ],
          ),
          if (meds) ...[
            if (memberMeds.isEmpty)
              const Text('No specific medications assigned to this member.'),
            for (final med in memberMeds)
              ListTile(
                title: Text(med.name),
                subtitle: Text(med.doseDescription),
                trailing: Text('${med.stockCount} left'),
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
                child: Material(
                  color: Colors.transparent,
                  child: ListTile(
                    title: Text(item.$1),
                    subtitle: Text(item.$2),
                    trailing: Text('${item.$3} (demo)'),
                  ),
                ),
              ),
            ListTile(
              title: const Text('Primary Condition'),
              subtitle: Text(m.primaryCondition),
            ),
            ListTile(
              title: const Text('Clinical Notes'),
              subtitle: Text(
                m.notes.isEmpty ? 'No special precautions registered' : m.notes,
              ),
            ),
          ],
          FilledButton(
            onPressed: () =>
                showIosSheet(context, (_) => _MemberSheet(member: m)),
            child: const Text('Edit Profile'),
          ),
        ],
      ),
    );
  }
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
                            (e) => DropdownMenuItem(value: e, child: Text(e)),
                          )
                          .toList(),
                  onChanged: (v) => setState(() => relation = v!),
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
      leading: SheetPillButton(
        label: 'Close',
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
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: sharing
                          ? Colors.transparent
                          : Palette.of(context).card,
                      foregroundColor: Palette.of(context).text,
                      elevation: 0,
                    ),
                    onPressed: () => setState(() => sharing = false),
                    child: const Text('Pair with OTP'),
                  ),
                ),
                Expanded(
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: sharing
                          ? Palette.of(context).card
                          : Colors.transparent,
                      foregroundColor: Palette.of(context).text,
                      elevation: 0,
                    ),
                    onPressed: () => setState(() => sharing = true),
                    child: const Text('Share My OTP'),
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
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.cyberCyan,
                foregroundColor: Colors.white,
                minimumSize: const Size.fromHeight(48),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              onPressed: () => ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Demo only: no device was paired.'),
                ),
              ),
              child: const Text('Try pairing demo'),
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
