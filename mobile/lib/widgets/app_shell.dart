import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/l10n/l10n.dart';
import '../core/roles.dart';
import '../core/theme.dart';
import '../providers/auth_providers.dart';
import 'guide.dart';

class AppShell extends ConsumerStatefulWidget {
  const AppShell({super.key, required this.navigationShell});
  final StatefulNavigationShell navigationShell;

  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

/// Keys belong to one shell, including its retained offstage branches.
class TourTargets {
  final scan = GlobalKey();
  final manual = GlobalKey();
  final alerts = GlobalKey();
  final job = GlobalKey();
  final tabs = List.generate(7, (_) => GlobalKey());

  static TourTargets? of(BuildContext context) =>
      context.findAncestorStateOfType<_AppShellState>()?.targets;

  static void replay(BuildContext context) =>
      context.findAncestorStateOfType<_AppShellState>()?._replay();
}

class _AppShellState extends ConsumerState<AppShell> {
  final targets = TourTargets();
  String? _checked;
  bool _replaying = false;
  bool _showing = false;

  void _replay() {
    _replaying = true;
    final user = ref.read(authControllerProvider).user;
    widget.navigationShell.goBranch(isTechnicianRole(user?.roles) ? 5 : 0);
  }

  Future<void> _start(String key, bool tech, bool replay) async {
    SharedPreferences? prefs;
    try {
      prefs = await SharedPreferences.getInstance();
      if (!replay && prefs.getBool(key) == true) return;
    } catch (_) {
      // The in-memory check still prevents repeats during this session.
    }
    // Measure targets only after the route has slid into its final position.
    if (!mounted) return;
    final entrance = ModalRoute.of(context)?.animation;
    while (mounted && entrance?.status == AnimationStatus.forward) {
      await WidgetsBinding.instance.endOfFrame;
    }
    if (!mounted || _showing || _checked != key) return;
    if (widget.navigationShell.currentIndex != (tech ? 5 : 0) ||
        ModalRoute.of(context)?.isCurrent != true) {
      _checked = null;
      return;
    }
    _showing = true;
    final l = ref.read(stringsProvider);
    await showGuide(context, [
      if (tech) ...[
        (target: targets.tabs[5], title: l.navMyTasks, note: l.jobsGuide),
        (
          target: targets.job.currentContext == null
              ? targets.tabs[5]
              : targets.job,
          title: l.workActionsTitle,
          note: l.workGuide,
        ),
        (
          target: targets.tabs[6],
          title: l.navWorkHistory,
          note: l.noCompletedWorkMsg,
        ),
      ] else ...[
        (target: targets.scan, title: l.homeScanTitle, note: l.scanGuide),
        (target: targets.manual, title: l.homeManualTitle, note: l.manualGuide),
        (target: targets.tabs[1], title: l.myReportsTitle, note: l.trackGuide),
        (target: targets.alerts, title: l.alertsTitle, note: l.alertsGuide),
      ],
      (target: targets.tabs[4], title: l.navProfile, note: l.profileGuide),
    ], l);
    _showing = false;
    try {
      await prefs?.setBool(key, true);
    } catch (_) {
      // The tour should never block access when device storage is unavailable.
    }
  }

  @override
  Widget build(BuildContext context) {
    final ds = context.ds;
    final l = ref.watch(stringsProvider);
    final user = ref.watch(authControllerProvider).user;
    final tech = isTechnicianRole(user?.roles);
    final current = widget.navigationShell.currentIndex;
    if (user != null && current == (tech ? 5 : 0)) {
      final key = 'unifix.guide.${tech ? "tech" : "member"}.${user.id}';
      if (_checked != key || _replaying) {
        final replay = _replaying;
        _replaying = false;
        _checked = key;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _start(key, tech, replay);
        });
      }
    }

    void goTo(int index) => widget.navigationShell.goBranch(
      index,
      initialLocation: index == current,
    );

    final tabs = [
      if (tech) ...[
        (5, Icons.assignment_outlined, Icons.assignment_rounded, l.navMyTasks),
        (6, Icons.history_rounded, Icons.history_rounded, l.navWorkHistory),
      ] else ...[
        (0, Icons.home_outlined, Icons.home_rounded, l.navHome),
        (
          1,
          Icons.receipt_long_outlined,
          Icons.receipt_long_rounded,
          l.navMyReports,
        ),
        (
          2,
          Icons.qr_code_scanner_rounded,
          Icons.qr_code_scanner_rounded,
          l.navScan,
        ),
        (
          3,
          Icons.notifications_outlined,
          Icons.notifications_rounded,
          l.alertsTitle,
        ),
      ],
      (4, Icons.person_outline_rounded, Icons.person_rounded, l.navProfile),
    ];

    return Scaffold(
      body: widget.navigationShell,
      bottomNavigationBar: Material(
        color: ds.navBg,
        shape: Border(top: BorderSide(color: ds.navBorder)),
        child: SafeArea(
          top: false,
          child: Row(
            children: [
              for (final (i, icon, active, label) in tabs)
                Expanded(
                  child: Semantics(
                    key: targets.tabs[i],
                    selected: current == i,
                    button: true,
                    label: i == 2 ? l.navScanQrCode : label,
                    excludeSemantics: true,
                    onTap: () => goTo(i),
                    child: InkWell(
                      onTap: () => goTo(i),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          vertical: 9,
                          horizontal: 2,
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            AnimatedContainer(
                              duration: MediaQuery.disableAnimationsOf(context)
                                  ? Duration.zero
                                  : ds.durationBase,
                              height: 34,
                              width: 48,
                              decoration: BoxDecoration(
                                color: i == 2
                                    ? ds.actionPrimary
                                    : current == i
                                    ? ds.accentSoft
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(13),
                              ),
                              child: Icon(
                                current == i ? active : icon,
                                size: 23,
                                color: i == 2
                                    ? ds.onAction
                                    : current == i
                                    ? ds.accentText
                                    : ds.textSecondary,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              label,
                              maxLines: 2,
                              textAlign: TextAlign.center,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11,
                                height: 1.15,
                                fontWeight: current == i
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                                color: current == i
                                    ? ds.accentText
                                    : ds.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
