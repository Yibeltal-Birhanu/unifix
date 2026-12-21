import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/l10n/l10n.dart';
import '../../core/theme.dart';
import '../../widgets/common.dart';
import '../../widgets/unifix_mark.dart';
import '../../widgets/language_selector.dart';

/// Shared minimal frame for the sign-in and sign-up screens: one brand row,
/// one title, one subtitle, the form, and an optional footer. Keeping both
/// screens on the same frame is what makes them feel simple and consistent.
class AuthScaffold extends ConsumerWidget {
  const AuthScaffold({
    super.key,
    required this.title,
    required this.subtitle,
    required this.child,
    this.footer,
  });

  final String title;
  final String subtitle;
  final Widget child;
  final Widget? footer;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ThemeData theme = Theme.of(context);
    final DsTokens ds = context.ds;
    final AppStrings l10n = ref.watch(stringsProvider);

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: DsEntrance(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Container(
                      padding: const EdgeInsets.fromLTRB(20, 12, 20, 22),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [ds.heroEnd, ds.heroStart],
                        ),
                        borderRadius: BorderRadius.circular(ds.radiusXl),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const UniFixMark(size: 66),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  l10n.appName,
                                  style: theme.textTheme.titleLarge?.copyWith(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Text(
                            title,
                            style: theme.textTheme.headlineSmall?.copyWith(
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            subtitle,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: const Color(0xFFC6EAE9),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 26),
                    child,
                    if (footer != null) ...<Widget>[
                      const SizedBox(height: 20),
                      footer!,
                    ],
                    const SizedBox(height: 16),
                    const LanguageSelector(compact: true),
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
