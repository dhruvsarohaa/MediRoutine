import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/i18n/language_manager.dart';
import '../../core/platform/haptics.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/sheet_scaffold.dart';
import '../../models/app_language.dart';
import '../../store/app_store.dart';

/// `store.showingLanguageSheet = true` (opened from Home's language pill in S4).
Future<void> showLanguageSheet(BuildContext context) =>
    showIosSheet(context, (_) => const LanguageSheet());

/// `LanguageSelectionView` (Views/LanguageSelectionView.swift).
class LanguageSheet extends StatelessWidget {
  const LanguageSheet({super.key});

  /// Sample sentence the Swift app reads for every language (:51).
  static const sample = 'अपनी दवा समय पर लें, स्वस्थ रहें।';

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final p = Palette.of(context);
    return IosSheetScaffold(
      title: 'Select Language',
      trailing: SheetPillButton(
        label: 'Done',
        bold: true,
        onTap: () {
          LanguageManager.shared.stopSpeaking();
          Navigator.of(context).pop();
        },
      ),
      child: ListView(
        padding: const EdgeInsets.only(bottom: 30),
        children: [
          // Information banner (:18-38)
          Container(
            margin: const EdgeInsets.fromLTRB(20, 10, 20, 14),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.primaryRed.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: AppColors.primaryRed.withValues(alpha: 0.18),
              ),
            ),
            child: Row(
              children: [
                const Icon(Icons.public, size: 30, color: AppColors.primaryRed),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Indian Regional Languages',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                          color: p.text,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        'Translate prescriptions, instructions, dose timings, and audio readings into your native mother tongue.',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          color: p.secondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          for (final lang in AppLanguage.values)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
              child: _LanguageRow(
                language: lang,
                selected: store.currentLanguage == lang,
                onSelect: () {
                  store.currentLanguage = lang;
                  Haptics.success();
                },
                onListen: () => LanguageManager.shared.speak(sample, lang),
              ),
            ),
        ],
      ),
    );
  }
}

/// `LanguageRowCard` (:78-140).
class _LanguageRow extends StatelessWidget {
  const _LanguageRow({
    required this.language,
    required this.selected,
    required this.onSelect,
    required this.onListen,
  });

  final AppLanguage language;
  final bool selected;
  final VoidCallback onSelect;
  final VoidCallback onListen;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: p.isDark ? const Color(0xFF161C2C) : Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: selected
              ? AppColors.primaryRed.withValues(alpha: 0.5)
              : Colors.transparent,
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 12,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: GestureDetector(
              key: Key('lang-${language.name}'),
              behavior: HitTestBehavior.opaque,
              onTap: onSelect,
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: selected
                          ? AppColors.primaryRed
                          : p.secondary.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      language.shortLabel,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: selected ? Colors.white : p.text,
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          language.value,
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: p.text,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Code: ${language.code}',
                          style: mono(11, FontWeight.w500, p.secondary),
                        ),
                      ],
                    ),
                  ),
                  if (selected)
                    const Icon(
                      Icons.check_circle,
                      size: 22,
                      color: AppColors.primaryRed,
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 14),
          GestureDetector(
            key: Key('listen-${language.name}'),
            onTap: onListen,
            child: const Icon(
              Icons.volume_up_rounded,
              size: 26,
              color: AppColors.cyberCyan,
            ),
          ),
        ],
      ),
    );
  }
}
