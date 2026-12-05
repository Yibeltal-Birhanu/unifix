import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme.dart';
import '../../models/user.dart';
import '../../providers/auth_providers.dart';
import '../../widgets/common.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  Future<void> _confirmLogout(BuildContext context, WidgetRef ref) async {
    final DsTokens ds = context.ds;
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          title: const Text('Sign out?'),
          content: const Text(
            'You will need your email and password to sign in again.',
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              style: FilledButton.styleFrom(
                backgroundColor: ds.danger,
                foregroundColor: Colors.white,
              ),
              child: const Text('Sign out'),
            ),
          ],
        );
      },
    );
    if (confirmed == true) {
      await ref.read(authControllerProvider.notifier).logout();
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ThemeData theme = Theme.of(context);
    final DsTokens ds = context.ds;
    final AuthState auth = ref.watch(authControllerProvider);
    final User? user = auth.user;
    final ThemeMode themeMode = ref.watch(themeModeProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Profile')),
      body: user == null
          ? const Center(child: Text('Not signed in.'))
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 32),
              children: <Widget>[
                if (auth.isOffline) ...<Widget>[
                  const InlineMessage(
                    message:
                        'You are offline. Your saved profile is shown below.',
                    icon: Icons.wifi_off_rounded,
                    tone: InlineTone.warning,
                  ),
                  const SizedBox(height: 12),
                ],
                DsEntrance(
                  child: Card(
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Row(
                        children: <Widget>[
                          Container(
                            width: 64,
                            height: 64,
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: <Color>[ds.heroEnd, ds.heroStart],
                              ),
                              shape: BoxShape.circle,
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
                                  style: theme.textTheme.titleLarge,
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  user.email,
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: ds.textSecondary,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 9,
                                    vertical: 3.5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: ds.accentSoft,
                                    borderRadius:
                                        BorderRadius.circular(ds.radiusFull),
                                    border: Border.all(color: ds.accentBorder),
                                  ),
                                  child: Text(
                                    user.roles.isEmpty
                                        ? 'Student'
                                        : user.roles.join(', '),
                                    style: theme.textTheme.labelSmall?.copyWith(
                                      color: ds.accentText,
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
                ),
                const SizedBox(height: 12),
                SectionCard(
                  title: 'Appearance',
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
                          label: 'Auto',
                          icon: Icons.brightness_auto_outlined,
                          selected: themeMode == ThemeMode.system,
                          onTap: () => ref
                              .read(themeModeProvider.notifier)
                              .state = ThemeMode.system,
                        ),
                        _ThemeOption(
                          label: 'Light',
                          icon: Icons.light_mode_outlined,
                          selected: themeMode == ThemeMode.light,
                          onTap: () => ref
                              .read(themeModeProvider.notifier)
                              .state = ThemeMode.light,
                        ),
                        _ThemeOption(
                          label: 'Dark',
                          icon: Icons.dark_mode_outlined,
                          selected: themeMode == ThemeMode.dark,
                          onTap: () => ref
                              .read(themeModeProvider.notifier)
                              .state = ThemeMode.dark,
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                SectionCard(
                  title: 'University',
                  child: Column(
                    children: <Widget>[
                      _ProfileRow(
                        icon: Icons.account_balance_outlined,
                        label: 'University',
                        value: user.university.name,
                      ),
                      const SizedBox(height: 14),
                      _ProfileRow(
                        icon: Icons.badge_outlined,
                        label: 'Code',
                        value: user.university.code,
                      ),
                      const SizedBox(height: 14),
                      _ProfileRow(
                        icon: Icons.verified_user_outlined,
                        label: 'Role',
                        value: user.roles.isEmpty
                            ? 'Student'
                            : user.roles.join(', '),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                SectionCard(
                  title: 'Security & account',
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      _ProfileRow(
                        icon: Icons.mail_outline_rounded,
                        label: 'Email',
                        value: user.email,
                      ),
                      const SizedBox(height: 16),
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          onPressed: () => context.go('/change-password'),
                          icon: const Icon(Icons.lock_outline_rounded),
                          label: const Text('Change password'),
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
                      side: BorderSide(color: ds.danger.withValues(alpha: 0.35)),
                    ),
                    icon: const Icon(Icons.logout_rounded),
                    label: const Text('Sign out'),
                  ),
                ),
                const SizedBox(height: 20),
                Center(
                  child: Text(
                    'UniFix 1.0.0',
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
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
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
        label: '$label theme',
        child: InkWell(
          borderRadius: BorderRadius.circular(ds.radiusSm + 2),
          onTap: onTap,
          child: AnimatedContainer(
            duration: reduceMotion ? Duration.zero : ds.durationFast,
            curve: ds.curveStandard,
            height: 42,
            decoration: BoxDecoration(
              color: selected ? ds.surfaceCard : Colors.transparent,
              borderRadius: BorderRadius.circular(ds.radiusSm + 2),
              border: selected ? Border.all(color: ds.borderDefault) : null,
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                Icon(
                  icon,
                  size: 16,
                  color: selected ? ds.accentText : ds.textSecondary,
                ),
                const SizedBox(width: 6),
                Text(
                  label,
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
            style: Theme.of(context)
                .textTheme
                .bodySmall
                ?.copyWith(color: ds.textSecondary),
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
