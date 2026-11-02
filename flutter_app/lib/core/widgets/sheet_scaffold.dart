import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

/// Presents [builder] like a SwiftUI `.sheet` (large detent): nearly full height, rounded top,
/// drag-to-dismiss. Shared by every root sheet of `MainTabView`.
Future<T?> showIosSheet<T>(BuildContext context, WidgetBuilder builder) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Palette.of(context).screen,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(38)),
    ),
    clipBehavior: Clip.antiAlias,
    builder: builder,
  );
}

/// `NavigationView` + inline `.navigationTitle` + toolbar buttons, as the iOS 26 sheets in the
/// screenshots show it (glass pill buttons, centred bold title).
class IosSheetScaffold extends StatelessWidget {
  const IosSheetScaffold({
    super.key,
    required this.title,
    required this.child,
    this.leading,
    this.trailing,
    this.titleIcon,
  });

  final String title;
  final Widget child;
  final Widget? leading;
  final Widget? trailing;
  final Widget? titleIcon;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    return Column(
      children: [
        SizedBox(
          width: double.infinity, // without this the Stack shrinks to the title and the buttons overlap it
          height: 76,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Transform.translate(
                offset: Offset(titleIcon == null ? 0 : 18, 0),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (titleIcon != null) ...[
                      titleIcon!,
                      const SizedBox(width: 6),
                    ],
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w600,
                        color: p.text,
                      ),
                    ),
                  ],
                ),
              ),
              if (leading != null) Positioned(left: 16, child: leading!),
              if (trailing != null) Positioned(right: 16, child: trailing!),
            ],
          ),
        ),
        Expanded(child: child),
      ],
    );
  }
}

/// iOS 26 toolbar button: glass pill with a soft shadow.
class SheetPillButton extends StatelessWidget {
  const SheetPillButton({
    super.key,
    required this.label,
    required this.onTap,
    this.color,
    this.bold = false,
    this.fontSize = 17,
    this.weight,
  });

  final String label;
  final VoidCallback onTap;

  /// Text colour; defaults to the primary label colour.
  final Color? color;
  final bool bold;
  final double fontSize;

  /// Overrides [bold] when set.
  final FontWeight? weight;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 11),
        decoration: BoxDecoration(
          color: p.card,
          borderRadius: BorderRadius.circular(100),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.08),
              blurRadius: 12,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: fontSize,
            color: color ?? p.text,
            fontWeight: weight ?? (bold ? FontWeight.bold : FontWeight.normal),
          ),
        ),
      ),
    );
  }
}
