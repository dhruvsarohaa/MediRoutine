import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

/// SwiftUI grouped `Form` / `List` section: small caps header above a rounded white group whose
/// rows are separated by hairlines (used by the Book Doctor and Add Record sheets).
class FormSection extends StatelessWidget {
  const FormSection({
    super.key,
    this.header,
    required this.children,
    this.headerStyle,
    this.preserveHeaderCase = false,
    this.radius = 12,
  });

  final String? header;
  final List<Widget> children;
  final TextStyle? headerStyle;
  final bool preserveHeaderCase;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (header != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Text(
                preserveHeaderCase ? header! : header!.toUpperCase(),
                style:
                    headerStyle ??
                    TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: p.secondary,
                      letterSpacing: 0.3,
                    ),
              ),
            ),
          Container(
            decoration: BoxDecoration(
              color: p.field,
              borderRadius: BorderRadius.circular(radius),
            ),
            child: Column(
              children: [
                for (final (i, c) in children.indexed) ...[
                  if (i > 0)
                    Divider(
                      height: 1,
                      indent: 16,
                      color: p.secondary.withValues(alpha: 0.2),
                    ),
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                    child: c,
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Full-width red gradient button used at the bottom of the form sheets.
class GradientActionButton extends StatelessWidget {
  const GradientActionButton({
    super.key,
    required this.label,
    required this.onTap,
    this.enabled = true,
    this.height = 48,
  });

  final String label;
  final VoidCallback onTap;
  final bool enabled;
  final double height;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 30),
      child: Opacity(
        opacity: enabled ? 1 : 0.5,
        child: GestureDetector(
          onTap: enabled ? onTap : null,
          child: Container(
            height: height,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              gradient: AppColors.heroRedGradient,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: Colors.white,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
