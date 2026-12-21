import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/l10n/l10n.dart';
import '../core/theme.dart';

/// Shared selector for switching between English, Amharic (አማርኛ), and
/// Wolaytta (Wolayttattuwa). Supports both full cards and compact header chips.
class LanguageSelector extends ConsumerWidget {
  const LanguageSelector({super.key, this.compact = false});

  final bool compact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLanguage current = ref.watch(appLanguageProvider);
    final AppStrings l10n = ref.watch(stringsProvider);
    final DsTokens ds = context.ds;
    final ThemeData theme = Theme.of(context);

    if (compact) {
      return Wrap(
        spacing: 6,
        runSpacing: 6,
        children: AppLanguage.values
            .map((AppLanguage lang) {
              final bool selected = lang == current;
              return Semantics(
                button: true,
                selected: selected,
                label: l10n.languageOptionA11y(lang.nativeName),
                child: InkWell(
                  borderRadius: BorderRadius.circular(ds.radiusFull),
                  onTap: () =>
                      ref.read(appLanguageProvider.notifier).setLanguage(lang),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: selected ? ds.accentSoft : ds.surfaceCard,
                      borderRadius: BorderRadius.circular(ds.radiusFull),
                      border: Border.all(
                        color: selected ? ds.accentBorder : ds.borderDefault,
                      ),
                    ),
                    child: Text(
                      lang.nativeName,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: selected ? ds.accentText : ds.textSecondary,
                        fontWeight: selected
                            ? FontWeight.w700
                            : FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              );
            })
            .toList(growable: false),
      );
    }

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: AppLanguage.values
          .map((AppLanguage lang) {
            final bool selected = lang == current;
            return Semantics(
              button: true,
              selected: selected,
              label: l10n.languageOptionA11y(lang.nativeName),
              child: Material(
                color: selected ? ds.accentSoft : ds.surfaceSunken,
                borderRadius: BorderRadius.circular(ds.radiusMd),
                child: InkWell(
                  borderRadius: BorderRadius.circular(ds.radiusMd),
                  onTap: () =>
                      ref.read(appLanguageProvider.notifier).setLanguage(lang),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(ds.radiusMd),
                      border: Border.all(
                        color: selected ? ds.accentBorder : ds.borderDefault,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Icon(
                          selected
                              ? Icons.radio_button_checked_rounded
                              : Icons.radio_button_off_rounded,
                          size: 18,
                          color: selected ? ds.accentText : ds.textTertiary,
                        ),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            lang.nativeName,
                            style: theme.textTheme.labelLarge?.copyWith(
                              color: selected ? ds.accentText : ds.textPrimary,
                              fontWeight: selected
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          })
          .toList(growable: false),
    );
  }
}
