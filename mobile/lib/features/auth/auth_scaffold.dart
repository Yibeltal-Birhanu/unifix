import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/l10n/l10n.dart';
import '../../core/theme.dart';
import '../../widgets/unifix_mark.dart';

/// A compact, single-column layout shared by both account forms.
class AuthScaffold extends ConsumerWidget {
  const AuthScaffold({
    super.key,
    required this.title,
    required this.child,
    this.subtitle,
  });

  final String title;
  final String? subtitle;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final ds = context.ds;
    final strings = ref.watch(stringsProvider);
    final language = ref.watch(appLanguageProvider);
    final fieldStyle = theme.textTheme.bodyMedium?.copyWith(fontSize: 14);
    final labelStyle = fieldStyle?.copyWith(color: ds.textSecondary);
    final buttonStyle = theme.textTheme.labelMedium?.copyWith(fontSize: 13);
    return Theme(
      data: theme.copyWith(
        textTheme: theme.textTheme.copyWith(bodyLarge: fieldStyle),
        inputDecorationTheme: theme.inputDecorationTheme.copyWith(
          isDense: true,
          filled: true,
          fillColor: ds.surfacePage,
          labelStyle: labelStyle,
          hintStyle: labelStyle,
          errorMaxLines: 3,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 15,
          ),
        ),
        filledButtonTheme: FilledButtonThemeData(
          style: theme.filledButtonTheme.style?.copyWith(
            minimumSize: const WidgetStatePropertyAll(Size(64, 48)),
            textStyle: WidgetStatePropertyAll(
              buttonStyle?.copyWith(fontSize: 14),
            ),
          ),
        ),
        textButtonTheme: TextButtonThemeData(
          style: theme.textButtonTheme.style?.copyWith(
            textStyle: WidgetStatePropertyAll(buttonStyle),
          ),
        ),
      ),
      child: Scaffold(
        backgroundColor: ds.surfaceCard,
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 380),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        const UniFixMark(size: 46),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            strings.appName,
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        PopupMenuButton<AppLanguage>(
                          tooltip: strings.languageSectionTitle,
                          initialValue: language,
                          onSelected: ref
                              .read(appLanguageProvider.notifier)
                              .setLanguage,
                          itemBuilder: (_) => [
                            for (final option in AppLanguage.values)
                              PopupMenuItem(
                                value: option,
                                child: Text(option.nativeName),
                              ),
                          ],
                          child: SizedBox(
                            height: 48,
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.language_rounded,
                                  size: 17,
                                  color: ds.textSecondary,
                                ),
                                const SizedBox(width: 5),
                                Text(
                                  language.shortLabel,
                                  style: theme.textTheme.labelMedium,
                                ),
                                Icon(
                                  Icons.expand_more_rounded,
                                  size: 17,
                                  color: ds.textSecondary,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 24),
                    Text(
                      title,
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontSize: 22,
                        letterSpacing: -.5,
                      ),
                    ),
                    if (subtitle != null) ...[
                      const SizedBox(height: 6),
                      Text(
                        subtitle!,
                        style: theme.textTheme.bodySmall?.copyWith(
                          fontSize: 13,
                        ),
                      ),
                    ],
                    const SizedBox(height: 20),
                    AutofillGroup(child: child),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
