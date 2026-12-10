import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/l10n/l10n.dart';
import '../core/theme.dart';
import '../providers/auth_providers.dart';
import 'common.dart';

class _NavTarget {
  const _NavTarget({
    required this.index,
    required this.icon,
    required this.activeIcon,
    required this.labelBuilder,
    this.isScan = false,
  });

  final int index;
  final IconData icon;
  final IconData activeIcon;
  final String Function(AppStrings l10n) labelBuilder;
  final bool isScan;
}

final List<_NavTarget> _studentNav = <_NavTarget>[
  _NavTarget(
    index: 0,
    icon: Icons.home_outlined,
    activeIcon: Icons.home_rounded,
    labelBuilder: (AppStrings l10n) => l10n.navHome,
  ),
  _NavTarget(
    index: 1,
    icon: Icons.receipt_long_outlined,
    activeIcon: Icons.receipt_long_rounded,
    labelBuilder: (AppStrings l10n) => l10n.navMyReports,
  ),
  _NavTarget(
    index: 2,
    icon: Icons.qr_code_scanner_rounded,
    activeIcon: Icons.qr_code_scanner_rounded,
    labelBuilder: (AppStrings l10n) => l10n.navScan,
    isScan: true,
  ),
  _NavTarget(
    index: 4,
    icon: Icons.person_outline_rounded,
    activeIcon: Icons.person_rounded,
    labelBuilder: (AppStrings l10n) => l10n.navProfile,
  ),
];

final List<_NavTarget> _technicianNav = <_NavTarget>[
  _NavTarget(
    index: 5,
    icon: Icons.assignment_outlined,
    activeIcon: Icons.assignment_rounded,
    labelBuilder: (AppStrings l10n) => l10n.navMyTasks,
  ),
  _NavTarget(
    index: 6,
    icon: Icons.history_rounded,
    activeIcon: Icons.history_rounded,
    labelBuilder: (AppStrings l10n) => l10n.navWorkHistory,
  ),
  _NavTarget(
    index: 4,
    icon: Icons.person_outline_rounded,
    activeIcon: Icons.person_rounded,
    labelBuilder: (AppStrings l10n) => l10n.navProfile,
  ),
];

class AppShell extends ConsumerWidget {
  const AppShell({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  void _goTo(int index) {
    navigationShell.goBranch(
      index,
      initialLocation: index == navigationShell.currentIndex,
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final DsTokens ds = context.ds;
    final AppStrings l10n = ref.watch(stringsProvider);
    final AuthState auth = ref.watch(authControllerProvider);
    final bool isTechnician = auth.user?.roles.contains('Technician') ?? false;
    final List<_NavTarget> targets = isTechnician
        ? _technicianNav
        : _studentNav;

    return Scaffold(
      body: navigationShell,
      bottomNavigationBar: DecoratedBox(
        decoration: BoxDecoration(
          color: ds.navBg.withValues(alpha: 0.96),
          border: Border(top: BorderSide(color: ds.navBorder)),
          boxShadow: <BoxShadow>[
            BoxShadow(color: Colors.black.withValues(alpha: 0.04), blurRadius: 18, offset: const Offset(0, -4)),
          ],
        ),
        child: SafeArea(
          top: false,
          child: SizedBox(
            height: 72,
            child: Row(
              children: <Widget>[
                for (final _NavTarget target in targets)
                  if (target.isScan)
                    _ScanNavItem(
                      label: target.labelBuilder(l10n),
                      a11yLabel: l10n.navScanQrCode,
                      selected: navigationShell.currentIndex == target.index,
                      onTap: () => _goTo(target.index),
                    )
                  else
                    _NavItem(
                      icon: target.icon,
                      activeIcon: target.activeIcon,
                      label: target.labelBuilder(l10n),
                      selected: navigationShell.currentIndex == target.index,
                      onTap: () => _goTo(target.index),
                    ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.icon,
    required this.activeIcon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final IconData activeIcon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final DsTokens ds = context.ds;
    final bool reduceMotion = MediaQuery.of(context).disableAnimations;
    final Color color = selected ? ds.accentText : ds.textTertiary;

    return Expanded(
      child: Semantics(
        selected: selected,
        button: true,
        label: label,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            height: 68,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                AnimatedContainer(
                  duration: reduceMotion ? Duration.zero : ds.durationBase,
                  curve: ds.curveEnter,
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
                  decoration: BoxDecoration(
                    color: selected ? ds.accentSoft : Colors.transparent,
                    borderRadius: BorderRadius.circular(ds.radiusFull),
                    border: Border.all(color: selected ? ds.accentBorder : Colors.transparent),
                  ),
                  child: Icon(selected ? activeIcon : icon, size: 22, color: color),
                ),
                const SizedBox(height: 3),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11,
                    height: 1.2,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    color: color,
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

class _ScanNavItem extends StatelessWidget {
  const _ScanNavItem({
    required this.label,
    required this.a11yLabel,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final String a11yLabel;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final DsTokens ds = context.ds;
    return Expanded(
      child: Semantics(
        selected: selected,
        button: true,
        label: a11yLabel,
        child: DsPressable(
          onTap: onTap,
          child: InkWell(
            onTap: onTap,
            child: SizedBox(
              height: 68,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: <Widget>[
                  Container(
                    width: 44,
                    height: 36,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: <Color>[ds.heroStart, ds.heroEnd],
                      ),
                      borderRadius: BorderRadius.circular(ds.radiusMd),
                      border: selected
                          ? Border.all(color: ds.accentText, width: 1.5)
                          : null,
                      boxShadow: <BoxShadow>[
                        BoxShadow(
                          color: ds.heroGlow,
                          blurRadius: 10,
                          offset: const Offset(0, 3),
                        ),
                      ],
                    ),
                    child: Icon(
                      Icons.qr_code_scanner_rounded,
                      size: 21,
                      color: ds.onAction,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11,
                      height: 1.2,
                      fontWeight: FontWeight.w700,
                      color: ds.accentText,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
