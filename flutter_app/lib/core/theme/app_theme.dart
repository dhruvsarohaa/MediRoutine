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

  static const primaryRed = Color(0xFFEB2D4B); // :5
  static const primaryGradientStart = Color(0xFFFF415F); // :6
  static const primaryGradientEnd = Color(0xFFD71E3C); // :7
  static const cyberCyan = Color(0xFF00DCFF); // :10
  static const neonGreen = Color(0xFF10DC82); // :11
  static const quantumPurple = Color(0xFFA855F7); // :12
  static const electricAmber = Color(0xFFFBAF1E); // :13
  static const cardBackgroundDark = Color(0xFF121826); // :17
  static const screenBackgroundLight = Color(0xFFF6F8FC); // :19
  static const screenBackgroundDark = Color(0xFF0A0E18); // :20
  static const alertOrange = Color(0xFFF97316); // :23

  /// SwiftUI `.secondary` label colour (iOS: #3C3C43 at 60% in light mode).
  static const secondaryLight = Color(0x993C3C43);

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

  /// `Color.white` / `Color(red: 22/255, green: 30/255, blue: 48/255)` (MedicineScheduleView:117, :142).
  Color get card => isDark ? const Color(0xFF161E30) : Colors.white;

  /// `AppTheme.cardBackgroundDark` / white (AddMedicineView fields and tiles).
  Color get field => isDark ? AppColors.cardBackgroundDark : Colors.white;

  /// SwiftUI `.primary` label.
  Color get text => isDark ? Colors.white : Colors.black;

  /// SwiftUI `.secondary` label: #3C3C43 @60% (light), #EBEBF5 @60% (dark).
  Color get secondary =>
      isDark ? const Color(0x99EBEBF5) : AppColors.secondaryLight;

  /// Reminder promo card (MedicineScheduleView:260).
  Color get promo => isDark ? const Color(0xFF231E14) : const Color(0xFFFFFBEB);
}

/// `.liquidGlass(...)` as iOS 26 draws it (AppTheme.swift:89-97, the path your screenshots show):
/// glass card with a hairline highlight and a neutral shadow. iOS 26 ignores the accent colour,
/// so [accent] is accepted for call-site parity but not drawn (the pre-iOS 26 tinted border at
/// :98-133 is not what the screenshots show).
BoxDecoration liquidGlassDecoration({
  double radius = 20,
  Color? accent,
  double elevation = 6,
  bool dark = false,
}) {
  return BoxDecoration(
    color: dark
        ? const Color(0xFF121828).withValues(alpha: 0.82)
        : Colors.white.withValues(alpha: 0.86),
    borderRadius: BorderRadius.circular(radius),
    border: Border.all(
      color: Colors.white.withValues(alpha: dark ? 0.12 : 0.85),
      width: 1.1,
    ),
    boxShadow: [
      BoxShadow(
        color: Colors.black.withValues(alpha: dark ? 0.35 : 0.06),
        blurRadius: elevation * 2,
        offset: Offset(0, elevation / 2),
      ),
    ],
  );
}

/// SwiftUI `.font(.system(size:weight:design: .monospaced))`.
TextStyle mono(double size, FontWeight weight, Color color) => TextStyle(
  fontFamily: 'monospace',
  fontFamilyFallback: const ['Courier New', 'Courier'],
  fontSize: size,
  fontWeight: weight,
  color: color,
);
