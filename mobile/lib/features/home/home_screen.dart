import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/l10n/l10n.dart';
import '../../core/roles.dart';
import '../../core/storage/dashboard_cache.dart';
import '../../core/theme.dart';
import '../../models/report.dart';
import '../../models/user.dart';
import '../../providers/auth_providers.dart';
import '../../providers/inbox_providers.dart';
import '../../providers/dashboard_cache_provider.dart';
import '../../providers/report_providers.dart';
import '../../widgets/app_shell.dart';
import '../../widgets/cache_notice.dart';
import '../../widgets/common.dart';
import '../../widgets/report_tile.dart';
import '../../widgets/unifix_mark.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  Future<void> _refresh(WidgetRef ref) async {
    ref.invalidate(feedbackPendingProvider);
    ref.invalidate(unreadBadgeProvider);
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
    final live = ref.watch(homeSummaryProvider);
    final summary = dashboardView(
      ref,
      CacheSlot.home,
      live,
      HomeSummary.fromCache,
    );
    final AsyncValue<List<ReportSummary>> pendingFeedback = ref.watch(
      feedbackPendingProvider,
    );

    final tour = TourTargets.of(context);
    void reports(ReportFilter filter) {
      ref.read(reportFilterProvider.notifier).state = filter;
      context.go('/reports');
    }

    return Scaffold(
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () => _refresh(ref),
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(18, 18, 18, 28),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.account_balance_outlined,
                      size: 17,
                      color: ds.accentText,
                    ),
                    const SizedBox(width: 7),
                    Expanded(
                      child: Text(
                        l10n.homeEyebrow(user?.university.code ?? ''),
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: ds.accentText,
                          letterSpacing: 1.1,
                        ),
                      ),
                    ),
                    SizedBox(key: tour?.alerts, child: const _AlertsBell()),
                    const SizedBox(width: 10),
                    IconButton(
                      tooltip: l10n.openProfileA11y,
                      onPressed: () => context.go('/profile'),
                      style: IconButton.styleFrom(
                        backgroundColor: ds.accentSoft,
                      ),
                      icon: Text(
                        user?.initials ?? '?',
                        style: theme.textTheme.labelLarge?.copyWith(
                          color: ds.accentText,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Text(
                  l10n.homeGreeting(DateTime.now().hour, user?.firstName),
                  style: theme.textTheme.headlineSmall?.copyWith(
                    fontSize: 27,
                    letterSpacing: -0.85,
                  ),
                ),
                const SizedBox(height: 5),
                Text(l10n.homeSubtitle, style: theme.textTheme.bodySmall),
                if (auth.isOffline &&
                    summary.savedAt == null &&
                    live.isLoading) ...[
                  const SizedBox(height: 12),
                  InlineMessage(
                    message: l10n.offlineBannerHome,
                    icon: Icons.wifi_off_rounded,
                    tone: InlineTone.warning,
                  ),
                ],
                const SizedBox(height: 20),
                DsPressable(
                  key: tour?.scan,
                  onTap: () => context.go('/scan'),
                  child: Material(
                    borderRadius: BorderRadius.circular(ds.radiusXl),
                    clipBehavior: Clip.antiAlias,
                    child: Ink(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [ds.heroEnd, ds.heroStart],
                        ),
                      ),
                      child: InkWell(
                        onTap: () => context.go('/scan'),
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(20, 20, 8, 18),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      l10n.homeScanTitle,
                                      style: theme.textTheme.titleLarge
                                          ?.copyWith(
                                            color: Colors.white,
                                            fontWeight: FontWeight.w800,
                                            letterSpacing: -0.55,
                                          ),
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      l10n.homeScanSubtitle,
                                      style: theme.textTheme.bodySmall
                                          ?.copyWith(
                                            color: const Color(0xFFC6EAE9),
                                          ),
                                    ),
                                    const SizedBox(height: 16),
                                    Container(
                                      decoration: BoxDecoration(
                                        color: const Color(0xFF96F5D8),
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 14,
                                        vertical: 9,
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Flexible(
                                            child: Text(
                                              l10n.navScan,
                                              style: theme.textTheme.labelLarge
                                                  ?.copyWith(
                                                    color: const Color(
                                                      0xFF073A42,
                                                    ),
                                                  ),
                                            ),
                                          ),
                                          const SizedBox(width: 10),
                                          const Icon(
                                            Icons.arrow_forward_rounded,
                                            size: 18,
                                            color: Color(0xFF073A42),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              UniFixMark(
                                size: (MediaQuery.sizeOf(context).width * 0.31)
                                    .clamp(82, 142),
                                qr: true,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Card(
                  key: tour?.manual,
                  clipBehavior: Clip.antiAlias,
                  child: ListTile(
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 5,
                    ),
                    leading: Icon(
                      Icons.edit_note_rounded,
                      size: 28,
                      color: ds.accentText,
                    ),
                    title: Text(
                      l10n.homeManualTitle,
                      style: theme.textTheme.titleSmall,
                    ),
                    subtitle: Text(
                      l10n.homeManualSubtitle,
                      style: theme.textTheme.bodySmall,
                    ),
                    trailing: Icon(
                      Icons.chevron_right_rounded,
                      color: ds.textSecondary,
                    ),
                    onTap: () => context.push('/report/new'),
                  ),
                ),
                if (isReportingMember(user?.roles) &&
                    (pendingFeedback.valueOrNull?.isNotEmpty ?? false)) ...[
                  const SizedBox(height: 12),
                  _FeedbackPrompt(
                    count: pendingFeedback.requireValue.length,
                    l10n: l10n,
                    onTap: () {
                      final pending = pendingFeedback.requireValue;
                      if (pending.length == 1) {
                        context.push('/reports/${pending.first.id}');
                      } else {
                        reports(ReportFilter.resolved);
                      }
                    },
                  ),
                ],
                const SizedBox(height: 22),
                if (summary.savedAt case final savedAt?)
                  CacheNotice(
                    savedAt: savedAt,
                    refreshing: live.isLoading,
                    onRetry: () => _refresh(ref),
                  ),
                summary.state.when(
                  loading: () => const Column(
                    children: [
                      SkeletonBox(
                        width: double.infinity,
                        height: 95,
                        radius: 17,
                      ),
                      SizedBox(height: 20),
                      SkeletonBox(
                        width: double.infinity,
                        height: 140,
                        radius: 17,
                      ),
                    ],
                  ),
                  error: (error, _) => ApiErrorView(
                    error: error,
                    onRetry: () => ref.invalidate(homeSummaryProvider),
                  ),
                  data: (data) => Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        l10n.homeOverview,
                        style: theme.textTheme.titleMedium,
                      ),
                      const SizedBox(height: 10),
                      Card(
                        clipBehavior: Clip.antiAlias,
                        child: IntrinsicHeight(
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              for (final (filter, count, label, color) in [
                                (
                                  ReportFilter.open,
                                  data.open,
                                  l10n.openReportsStat,
                                  ds.warning,
                                ),
                                (
                                  ReportFilter.resolved,
                                  data.resolved,
                                  l10n.resolvedLabel,
                                  ds.success,
                                ),
                                (
                                  ReportFilter.all,
                                  data.total,
                                  l10n.totalLabel,
                                  ds.info,
                                ),
                              ]) ...[
                                if (filter != ReportFilter.open)
                                  const VerticalDivider(
                                    width: 1,
                                    indent: 18,
                                    endIndent: 18,
                                  ),
                                Expanded(
                                  child: InkWell(
                                    onTap: () => reports(filter),
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 15,
                                        horizontal: 4,
                                      ),
                                      child: Column(
                                        children: [
                                          Text(
                                            count?.toString() ?? '–',
                                            style: theme.textTheme.headlineSmall
                                                ?.copyWith(color: color),
                                          ),
                                          const SizedBox(height: 4),
                                          Text(
                                            label,
                                            textAlign: TextAlign.center,
                                            style: theme.textTheme.bodySmall
                                                ?.copyWith(
                                                  fontSize: 12.5,
                                                  fontWeight: FontWeight.w500,
                                                ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              l10n.homeRecentActivity,
                              style: theme.textTheme.titleMedium,
                            ),
                          ),
                          TextButton(
                            onPressed: () => reports(ReportFilter.all),
                            child: Text(l10n.viewAll),
                          ),
                        ],
                      ),
                      if (data.recent.isEmpty) _NoReportsYet(l10n: l10n),
                      for (final item in data.recent)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: ReportTile(
                            report: item,
                            onTap: () => context.push('/reports/${item.id}'),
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
                Icon(Icons.chevron_right_rounded, color: ds.accentText),
              ],
            ),
          ),
        ),
      ),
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
                    style: Theme.of(
                      context,
                    ).textTheme.bodySmall?.copyWith(color: ds.textSecondary),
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
            width: 48,
            height: 48,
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
