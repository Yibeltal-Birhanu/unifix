import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/l10n/l10n.dart';
import '../../core/theme.dart';
import '../../models/report.dart';
import '../../models/user.dart';
import '../../providers/auth_providers.dart';
import '../../providers/inbox_providers.dart';
import '../../providers/report_providers.dart';
import '../../widgets/common.dart';
import '../../widgets/report_tile.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  Future<void> _refresh(WidgetRef ref) async {
    ref.invalidate(homeSummaryProvider);
    try {
      await ref.read(homeSummaryProvider.future);
    } catch (_) {
      // The error state is rendered from the provider.
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ThemeData theme = Theme.of(context);
    final DsTokens ds = context.ds;
    final AppStrings l10n = ref.watch(stringsProvider);
    final AuthState auth = ref.watch(authControllerProvider);
    final User? user = auth.user;
    final AsyncValue<HomeSummary> summary = ref.watch(homeSummaryProvider);
    final AsyncValue<List<ReportSummary>> pendingFeedback =
        ref.watch(feedbackPendingProvider);

    final String universityCode = user?.university.code ?? '';
    final String eyebrow = l10n.homeEyebrow(universityCode);

    return Scaffold(
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () => _refresh(ref),
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
            children: <Widget>[
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: ds.accentSoft,
                            borderRadius: BorderRadius.circular(ds.radiusSm),
                            border: Border.all(color: ds.accentBorder),
                          ),
                          child: Text(
                            eyebrow,
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: ds.accentText,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.6,
                              fontSize: 11,
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          l10n.homeGreeting(
                            DateTime.now().hour,
                            user?.firstName,
                          ),
                          style: theme.textTheme.headlineSmall,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          l10n.homeSubtitle,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: ds.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      const _AlertsBell(),
                      const SizedBox(width: 8),
                      Semantics(
                        button: true,
                        label: l10n.openProfileA11y,
                        child: InkWell(
                          customBorder: const CircleBorder(),
                          onTap: () => context.go('/profile'),
                          child: Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              color: ds.accentSoft,
                              shape: BoxShape.circle,
                              border: Border.all(color: ds.accentBorder),
                            ),
                            alignment: Alignment.center,
                            child: Text(
                              user?.initials ?? '?',
                              style: TextStyle(
                                color: ds.accentText,
                                fontWeight: FontWeight.w700,
                                fontSize: 14,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              if (auth.isOffline) ...<Widget>[
                const SizedBox(height: 16),
                InlineMessage(
                  message: l10n.offlineBannerHome,
                  icon: Icons.wifi_off_rounded,
                  tone: InlineTone.warning,
                ),
              ],
              if (user?.roles.contains('Student') ?? false)
                pendingFeedback.when(
                  data: (List<ReportSummary> pending) => pending.isEmpty
                      ? const SizedBox.shrink()
                      : Padding(
                          padding: const EdgeInsets.only(top: 16),
                          child: _FeedbackPrompt(
                            count: pending.length,
                            l10n: l10n,
                            onTap: () {
                              if (pending.length == 1) {
                                context.push('/reports/${pending.first.id}');
                              } else {
                                ref.read(reportFilterProvider.notifier).state =
                                    ReportFilter.resolved;
                                context.go('/reports');
                              }
                            },
                          ),
                        ),
                  loading: () => const SizedBox.shrink(),
                  error: (Object error, StackTrace stack) =>
                      const SizedBox.shrink(),
                ),
              const SizedBox(height: 20),
              _ScanHeroCard(l10n: l10n, onTap: () => context.go('/scan')),
              const SizedBox(height: 10),
              _ManualReportRow(
                l10n: l10n,
                onTap: () => context.push('/report/new'),
              ),
              const SizedBox(height: 28),
              summary.when(
                loading: () => const _HomeSkeleton(),
                error: (Object error, StackTrace stack) => ApiErrorView(
                  error: error,
                  onRetry: () => ref.invalidate(homeSummaryProvider),
                ),
                data: (HomeSummary data) => Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      l10n.homeOverview,
                      style: theme.textTheme.titleMedium,
                    ),
                    const SizedBox(height: 12),
                    _AsymmetricStatsGrid(summary: data, l10n: l10n),
                    const SizedBox(height: 28),
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: Text(
                            l10n.homeRecentActivity,
                            style: theme.textTheme.titleMedium,
                          ),
                        ),
                        TextButton(
                          onPressed: () => context.go('/reports'),
                          child: Text(l10n.viewAll),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    if (data.recent.isEmpty)
                      _NoReportsYet(l10n: l10n)
                    else
                      Column(
                        children: <Widget>[
                          for (int i = 0; i < data.recent.length; i++) ...<Widget>[
                            DsEntrance(
                              delay: Duration(milliseconds: i * 45),
                              child: ReportTile(
                                report: data.recent[i],
                                onTap: () => context
                                    .push('/reports/${data.recent[i].id}'),
                              ),
                            ),
                            if (i != data.recent.length - 1)
                              const SizedBox(height: 10),
                          ],
                        ],
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FeedbackPrompt extends StatelessWidget {
  const _FeedbackPrompt({
    required this.count,
    required this.l10n,
    required this.onTap,
  });

  final int count;
  final AppStrings l10n;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final DsTokens ds = context.ds;
    return DsPressable(
      onTap: onTap,
      child: Material(
        color: ds.accentSoft,
        borderRadius: BorderRadius.circular(ds.radiusLg),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(ds.radiusLg),
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(ds.radiusLg),
              border: Border.all(color: ds.accentBorder),
            ),
            child: Row(
              children: <Widget>[
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: ds.surfaceCard,
                    borderRadius: BorderRadius.circular(ds.radiusMd),
                    border: Border.all(color: ds.accentBorder),
                  ),
                  child: Icon(
                    Icons.rate_review_outlined,
                    color: ds.accentText,
                    size: 21,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        l10n.isYourProblemSolved,
                        style: theme.textTheme.titleSmall?.copyWith(
                          color: ds.accentText,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        l10n.pendingFeedbackPrompt(count),
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: ds.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(
                  Icons.chevron_right_rounded,
                  color: ds.accentText,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ScanHeroCard extends StatelessWidget {
  const _ScanHeroCard({required this.l10n, required this.onTap});

  final AppStrings l10n;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final DsTokens ds = context.ds;
    return DsPressable(
      onTap: onTap,
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(ds.radius2xl),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(ds.radius2xl),
          child: Ink(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: <Color>[ds.heroEnd, ds.heroStart],
              ),
              borderRadius: BorderRadius.circular(ds.radius2xl),
              boxShadow: <BoxShadow>[
                BoxShadow(
                  color: ds.heroGlow,
                  blurRadius: 18,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3.5,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(ds.radiusFull),
                          ),
                          child: Text(
                            l10n.homeScanEyebrow,
                            style: const TextStyle(
                              color: Color(0xFFCCFBF1),
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.2,
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          l10n.homeScanTitle,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 21,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.3,
                            height: 1.18,
                          ),
                        ),
                        const SizedBox(height: 5),
                        Text(
                          l10n.homeScanSubtitle,
                          style: const TextStyle(
                            color: Color(0xFFCCFBF1),
                            fontSize: 14,
                            height: 1.4,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 14),
                  Container(
                    width: 58,
                    height: 58,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.24),
                      ),
                    ),
                    child: const Icon(
                      Icons.qr_code_scanner_rounded,
                      color: Colors.white,
                      size: 30,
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

class _ManualReportRow extends StatelessWidget {
  const _ManualReportRow({required this.l10n, required this.onTap});

  final AppStrings l10n;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final DsTokens ds = context.ds;
    return DsPressable(
      onTap: onTap,
      child: Card(
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
            child: Row(
              children: <Widget>[
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: ds.surfaceSunken,
                    borderRadius: BorderRadius.circular(ds.radiusMd),
                  ),
                  child: Icon(
                    Icons.edit_note_rounded,
                    color: ds.textPrimary,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        l10n.homeManualTitle,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 1),
                      Text(
                        l10n.homeManualSubtitle,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: ds.textSecondary,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(
                  Icons.arrow_forward_rounded,
                  size: 19,
                  color: ds.textSecondary,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Asymmetric bento overview: one leading metric (Open) paired with two
/// compact stacked totals so the eye has an immediate focal anchor.
class _AsymmetricStatsGrid extends StatelessWidget {
  const _AsymmetricStatsGrid({required this.summary, required this.l10n});

  final HomeSummary summary;
  final AppStrings l10n;

  @override
  Widget build(BuildContext context) {
    final DsTokens ds = context.ds;
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Expanded(
            flex: 11,
            child: _LeadStatCard(
              label: l10n.openReportsStat,
              caption: l10n.activeWithMaintenance,
              value: summary.open?.toString() ?? '-',
              icon: Icons.pending_actions_rounded,
              color: ds.warning,
              tintBg: ds.warningSoft,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            flex: 10,
            child: Column(
              children: <Widget>[
                Expanded(
                  child: _CompactStatTile(
                    label: l10n.resolvedLabel,
                    value: summary.resolved?.toString() ?? '-',
                    icon: Icons.check_circle_outline_rounded,
                    color: ds.success,
                    tintBg: ds.successSoft,
                  ),
                ),
                const SizedBox(height: 10),
                Expanded(
                  child: _CompactStatTile(
                    label: l10n.totalLabel,
                    value: '${summary.total}',
                    icon: Icons.receipt_long_outlined,
                    color: ds.accentText,
                    tintBg: ds.accentSoft,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _LeadStatCard extends StatelessWidget {
  const _LeadStatCard({
    required this.label,
    required this.caption,
    required this.value,
    required this.icon,
    required this.color,
    required this.tintBg,
  });

  final String label;
  final String caption;
  final String value;
  final IconData icon;
  final Color color;
  final Color tintBg;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final DsTokens ds = context.ds;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: <Widget>[
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: tintBg,
                borderRadius: BorderRadius.circular(ds.radiusMd),
              ),
              child: Icon(icon, size: 19, color: color),
            ),
            const SizedBox(height: 14),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  value,
                  style: TextStyle(
                    fontSize: 32,
                    fontWeight: FontWeight.w800,
                    color: ds.textPrimary,
                    height: 1.05,
                    letterSpacing: -0.8,
                    fontFeatures: const <FontFeature>[
                      FontFeature.tabularFigures(),
                    ],
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  label,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  caption,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: ds.textSecondary,
                    fontSize: 12.5,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _CompactStatTile extends StatelessWidget {
  const _CompactStatTile({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
    required this.tintBg,
  });

  final String label;
  final String value;
  final IconData icon;
  final Color color;
  final Color tintBg;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final DsTokens ds = context.ds;
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: <Widget>[
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: tintBg,
                borderRadius: BorderRadius.circular(9),
              ),
              child: Icon(icon, size: 18, color: color),
            ),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: <Widget>[
                  Text(
                    value,
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      color: ds.textPrimary,
                      height: 1.1,
                      fontFeatures: const <FontFeature>[
                        FontFeature.tabularFigures(),
                      ],
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: ds.textSecondary,
                      fontSize: 12.5,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HomeSkeleton extends StatelessWidget {
  const _HomeSkeleton();

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        const SkeletonBox(width: 96, height: 18),
        const SizedBox(height: 12),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Expanded(
                flex: 11,
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: const <Widget>[
                        SkeletonBox(width: 36, height: 36, radius: 10),
                        SizedBox(height: 22),
                        SkeletonBox(width: 48, height: 28),
                        SizedBox(height: 8),
                        SkeletonBox(width: 92, height: 13),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                flex: 10,
                child: Column(
                  children: <Widget>[
                    for (int i = 0; i < 2; i++) ...<Widget>[
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Row(
                            children: const <Widget>[
                              SkeletonBox(width: 34, height: 34, radius: 9),
                              SizedBox(width: 10),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  SkeletonBox(width: 32, height: 18),
                                  SizedBox(height: 6),
                                  SkeletonBox(width: 56, height: 11),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                      if (i == 0) const SizedBox(height: 10),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 28),
        const SkeletonBox(width: 130, height: 18),
        const SizedBox(height: 12),
        for (int i = 0; i < 2; i++) ...<Widget>[
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: const <Widget>[
                  SkeletonBox(width: 120, height: 18, radius: 999),
                  SizedBox(height: 12),
                  SkeletonBox(width: double.infinity, height: 16),
                  SizedBox(height: 12),
                  SkeletonBox(width: 160, height: 12),
                ],
              ),
            ),
          ),
          if (i == 0) const SizedBox(height: 10),
        ],
      ],
    );
  }
}

class _NoReportsYet extends StatelessWidget {
  const _NoReportsYet({required this.l10n});

  final AppStrings l10n;

  @override
  Widget build(BuildContext context) {
    final DsTokens ds = context.ds;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: ds.accentSoft,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: ds.accentBorder),
              ),
              child: Icon(
                Icons.receipt_long_outlined,
                color: ds.accentText,
                size: 22,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    l10n.noReportsYetTitle,
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    l10n.noReportsYetHomeMsg,
                    style: Theme.of(context)
                        .textTheme
                        .bodySmall
                        ?.copyWith(color: ds.textSecondary),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Bell in the home header. Opens the inbox; the badge is the live unread
/// count so a new notification is visible without pulling to refresh.
class _AlertsBell extends ConsumerWidget {
  const _AlertsBell();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final DsTokens ds = context.ds;
    final AppStrings l10n = ref.watch(stringsProvider);
    final int unread = ref.watch(unreadBadgeProvider).valueOrNull ?? 0;

    return Semantics(
      button: true,
      label: l10n.alertsBellA11y(unread),
      child: Material(
        color: ds.surfaceCard,
        shape: CircleBorder(side: BorderSide(color: ds.borderDefault)),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: () => context.go('/alerts'),
          child: SizedBox(
            width: 44,
            height: 44,
            child: Center(
              child: Badge(
                isLabelVisible: unread > 0,
                backgroundColor: ds.danger,
                label: Text(unread > 99 ? '99+' : '$unread'),
                child: Icon(
                  Icons.notifications_outlined,
                  size: 22,
                  color: ds.textPrimary,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
