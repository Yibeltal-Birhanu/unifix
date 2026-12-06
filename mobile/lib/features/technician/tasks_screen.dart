import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/status_labels.dart';
import '../../models/technician.dart';
import '../../providers/report_providers.dart';
import '../../widgets/common.dart';

class TasksScreen extends ConsumerWidget {
  const TasksScreen({super.key, required this.tab});

  final TechnicianTaskTab tab;

  Future<void> _refresh(WidgetRef ref) async {
    ref.invalidate(assignmentsProvider(tab));
    try {
      await ref.read(assignmentsProvider(tab).future);
    } catch (_) {
      // Rendered by the provider's error state.
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ThemeData theme = Theme.of(context);
    final AsyncValue<AssignmentPage> tasks = ref.watch(
      assignmentsProvider(tab),
    );

    return Scaffold(
      appBar: AppBar(
        title: Text(tab.label),
        actions: <Widget>[
          IconButton(
            tooltip: 'Refresh',
            onPressed: () => _refresh(ref),
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: tasks.when(
        loading: () => const LoadingListSkeleton(),
        error: (Object error, StackTrace stack) => ApiErrorView(
          error: error,
          onRetry: () => ref.invalidate(assignmentsProvider(tab)),
        ),
        data: (AssignmentPage page) => RefreshIndicator(
          onRefresh: () => _refresh(ref),
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
            children: <Widget>[
              _OverviewBanner(tab: tab, page: page),
              if (page.items.isNotEmpty) ...<Widget>[
                const SizedBox(height: 14),
                if (tab == TechnicianTaskTab.active) _sortHint(theme),
                const SizedBox(height: 8),
                for (int i = 0; i < page.items.length; i++) ...<Widget>[
                  if (i > 0) const SizedBox(height: 12),
                  AssignmentTile(
                    task: page.items[i],
                    onTap: () =>
                        context.push('/tasks/${page.items[i].reportId}'),
                  ),
                ],
              ] else
                SizedBox(height: 360, child: _emptyState(context, tab)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _sortHint(ThemeData theme) {
    return Row(
      children: <Widget>[
        const Icon(Icons.swap_vert_rounded, size: 16, color: AppColors.muted),
        const SizedBox(width: 5),
        Text(
          'Overdue first, then nearest deadline',
          style: theme.textTheme.bodySmall?.copyWith(color: AppColors.muted),
        ),
      ],
    );
  }

  Widget _emptyState(BuildContext context, TechnicianTaskTab tab) {
    return switch (tab) {
      TechnicianTaskTab.active => const EmptyState(
        icon: Icons.task_alt_rounded,
        title: 'No tasks assigned',
        message:
            'When the maintenance office assigns a job, it will appear here.',
      ),
      TechnicianTaskTab.history => const EmptyState(
        icon: Icons.history_rounded,
        title: 'No completed work yet',
        message: 'Verified jobs appear here after the office checks your work.',
      ),
    };
  }
}

class _OverviewBanner extends StatelessWidget {
  const _OverviewBanner({required this.tab, required this.page});

  final TechnicianTaskTab tab;
  final AssignmentPage page;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final bool active = tab == TechnicianTaskTab.active;
    final int overdue = page.items
        .where((AssignmentItem task) => task.isOverdue)
        .length;
    final Color color = active
        ? (overdue > 0 ? AppColors.warning : AppColors.primary)
        : AppColors.success;
    final IconData icon = active
        ? (overdue > 0
              ? Icons.priority_high_rounded
              : Icons.assignment_turned_in_outlined)
        : Icons.verified_outlined;
    final String title = active
        ? '${page.total} ${page.total == 1 ? 'active job' : 'active jobs'}'
        : '${page.total} completed ${page.total == 1 ? 'job' : 'jobs'}';
    final String subtitle = active
        ? overdue > 0
              ? '$overdue overdue. Start with the oldest deadline.'
              : 'Sorted by overdue first, then nearest deadline.'
        : 'Checked and closed by the maintenance office.';

    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.18)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(icon, color: color, size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  title,
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: AppColors.ink,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  subtitle,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: AppColors.muted,
                    height: 1.4,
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

class AssignmentTile extends StatelessWidget {
  const AssignmentTile({super.key, required this.task, required this.onTap});

  final AssignmentItem task;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final StatusInfo status = statusInfoFor(task.status);
    final bool resolved = isResolvedStatus(task.status);
    final bool highPriority =
        task.priority == 'High' || task.priority == 'Urgent';

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Stack(
          children: <Widget>[
            Positioned(
              left: 0,
              top: 0,
              bottom: 0,
              child: Container(width: 4, color: status.color),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 15, 14, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      StatusBadge(status: task.status),
                      const Spacer(),
                      if (highPriority) PriorityBadge(priority: task.priority),
                    ],
                  ),
                  const SizedBox(height: 11),
                  Text(task.title, style: theme.textTheme.titleMedium),
                  const SizedBox(height: 3),
                  Text(
                    task.referenceNumber,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: AppColors.muted,
                    ),
                  ),
                  const SizedBox(height: 11),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Icon(
                        Icons.arrow_forward_rounded,
                        size: 17,
                        color: status.color,
                      ),
                      const SizedBox(width: 7),
                      Expanded(
                        child: Text(
                          technicianNextStepFor(task.status),
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: AppColors.ink,
                            height: 1.4,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 11),
                  _metaRow(theme, Icons.place_outlined, task.locationDisplay),
                  const SizedBox(height: 4),
                  _metaRow(theme, Icons.category_outlined, task.categoryName),
                  if (task.hasFeedback || resolved) ...<Widget>[
                    const SizedBox(height: 12),
                    Row(
                      children: <Widget>[
                        _studentVerificationPill(theme),
                        if (resolved) ...<Widget>[
                          const Spacer(),
                          const Icon(
                            Icons.chevron_right_rounded,
                            size: 20,
                            color: AppColors.muted,
                          ),
                        ],
                      ],
                    ),
                  ],
                  if (!resolved) ...<Widget>[
                    const SizedBox(height: 12),
                    Row(
                      children: <Widget>[
                        _deadlinePill(theme),
                        const Spacer(),
                        const Icon(
                          Icons.chevron_right_rounded,
                          size: 20,
                          color: AppColors.muted,
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _metaRow(ThemeData theme, IconData icon, String text) {
    return Row(
      children: <Widget>[
        Icon(icon, size: 16, color: AppColors.muted),
        const SizedBox(width: 7),
        Expanded(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodySmall?.copyWith(color: AppColors.muted),
          ),
        ),
      ],
    );
  }

  Widget _studentVerificationPill(ThemeData theme) {
    final bool verified = task.hasFeedback;
    final Color color = verified ? AppColors.success : AppColors.warning;
    final IconData icon =
        verified ? Icons.star_rounded : Icons.hourglass_top_rounded;
    final String label = verified
        ? (task.feedbackRating != null
              ? 'Student verified · ${task.feedbackRating}/5'
              : 'Student verified')
        : 'Awaiting student verification';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.09),
        borderRadius: BorderRadius.circular(7),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(icon, size: 15, color: color),
          const SizedBox(width: 5),
          Text(
            label,
            style: theme.textTheme.labelSmall?.copyWith(
              color: color,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _deadlinePill(ThemeData theme) {
    final String label = dueBadgeLabel(task.dueAt, isOverdue: task.isOverdue);
    final bool soon = label == 'Due today' || label == 'Due tomorrow';
    final Color color = task.isOverdue
        ? AppColors.danger
        : soon
        ? AppColors.warning
        : AppColors.muted;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(7),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(Icons.schedule_rounded, size: 14, color: color),
          const SizedBox(width: 5),
          Text(
            label,
            style: theme.textTheme.labelSmall?.copyWith(
              color: color,
              fontWeight: task.isOverdue ? FontWeight.w700 : FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
