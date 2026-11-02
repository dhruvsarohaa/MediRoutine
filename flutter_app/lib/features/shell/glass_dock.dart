import 'dart:ui' show ImageFilter;

import 'package:material_ui/material_ui.dart';

import '../../core/platform/haptics.dart';
import '../../core/theme/app_theme.dart';

/// `LiquidGlassBottomDock` (Views/MainTabView.swift:117-177): Home, Schedule, [Scan], Doctors, Profile.
class GlassDock extends StatelessWidget {
  const GlassDock({
    super.key,
    required this.selectedTab,
    required this.onSelect,
    required this.onScan,
  });

  final int selectedTab;
  final ValueChanged<int> onSelect;
  final VoidCallback onScan;

  @override
  Widget build(BuildContext context) {
    final dark = Palette.of(context).isDark;
    const radius = 30.0;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.topCenter,
        children: [
          // 1. Dock bar with its glass background (:125-168, AppTheme.swift:139-205)
          DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(radius),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: dark ? 0.42 : 0.12),
                  blurRadius: 40,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(radius),
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
                child: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: dark
                        ? const Color(0xFF141A2A).withValues(alpha: 0.85)
                        : Colors.white.withValues(alpha: 0.82),
                    borderRadius: BorderRadius.circular(radius),
                    border: GradientBoxBorder.top(dark),
                  ),
                  child: Row(
                    children: [
                      _DockTab(
                        title: 'Home',
                        icon: Icons.home_rounded,
                        selected: selectedTab == 0,
                        onTap: () => onSelect(0),
                      ),
                      _DockTab(
                        title: 'Schedule',
                        icon: Icons.calendar_month_outlined,
                        selected: selectedTab == 1,
                        onTap: () => onSelect(1),
                      ),
                      const SizedBox(
                        width: 76,
                        height: 48,
                      ), // gap for the protruding Scan button (:145-146)
                      _DockTab(
                        title: 'Doctors',
                        icon: Icons.medical_services_outlined,
                        selected: selectedTab == 2 || selectedTab == 3,
                        onTap: () => onSelect(2),
                      ),
                      _DockTab(
                        title: 'Profile',
                        icon: Icons.account_circle,
                        selected:
                            selectedTab == 4 ||
                            selectedTab == 5 ||
                            selectedTab == 6,
                        onTap: () => onSelect(6),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          // 2. Centre Scan button on top of the dock, offset -22 (:171-172)
          Positioned(top: -22, child: _ScanButton(onTap: onScan)),
        ],
      ),
    );
  }
}

/// Dock rim: white highlight fading from the top edge (AppTheme.swift:147-160).
class GradientBoxBorder {
  static Border top(bool dark) => Border(
    top: BorderSide(
      color: Colors.white.withValues(alpha: dark ? 0.38 : 0.85),
      width: 1.2,
    ),
  );
}

/// `SleekDockTabButton` (MainTabView.swift:296-336).
class _DockTab extends StatelessWidget {
  const _DockTab({
    required this.title,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String title;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final color = selected ? AppColors.primaryRed : p.secondary;
    return Expanded(
      child: Semantics(
        button: true,
        selected: selected,
        label: title,
        child: GestureDetector(
          key: Key('dock-$title'),
          behavior: HitTestBehavior.opaque,
          onTap: () {
            Haptics.light();
            onTap();
          },
          child: SizedBox(
            height: 48,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                SizedBox(
                  height: 26,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      AnimatedScale(
                        scale: selected ? 1 : 0,
                        duration: const Duration(milliseconds: 320),
                        curve: Curves.easeOutBack,
                        child: Container(
                          width: 42,
                          height: 26,
                          decoration: BoxDecoration(
                            color: AppColors.primaryRed.withValues(
                              alpha: p.isDark ? 0.22 : 0.12,
                            ),
                            borderRadius: BorderRadius.circular(13),
                          ),
                        ),
                      ),
                      Icon(
                        icon,
                        size: 20,
                        color: color,
                        weight: selected ? 700 : 500,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  title,
                  maxLines: 1,
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: selected ? FontWeight.bold : FontWeight.w500,
                    color: color,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// `CenterScanButton` (MainTabView.swift:182-242): crimson orb in a glass collar, "Scan" label,
/// spring press (`ScanPressStyle`, :287-293).
class _ScanButton extends StatefulWidget {
  const _ScanButton({required this.onTap});

  final VoidCallback onTap;

  @override
  State<_ScanButton> createState() => _ScanButtonState();
}

class _ScanButtonState extends State<_ScanButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final dark = Palette.of(context).isDark;
    return Semantics(
      button: true,
      label: 'AI Scan', // :239
      child: GestureDetector(
        key: const Key('dock-scan'),
        onTapDown: (_) => setState(() => _pressed = true),
        onTapCancel: () => setState(() => _pressed = false),
        onTapUp: (_) => setState(() => _pressed = false),
        onTap: () {
          Haptics.medium();
          widget.onTap();
        },
        child: AnimatedScale(
          scale: _pressed ? 0.92 : 1,
          duration: const Duration(milliseconds: 280),
          curve: Curves.easeOutBack,
          child: SizedBox(
            width: 76,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Glass collar (DockGlassCollar, :245-284)
                Container(
                  width: 62,
                  height: 62,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: dark
                        ? const Color(0xFF141A2A).withValues(alpha: 0.85)
                        : Colors.white.withValues(alpha: 0.9),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: dark ? 0.38 : 0.85),
                      width: 1.2,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(
                          alpha: dark ? 0.42 : 0.10,
                        ),
                        blurRadius: 24,
                        offset: const Offset(0, -2),
                      ),
                    ],
                  ),
                  child: Container(
                    width: 50,
                    height: 50,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: const LinearGradient(
                        colors: [Color(0xFFFF7084), Color(0xFFF23E5C)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.55),
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.primaryRed.withValues(alpha: 0.28),
                          blurRadius: 16,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    foregroundDecoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(
                        colors: [
                          Colors.white.withValues(alpha: 0.22),
                          Colors.transparent,
                        ],
                        begin: Alignment.topCenter,
                        end: Alignment.center,
                      ),
                    ),
                    child: const Icon(
                      Icons.document_scanner_outlined,
                      size: 22,
                      color: Colors.white,
                      weight: 700,
                    ),
                  ),
                ),
                const SizedBox(height: 1),
                const Text(
                  'Scan',
                  maxLines: 1,
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                    color: AppColors.primaryRed,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
