import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/sync/sync_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/pill_button.dart';
import '../../core/widgets/sheet_scaffold.dart';
import '../../store/app_store.dart';

/// The card on the Family screen: whether this phone shares with a family, and a way into the sheet.
class FamilySyncCard extends StatelessWidget {
  const FamilySyncCard({super.key});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final p = Palette.of(context);
    final sync = store.sync;
    final code = sync.familyCode;
    final (String title, String subtitle, Color color) = switch (sync.state) {
      SyncState.live => (
        'Family sync is on',
        'Code ${formatFamilyCode(code!)}',
        AppColors.neonGreen,
      ),
      SyncState.connecting => (
        'Family sync',
        'Connecting...',
        AppColors.cyberCyan,
      ),
      SyncState.offline => (
        'Family sync is offline',
        'Changes are kept and sent when you are back online',
        AppColors.electricAmber,
      ),
      SyncState.off => (
        'Family sync',
        'Share medicines and doses with your family',
        AppColors.cyberCyan,
      ),
    };
    return GestureDetector(
      key: const Key('family-sync-card'),
      behavior: HitTestBehavior.opaque,
      onTap: () => showIosSheet(context, (_) => const FamilySyncSheet()),
      child: Container(
        margin: const EdgeInsets.only(bottom: 14),
        padding: const EdgeInsets.all(14),
        decoration: liquidGlassDecoration(dark: p.isDark, elevation: 2),
        child: Row(
          children: [
            Icon(Icons.sync, color: color, size: 26),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    subtitle,
                    style: TextStyle(fontSize: 12, color: p.secondary),
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right, color: p.secondary),
          ],
        ),
      ),
    );
  }
}

/// Create a family and share the code, or join one with a code from the other phone.
class FamilySyncSheet extends StatefulWidget {
  const FamilySyncSheet({super.key});

  @override
  State<FamilySyncSheet> createState() => _FamilySyncSheetState();
}

class _FamilySyncSheetState extends State<FamilySyncSheet> {
  final _code = TextEditingController();
  late final _name = TextEditingController(
    text: context.read<AppStore>().userName,
  );
  bool _busy = false;
  bool _confirmLeave = false;
  String? _error;

  /// "Who is using this phone": kept on this phone only, so each family member sees their own name.
  Widget _nameField(Palette p) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        'YOUR NAME ON THIS PHONE',
        style: mono(10, FontWeight.w600, p.secondary),
      ),
      const SizedBox(height: 6),
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: p.field,
          borderRadius: BorderRadius.circular(12),
        ),
        child: TextField(
          key: const Key('family-your-name'),
          controller: _name,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration.collapsed(hintText: 'e.g. Sarita'),
          style: TextStyle(fontSize: 16, color: p.text),
        ),
      ),
      const SizedBox(height: 14),
    ],
  );

  String get _nameSaved => context.read<AppStore>().userName;

  /// Saves the typed name as this phone's user (not shared); false when it is empty.
  bool _saveName(AppStore store) {
    final name = _name.text.trim();
    if (name.isEmpty) {
      setState(
        () => _error = 'Enter your name so the family knows who you are.',
      );
      return false;
    }
    store.userName = name;
    return true;
  }

  @override
  void dispose() {
    _code.dispose();
    _name.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() job) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await job();
    } on SyncException catch (e) {
      _error = e.message;
    } on Object catch (e) {
      _error = 'Something went wrong: $e';
    }
    if (mounted) {
      setState(() {
        _busy = false;
        _confirmLeave = false;
      });
    }
  }

  Widget _section(Palette p, {required List<Widget> children}) => Container(
    margin: const EdgeInsets.only(bottom: 16),
    padding: const EdgeInsets.all(16),
    decoration: liquidGlassDecoration(dark: p.isDark, radius: 18, elevation: 2),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: children,
    ),
  );

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final p = Palette.of(context);
    final sync = store.sync;
    final inFamily = sync.familyCode != null;
    final error = _error ?? sync.lastError;
    return SizedBox(
      height: MediaQuery.sizeOf(context).height * .9,
      child: IosSheetScaffold(
        title: 'Family Sync',
        titleIcon: const Icon(Icons.sync, color: AppColors.cyberCyan, size: 20),
        leading: SheetPillButton(
          label: 'Close',
          color: AppColors.cyberCyan,
          onTap: () => Navigator.pop(context),
        ),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          children: [
            if (inFamily) ...[
              _section(
                p,
                children: [
                  Text(
                    'YOUR FAMILY CODE',
                    style: mono(10, FontWeight.w600, p.secondary),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          formatFamilyCode(sync.familyCode!),
                          key: const Key('family-code'),
                          style: mono(30, FontWeight.w600, p.text),
                        ),
                      ),
                      PillButton(
                        label: 'Copy',
                        icon: Icons.copy,
                        foreground: AppColors.cyberCyan,
                        background: AppColors.cyberCyan.withValues(alpha: .15),
                        onTap: () async {
                          await Clipboard.setData(
                            ClipboardData(text: sync.familyCode!),
                          );
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'On the other phone: open Family, tap Family sync and enter this code. '
                    'Its medicines, doses, family members and emergency contacts are then '
                    'replaced by this family\'s, and both phones stay in step.',
                    style: TextStyle(fontSize: 13, color: p.secondary),
                  ),
                ],
              ),
              _section(
                p,
                children: [
                  Text(
                    switch (sync.state) {
                      SyncState.live => 'Live: changes appear on the other phone within a second or two.',
                      SyncState.connecting => 'Connecting...',
                      _ => 'Offline: your changes are kept and sent when you are back online.',
                    },
                    key: const Key('family-sync-status'),
                    style: TextStyle(fontSize: 13, color: p.text),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    sync.lastReceived == null
                        ? 'No change from another phone since the app opened.'
                        : 'Last change from another phone: ${TimeOfDay.fromDateTime(sync.lastReceived!).format(context)}',
                    key: const Key('family-last-received'),
                    style: TextStyle(fontSize: 12, color: p.secondary),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Shared: medicines, today\'s doses (taken or skipped), family members and '
                    'emergency contacts. Not shared yet: vitals, documents, insurance, chats.',
                    style: TextStyle(fontSize: 12, color: p.secondary),
                  ),
                ],
              ),
              _section(
                p,
                children: [
                  _nameField(p),
                  PillButton(
                    key: const Key('family-save-name'),
                    label: 'Save my name',
                    foreground: AppColors.cyberCyan,
                    background: AppColors.cyberCyan.withValues(alpha: .15),
                    onTap: () {
                      if (_saveName(store)) {
                        store.ensureThisPhoneInFamily();
                        setState(() => _error = null);
                      }
                    },
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Each phone keeps its own name. The family sees "$_nameSaved took ..." '
                    'when you take a dose.',
                    style: TextStyle(fontSize: 12, color: p.secondary),
                  ),
                ],
              ),
              PillButton(
                key: const Key('family-leave'),
                label: _confirmLeave ? 'Tap again to leave' : 'Leave family',
                foreground: AppColors.primaryRed,
                background: AppColors.primaryRed.withValues(alpha: .12),
                padding: const EdgeInsets.symmetric(vertical: 16),
                onTap: () {
                  if (_busy) return;
                  if (!_confirmLeave) {
                    setState(() => _confirmLeave = true);
                    return;
                  }
                  _run(store.leaveFamily);
                },
              ),
            ] else ...[
              _section(p, children: [_nameField(p)]),
              _section(
                p,
                children: [
                  Text(
                    'Start a family',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                      color: p.text,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Uploads this phone\'s medicines, doses, family members and emergency '
                    'contacts to your private family space and gives you a code to share. '
                    'Only phones that enter the code can see them.',
                    style: TextStyle(fontSize: 13, color: p.secondary),
                  ),
                  const SizedBox(height: 14),
                  PillButton(
                    key: const Key('family-create'),
                    label: _busy ? 'Please wait...' : 'Create family',
                    foreground: Colors.white,
                    gradient: AppColors.heroRedGradient,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    onTap: () {
                      if (_busy || !_saveName(store)) return;
                      _run(() async {
                        await store.createFamily();
                        store.ensureThisPhoneInFamily();
                      });
                    },
                  ),
                ],
              ),
              _section(
                p,
                children: [
                  Text(
                    'Join a family',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                      color: p.text,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Enter the 8-character code from the other phone. This phone\'s medicines, '
                    'doses, family members and emergency contacts will be replaced by the family\'s.',
                    style: TextStyle(fontSize: 13, color: p.secondary),
                  ),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: p.field,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: TextField(
                      key: const Key('family-code-input'),
                      controller: _code,
                      textCapitalization: TextCapitalization.characters,
                      autocorrect: false,
                      decoration: const InputDecoration.collapsed(
                        hintText: 'ABCD-EFGH',
                      ),
                      style: mono(22, FontWeight.w600, p.text),
                    ),
                  ),
                  const SizedBox(height: 14),
                  PillButton(
                    key: const Key('family-join'),
                    label: _busy ? 'Please wait...' : 'Join family',
                    foreground: Colors.white,
                    background: AppColors.cyberCyan,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    onTap: () {
                      if (_busy || !_saveName(store)) return;
                      _run(() async {
                        await store.joinFamily(_code.text);
                        store.ensureThisPhoneInFamily();
                      });
                    },
                  ),
                ],
              ),
            ],
            if (error != null)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  error,
                  key: const Key('family-sync-error'),
                  style: const TextStyle(
                    fontSize: 13,
                    color: AppColors.primaryRed,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
