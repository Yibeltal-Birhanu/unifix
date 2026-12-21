import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/l10n/l10n.dart';
import '../../core/theme.dart';
import '../../models/user.dart';
import '../../providers/auth_providers.dart';
import '../../providers/push_providers.dart';
import '../../widgets/common.dart';
import '../../widgets/app_shell.dart';
import '../../widgets/language_selector.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  Future<void> _confirmLogout(BuildContext context, WidgetRef ref) async {
    final DsTokens ds = context.ds;
    final AppStrings l10n = ref.read(stringsProvider);
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          title: Text(l10n.signOutConfirmTitle),
          content: Text(l10n.signOutConfirmMessage),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: Text(l10n.cancel),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              style: FilledButton.styleFrom(
                backgroundColor: ds.danger,
                foregroundColor: Colors.white,
              ),
              child: Text(l10n.signOut),
            ),
          ],
        );
      },
    );
    if (confirmed == true) {
      await ref.read(pushNotificationsProvider).unregister();
      await ref.read(authControllerProvider.notifier).logout();
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ThemeData theme = Theme.of(context);
    final DsTokens ds = context.ds;
    final AppStrings l10n = ref.watch(stringsProvider);
    final AuthState auth = ref.watch(authControllerProvider);
    final User? user = auth.user;
    final ThemeMode themeMode = ref.watch(themeModeProvider);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.profileTitle)),
      body: user == null
          ? Center(child: Text(l10n.notSignedIn))
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 32),
              children: <Widget>[
                if (auth.isOffline) ...<Widget>[
                  InlineMessage(
                    message: l10n.offlineBannerProfile,
                    icon: Icons.wifi_off_rounded,
                    tone: InlineTone.warning,
                  ),
                  const SizedBox(height: 12),
                ],
                DsEntrance(
                  child: Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: <Color>[ds.heroEnd, ds.heroStart],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(ds.radiusXl),
                      boxShadow: <BoxShadow>[
                        BoxShadow(
                          color: ds.heroGlow,
                          blurRadius: 20,
                          offset: const Offset(0, 10),
                        ),
                      ],
                    ),
                    child: Row(
                      children: <Widget>[
                        Container(
                          width: 64,
                          height: 64,
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.16),
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.24),
                            ),
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            user.initials,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 22,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                user.fullName,
                                style: theme.textTheme.titleLarge?.copyWith(
                                  color: Colors.white,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                user.email,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: const Color(0xFFD7F5F1),
                                ),
                              ),
                              const SizedBox(height: 10),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(
                                    ds.radiusFull,
                                  ),
                                  border: Border.all(
                                    color: Colors.white.withValues(alpha: 0.2),
                                  ),
                                ),
                                child: Text(
                                  user.roles.isEmpty
                                      ? l10n.defaultRoleStudent
                                      : user.roles
                                            .map(l10n.roleName)
                                            .join(', '),
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                SectionCard(
                  title: l10n.appearanceTitle,
                  child: Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: ds.surfaceSunken,
                      borderRadius: BorderRadius.circular(ds.radiusMd),
                      border: Border.all(color: ds.borderDefault),
                    ),
                    child: Row(
                      children: <Widget>[
                        _ThemeOption(
                          label: l10n.themeAuto,
                          a11yLabel: l10n.themeOptionA11y(l10n.themeAuto),
                          icon: Icons.brightness_auto_outlined,
                          selected: themeMode == ThemeMode.system,
                          onTap: () =>
                              ref.read(themeModeProvider.notifier).state =
                                  ThemeMode.system,
                        ),
                        _ThemeOption(
                          label: l10n.themeLight,
                          a11yLabel: l10n.themeOptionA11y(l10n.themeLight),
                          icon: Icons.light_mode_outlined,
                          selected: themeMode == ThemeMode.light,
                          onTap: () =>
                              ref.read(themeModeProvider.notifier).state =
                                  ThemeMode.light,
                        ),
                        _ThemeOption(
                          label: l10n.themeDark,
                          a11yLabel: l10n.themeOptionA11y(l10n.themeDark),
                          icon: Icons.dark_mode_outlined,
                          selected: themeMode == ThemeMode.dark,
                          onTap: () =>
                              ref.read(themeModeProvider.notifier).state =
                                  ThemeMode.dark,
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                SectionCard(
                  title: l10n.languageSectionTitle,
                  child: const LanguageSelector(),
                ),
                const SizedBox(height: 12),
                Card(
                  clipBehavior: Clip.antiAlias,
                  child: ListTile(
                    leading: Icon(Icons.explore_outlined, color: ds.accentText),
                    title: Text(
                      l10n.replayGuide,
                      style: theme.textTheme.titleSmall,
                    ),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => TourTargets.replay(context),
                  ),
                ),
                const SizedBox(height: 12),
                SectionCard(
                  title: l10n.universityTitle,
                  child: Column(
                    children: <Widget>[
                      _ProfileRow(
                        icon: Icons.account_balance_outlined,
                        label: l10n.universityTitle,
                        value: user.university.name,
                      ),
                      const SizedBox(height: 14),
                      _ProfileRow(
                        icon: Icons.badge_outlined,
                        label: l10n.codeLabel,
                        value: user.university.code,
                      ),
                      const SizedBox(height: 14),
                      _ProfileRow(
                        icon: Icons.verified_user_outlined,
                        label: l10n.roleLabel,
                        value: user.roles.isEmpty
                            ? l10n.defaultRoleStudent
                            : user.roles.map(l10n.roleName).join(', '),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                SectionCard(
                  title: l10n.securityAccountTitle,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      _ProfileRow(
                        icon: Icons.mail_outline_rounded,
                        label: l10n.emailLabel,
                        value: user.email,
                      ),
                      const SizedBox(height: 16),
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          onPressed: () => context.go('/change-password'),
                          icon: const Icon(Icons.lock_outline_rounded),
                          label: Text(l10n.changePasswordTitle),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: () => _confirmLogout(context, ref),
                    style: OutlinedButton.styleFrom(
                      backgroundColor: ds.dangerSoft,
                      foregroundColor: ds.danger,
                      side: BorderSide(
                        color: ds.danger.withValues(alpha: 0.35),
                      ),
                    ),
                    icon: const Icon(Icons.logout_rounded),
                    label: Text(l10n.signOut),
                  ),
                ),
                const SizedBox(height: 20),
                Center(
                  child: Text(
                    l10n.appVersionFooter,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: ds.textTertiary,
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}

class _ThemeOption extends StatelessWidget {
  const _ThemeOption({
    required this.label,
    required this.a11yLabel,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final String a11yLabel;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final DsTokens ds = context.ds;
    final bool reduceMotion = MediaQuery.of(context).disableAnimations;
    return Expanded(
      child: Semantics(
        button: true,
        selected: selected,
        label: a11yLabel,
        child: InkWell(
          borderRadius: BorderRadius.circular(ds.radiusSm + 2),
          onTap: onTap,
          child: AnimatedContainer(
            duration: reduceMotion ? Duration.zero : ds.durationFast,
            curve: ds.curveStandard,
            constraints: const BoxConstraints(minHeight: 42),
            padding: const EdgeInsets.symmetric(vertical: 8),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: selected ? ds.surfaceCard : Colors.transparent,
              borderRadius: BorderRadius.circular(ds.radiusSm + 2),
              border: selected ? Border.all(color: ds.borderDefault) : null,
            ),
            child: Wrap(
              alignment: WrapAlignment.center,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 6,
              runSpacing: 3,
              children: <Widget>[
                Icon(
                  icon,
                  size: 16,
                  color: selected ? ds.accentText : ds.textSecondary,
                ),
                Text(
                  label,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    color: selected ? ds.textPrimary : ds.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ProfileRow extends StatelessWidget {
  const _ProfileRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final DsTokens ds = context.ds;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Icon(icon, size: 18, color: ds.textSecondary),
        const SizedBox(width: 10),
        SizedBox(
          width: 90,
          child: Text(
            label,
            style: Theme.of(
              context,
            ).textTheme.bodySmall?.copyWith(color: ds.textSecondary),
          ),
        ),
        Expanded(
          child: Text(
            value.isEmpty ? '-' : value,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: ds.textPrimary,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }
}
