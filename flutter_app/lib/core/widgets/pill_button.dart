import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

/// Compact pill used for the app's navigation and action controls.
class PillButton extends StatelessWidget {
  const PillButton({
    super.key,
    required this.label,
    required this.onTap,
    required this.foreground,
    this.background,
    this.gradient,
    this.icon,
    this.shadow,
    this.fontSize = 13,
    this.padding = const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
  });
  final String label;
  final VoidCallback onTap;
  final Color foreground;
  final Color? background;
  final Gradient? gradient;
  final IconData? icon;
  final Color? shadow;
  final double fontSize;
  final EdgeInsets padding;
  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: label,
    child: GestureDetector(
      onTap: onTap,
      child: Container(
        padding: padding,
        // Unslop: no colored glow; a gradient request draws the solid brand color.
        decoration: BoxDecoration(
          color: gradient == null ? background : AppColors.primaryRed,
          borderRadius: BorderRadius.circular(12),
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 15, color: foreground),
                const SizedBox(width: 4),
              ],
              Text(
                label,
                style: TextStyle(
                  color: foreground,
                  fontSize: fontSize,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class CircleAction extends StatelessWidget {
  const CircleAction({
    super.key,
    required this.icon,
    required this.onTap,
    required this.color,
    required this.foreground,
    required this.label,
  });
  final IconData icon;
  final VoidCallback onTap;
  final Color color;
  final Color foreground;
  final String label;
  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: label,
    child: GestureDetector(
      onTap: onTap,
      child: Container(
        width: 32,
        height: 32,
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        child: Icon(icon, color: foreground, size: 18),
      ),
    ),
  );
}
