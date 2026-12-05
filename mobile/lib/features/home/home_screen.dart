import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme.dart';
import '../../core/utils/formatters.dart';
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
    final AuthState auth = ref.watch(authControllerProvider);
    final User? user = auth.user;
    final AsyncValue<HomeSummary> summary = ref.watch(homeSummaryProvider);
    final AsyncValue<List<ReportSummary>> pendingFeedback =
        ref.watch(feedbackPendingProvider);

    return Scaffold(
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () => _refresh(ref),
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
            children: <Widget>[
              Row(
                children: <Widget>[
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          'UniFix',
                          style: theme.textTheme.labelMedium
                              ?.copyWith(color: AppColors.primary, letterSpacing: 0.4),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${greetingForHour(DateTime.now().hour)}, ${user?.firstName ?? 'there'}',
                          style: theme.textTheme.headlineSmall,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'What needs fixing today?',
                          style: theme.textTheme.bodyMedium
                              ?.copyWith(color: AppColors.muted),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  const _AlertsBell(),
                  const SizedBox(width: 8),
                  CircleAvatar(
                    radius: 23,
                    backgroundColor: AppColors.primary.withValues(alpha: 0.12),
                    child: Text(
                      user?.initials ?? '?',
                      style: const TextStyle(
                        color: AppColors.primary,
                        fontWeight: FontWeight.w700,
                        fontSize: 15,
                      ),
                    ),
                  ),
                ],
              ),
              if (auth.isOffline) ...<Widget>[
                const SizedBox(height: 16),
                const InlineMessage(
                  message: 'You are offline. Showing the details saved on this device.',
                  icon: Icons.wifi_off_rounded,
                  tone: InlineTone.warning,
                ),
              ],
              if (user?.roles.contains('Student') ?? false)
                pendingFeedback.when(
                      data: (List<ReportSummary> pending) => pending.isEmpty
                          ? const SizedBox.shrink()
                          : Padding(
                              padding: const EdgeInsets.only(bottom: 16),
                              child: _FeedbackPrompt(
                                count: pending.length,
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
                      error: (Object error, StackTrace stack) => const SizedBox.shrink(),
                    ),
              const SizedBox(height: 24),
              _ScanCta(onTap: () => context.go('/scan')),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: () => context.push('/report/new'),
                icon: const Icon(Icons.edit_note_rounded, size: 22),
                label: const Text('Report a problem'),
              ),
              const SizedBox(height: 28),
              Text('Your reports', style: theme.textTheme.titleMedium),
              const SizedBox(height: 12),
              summary.when(
                loading: () => const _HomeSkeleton(),
                error: (Object error, StackTrace stack) => ApiErrorView(
                  error: error,
                  onRetry: () => ref.invalidate(homeSummaryProvider),
                ),
                data: (HomeSummary data) => Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    _StatsRow(summary: data),
                    const SizedBox(height: 24),
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: Text(
                            'Recent reports',
                            style: theme.textTheme.titleMedium,
                          ),
                        ),
                        TextButton(
                          onPressed: () => context.go('/reports'),
                          child: const Text('View all'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    if (data.recent.isEmpty)
                      const _NoReportsYet()
                    else
                      Column(
                        children: <Widget>[
                          for (int i = 0; i < data.recent.length; i++) ...<Widget>[
                            ReportTile(
                              report: data.recent[i],
                              onTap: () => context.push('/reports/${data.recent[i].id}'),
                            ),
                            if (i != data.recent.length - 1)
                              const SizedBox(height: 12),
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
  const _FeedbackPrompt({required this.count, required this.onTap});

  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Material(
      color: AppColors.primary.withValues(alpha: 0.08),
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: <Widget>[
              const Icon(Icons.rate_review_rounded,
                  color: AppColors.primary, size: 26),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text('Is your problem solved?',
                        style: theme.textTheme.titleSmall),
                    const SizedBox(height: 3),
                    Text(
                      count == 1
                          ? 'One approved fix is waiting for your feedback.'
                          : '$count approved fixes are waiting for your feedback.',
                      style:
                          theme.textTheme.bodySmall?.copyWith(color: AppColors.muted),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right_rounded, color: AppColors.primary),
            ],
          ),
        ),
      ),
    );
  }
}

class _ScanCta extends StatelessWidget {
  const _ScanCta({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.primary,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 18),
          child: Row(
            children: <Widget>[
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(Icons.qr_code_scanner_rounded,
                    color: Colors.white, size: 27),
              ),
              const SizedBox(width: 14),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'Scan QR code',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 19,
                        fontWeight: FontWeight.w700,
                        height: 1.2,
                      ),
                    ),
                    SizedBox(height: 3),
                    Text(
                      'Point at the label on the door',
                      style: TextStyle(
                        color: Colors.white70,
                        fontSize: 14,
                        height: 1.3,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.arrow_forward_rounded, color: Colors.white, size: 22),
            ],
          ),
        ),
      ),
    );
  }
}

class _StatsRow extends StatelessWidget {
  const _StatsRow({required this.summary});

  final HomeSummary summary;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        Expanded(
          child: _StatCard(
            label: 'Total',
            value: '${summary.total}',
            color: AppColors.primary,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _StatCard(
            label: 'Open',
            value: summary.open?.toString() ?? '—',
            color: AppColors.warning,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _StatCard(
            label: 'Resolved',
            value: summary.resolved?.toString() ?? '—',
            color: AppColors.success,
          ),
        ),
      ],
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({required this.label, required this.value, required this.color});

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              value,
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w700,
                color: color,
                height: 1.15,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              label,
              style: Theme.of(context)
                  .textTheme
                  .bodySmall
                  ?.copyWith(color: AppColors.muted),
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
        Row(
          children: <Widget>[
            for (int i = 0; i < 3; i++) ...<Widget>[
              Expanded(
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: const <Widget>[
                        SkeletonBox(width: 34, height: 24),
                        SizedBox(height: 8),
                        SkeletonBox(width: 50, height: 11),
                      ],
                    ),
                  ),
                ),
              ),
              if (i != 2) const SizedBox(width: 10),
            ],
          ],
        ),
        const SizedBox(height: 24),
        const SkeletonBox(width: 130, height: 16),
        const SizedBox(height: 12),
        for (int i = 0; i < 2; i++) ...<Widget>[
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: const <Widget>[
                  SkeletonBox(width: 120, height: 12),
                  SizedBox(height: 12),
                  SkeletonBox(width: double.infinity, height: 16),
                  SizedBox(height: 12),
                  SkeletonBox(width: 160, height: 12),
                ],
              ),
            ),
          ),
          if (i == 0) const SizedBox(height: 12),
        ],
      ],
    );
  }
}

class _NoReportsYet extends StatelessWidget {
  const _NoReportsYet();

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.08),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.receipt_long_outlined,
                      color: AppColors.primary, size: 21),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'No reports yet',
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              'Scan the QR code on a room or building label to report your first problem.',
              style: Theme.of(context)
                  .textTheme
                  .bodySmall
                  ?.copyWith(color: AppColors.muted),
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
    final int unread = ref.watch(unreadBadgeProvider).valueOrNull ?? 0;

    return Semantics(
      button: true,
      label: unread > 0 ? 'Alerts, $unread unread' : 'Alerts',
      child: IconButton(
        onPressed: () => context.go('/alerts'),
        icon: Badge(
          isLabelVisible: unread > 0,
          label: Text(unread > 99 ? '99+' : '$unread'),
          child: const Icon(Icons.notifications_outlined, size: 24),
        ),
      ),
    );
  }
}
