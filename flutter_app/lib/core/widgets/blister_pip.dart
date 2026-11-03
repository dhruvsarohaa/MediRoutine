import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

/// The app's signature mark: one blister of a medicine strip. Raised foil while the dose is still
/// due, pressed through once it is taken. Used for taken/not-taken everywhere a dose appears.
class BlisterPip extends StatelessWidget {
  const BlisterPip({
    super.key,
    required this.taken,
    this.size = 24,
    this.onAccent = false,
    this.highlight = false,
  });

  final bool taken;
  final double size;

  /// Drawn on the red next-dose card instead of a neutral surface.
  final bool onAccent;

  /// The next dose: a thin ring around the blister.
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final rim = onAccent
        ? Colors.white.withValues(alpha: 0.55)
        : p.text.withValues(alpha: 0.14);
    final BoxDecoration face;
    if (taken) {
      // Pushed through: a recessed, torn cell.
      face = BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
          center: const Alignment(0.25, 0.3),
          radius: 0.9,
          colors: onAccent
              ? [const Color(0xFFB4243A), const Color(0xFF9E1F33)]
              : p.isDark
              ? [const Color(0xFF101113), const Color(0xFF26272B)]
              : [const Color(0xFFD9D6CF), const Color(0xFFEDEBE6)],
        ),
        border: Border.all(color: rim),
      );
    } else {
      // Raised foil dome, lit from the top left.
      face = BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
          center: const Alignment(-0.35, -0.4),
          radius: 0.95,
          colors: onAccent
              ? [Colors.white, const Color(0xFFF1D9DD)]
              : p.isDark
              ? [const Color(0xFF5B5C61), const Color(0xFF34353A)]
              : [Colors.white, const Color(0xFFE2DFD9)],
        ),
        border: Border.all(color: rim),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: p.isDark ? 0.4 : 0.10),
            blurRadius: 2,
            offset: const Offset(0, 1),
          ),
        ],
      );
    }
    final pip = Container(
      width: size,
      height: size,
      decoration: face,
      alignment: Alignment.center,
      child: taken
          ? Icon(
              Icons.check_rounded,
              size: size * 0.55,
              color: onAccent
                  ? Colors.white.withValues(alpha: 0.85)
                  : p.secondary,
            )
          : null,
    );
    if (!highlight) return pip;
    return Container(
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(
          color: onAccent ? Colors.white : AppColors.primaryRed,
          width: 1.5,
        ),
      ),
      child: pip,
    );
  }
}
