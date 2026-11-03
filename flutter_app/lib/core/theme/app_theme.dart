import 'package:material_ui/material_ui.dart';

/// Font families. iOS uses SF Pro Rounded (`design: .rounded`); Nunito is the bundled stand-in.
class AppFonts {
  const AppFonts._();

  static const rounded = 'Nunito';
}

/// Colours from `enum AppTheme` (Services/AppTheme.swift:3-79).
class AppColors {
  const AppColors._();
  static const onAccent = Color(0xFFFFFFFF);
  static const welfareAmber = Color(0xFFF59E0B);
  static const schemeGradient = LinearGradient(
    colors: [Color(0xFFD97706), Color(0xFFB45309), Color(0xFF0F766E)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );
  static const savingsGradient = LinearGradient(
    colors: [Color(0xFF064E3B), Color(0xFF065F46), Color(0xFF000000)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  // Unslop (2026-11-03, owner-approved direction): the brand red is the one accent. The other
  // former neons keep their names (they are used across the app) but are toned down so they only
  // carry meaning: green = taken/OK, amber/orange = attention, teal = secondary controls.
  static const primaryRed = Color(0xFFE0344D);
  static const primaryGradientStart = Color(0xFFE53D55);
  static const primaryGradientEnd = Color(0xFFD02E46);
  static const cyberCyan = Color(0xFF2A7F8F);
  static const neonGreen = Color(0xFF2E9A68);
  static const quantumPurple = Color(0xFF6F6A8A);
  static const electricAmber = Color(0xFFC98A1E);
  static const cardBackgroundDark = Color(0xFF1C1D21);
  static const screenBackgroundLight = Color(0xFFF5F4F1);
  static const screenBackgroundDark = Color(0xFF0F1012);
  static const alertOrange = Color(0xFFC9662B);

  /// Secondary text (warm grey).
  static const secondaryLight = Color(0xFF6E6A64);

  static const heroRedGradient = LinearGradient(
    colors: [primaryGradientStart, primaryGradientEnd],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static Color fromHex(String hex) =>
      Color(int.parse('FF${hex.replaceAll('#', '')}', radix: 16));
}

/// Light/dark colours the Swift views pick with `store.isDarkMode` / `colorScheme == .dark`.
/// Follows the app theme's brightness, which is driven by `AppStore.isDarkMode`.
class Palette {
  const Palette._(this.isDark);

  static const light = Palette._(false);
  static const dark = Palette._(true);

  static Palette of(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? dark : light;

  final bool isDark;

  Color get screen =>
      isDark ? AppColors.screenBackgroundDark : AppColors.screenBackgroundLight;

  /// Raised surface (cards, rows).
  Color get card => isDark ? const Color(0xFF18191C) : Colors.white;

  /// `AppTheme.cardBackgroundDark` / white (AddMedicineView fields and tiles).
  Color get field => isDark ? AppColors.cardBackgroundDark : Colors.white;

  /// Primary text.
  Color get text => isDark ? const Color(0xFFF2F1EE) : const Color(0xFF1B1A18);

  /// Secondary text.
  Color get secondary =>
      isDark ? const Color(0xFF9C9A95) : AppColors.secondaryLight;

  /// Muted text and meta.
  Color get muted => isDark ? const Color(0xFF6F6D69) : const Color(0xFF9A968F);

  /// Hairline borders.
  Color get hairline => text.withValues(alpha: isDark ? 0.10 : 0.08);

  /// A step below the card, for wells, inactive chips and icon boxes.
  Color get well => isDark ? const Color(0xFF222327) : const Color(0xFFF0EEEA);

  /// Reminder promo card (MedicineScheduleView:260).
  Color get promo => isDark ? const Color(0xFF1E1C18) : const Color(0xFFFBF7EE);
}

/// Card surface. Unslop: content cards are plain raised surfaces with a hairline (no white inner
/// highlight, no colored shadow); real frosted glass is kept for the chrome (dock, sheet headers,
/// floating controls). [accent] and [elevation] stay for call-site compatibility; elevation only
/// sets a small neutral shadow in light mode, dark mode uses surface steps instead.
BoxDecoration liquidGlassDecoration({
  double radius = 16,
  Color? accent,
  double elevation = 6,
  bool dark = false,
}) {
  final p = dark ? Palette.dark : Palette.light;
  return BoxDecoration(
    color: p.card,
    borderRadius: BorderRadius.circular(radius > 20 ? 20 : radius),
    border: Border.all(color: p.hairline),
    boxShadow: dark
        ? null
        : [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.04),
              blurRadius: elevation.clamp(2, 6) * 2,
              offset: const Offset(0, 1),
            ),
          ],
  );
}

/// Frosted glass for chrome that floats over content (dock, floating buttons).
BoxDecoration frostedGlass({required bool dark, double radius = 20}) =>
    BoxDecoration(
      color: dark
          ? const Color(0xFF1C1D21).withValues(alpha: 0.78)
          : Colors.white.withValues(alpha: 0.72),
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(
        color: (dark ? Colors.white : Colors.black).withValues(
          alpha: dark ? 0.10 : 0.06,
        ),
      ),
      boxShadow: [
        BoxShadow(
          color: Colors.black.withValues(alpha: dark ? 0.35 : 0.08),
          blurRadius: 24,
          offset: const Offset(0, 6),
        ),
      ],
    );

/// Figures (times, counts, prices): the interface face with tabular digits.
TextStyle figures(double size, FontWeight weight, Color color) => TextStyle(
  fontSize: size,
  fontWeight: weight,
  color: color,
  fontFeatures: const [FontFeature.tabularFigures()],
);

/// SwiftUI `.font(.system(size:weight:design: .monospaced))`.
TextStyle mono(double size, FontWeight weight, Color color) => TextStyle(
  fontFamily: 'monospace',
  fontFamilyFallback: const ['Courier New', 'Courier'],
  fontSize: size,
  fontWeight: weight,
  color: color,
);
