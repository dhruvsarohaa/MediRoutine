import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/api/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../health/health_check_screen.dart';
import '../profile/preferences_card.dart';

/// Honest placeholder for a tab whose screen is ported in a later slice.
class PendingTab extends StatelessWidget {
  const PendingTab({
    super.key,
    required this.title,
    required this.icon,
    required this.slice,
    required this.swiftFile,
  });

  final String title;
  final IconData icon;
  final String slice;
  final String swiftFile;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    return ColoredBox(
      color: p.screen,
      child: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(32, 0, 32, 120),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  icon,
                  size: 48,
                  color: AppColors.primaryRed.withValues(alpha: 0.8),
                ),
                const SizedBox(height: 16),
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                    color: p.text,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Being ported in slice $slice\n($swiftFile)',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 14, color: p.secondary),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Profile tab until S7: the real Preferences card (dark mode, language) + a developer link to the
/// Phase 3 backend check.
class ProfilePendingTab extends StatelessWidget {
  const ProfilePendingTab({super.key});

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    return ColoredBox(
      color: p.screen,
      child: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(0, 24, 0, 120),
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Text(
                'Profile',
                style: TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.bold,
                  color: p.text,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
              child: Text(
                'Full Profile (telemetry, account & care) is ported in slice S7.',
                style: TextStyle(fontSize: 13, color: p.secondary),
              ),
            ),
            const PreferencesCard(),
            const SizedBox(height: 24),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              // Own Material so the tile's background and ink are not hidden by the ColoredBox above.
              child: Material(
                color: p.card,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18),
                ),
                clipBehavior: Clip.antiAlias,
                child: ListTile(
                  key: const Key('dev-backend-check'),
                  leading: const Icon(
                    Icons.dns_outlined,
                    color: AppColors.cyberCyan,
                  ),
                  title: Text(
                    'Developer: backend check',
                    style: TextStyle(color: p.text),
                  ),
                  subtitle: Text(
                    'Not in the iOS app; Phase 3 test screen',
                    style: TextStyle(color: p.secondary),
                  ),
                  trailing: Icon(Icons.chevron_right, color: p.secondary),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) =>
                          HealthCheckScreen(api: context.read<ApiClient>()),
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
}
