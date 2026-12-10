import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/l10n/l10n.dart';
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
    final DsTokens ds = context.ds;
    final AppStrings l10n = ref.watch(stringsProvider);
    final AsyncValue<AssignmentPage> tasks = ref.watch(assignmentsProvider(tab));

    return Scaffold(
      appBar: AppBar(
        title: Text(tab == TechnicianTaskTab.active ? l10n.navMyTasks : l10n.navWorkHistory),
        actions: <Widget>[
          IconButton(
            tooltip: l10n.refresh,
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
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            children: <Widget>[
              _OverviewBanner(tab: tab, page: page),
              const SizedBox(height: 14),
              if (page.items.isNotEmpty) ...<Widget>[
                if (tab == TechnicianTaskTab.active)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Row(
                      children: <Widget>[
                        Icon(Icons.swap_vert_rounded, size: 16, color: ds.textSecondary),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            'Overdue first, then nearest deadline',
                            style: theme.textTheme.bodySmall?.copyWith(color: ds.textSecondary),
                          ),
                        ),
                      ],
                    ),
                  ),
                for (int i = 0; i < page.items.length; i++) ...<Widget>[
                  if (i > 0) const SizedBox(height: 12),
                  DsEntrance(
                    delay: Duration(milliseconds: 30 * (i > 6 ? 6 : i)),
                    child: AssignmentTile(
                      task: page.items[i],
                      onTap: () => context.push('/tasks/${page.items[i].reportId}'),
                    ),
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

  Widget _emptyState(BuildContext context, TechnicianTaskTab tab) {
    return switch (tab) {
      TechnicianTaskTab.active => const EmptyState(
          icon: Icons.task_alt_rounded,
          title: 'No tasks assigned',
          message: 'When the maintenance office assigns a job, it will appear here.',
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
    final DsTokens ds = context.ds;
    final bool active = tab == TechnicianTaskTab.active;
    final int overdue = page.items.where((AssignmentItem task) => task.isOverdue).length;
    final Color color = active ? (overdue > 0 ? ds.warning : ds.accentText) : ds.success;
    final Color bg = active ? (overdue > 0 ? ds.warningSoft : ds.accentSoft) : ds.successSoft;
    final IconData icon = active
        ? (overdue > 0 ? Icons.priority_high_rounded : Icons.assignment_turned_in_outlined)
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
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: ds.surfaceCard,
        borderRadius: BorderRadius.circular(ds.radiusXl),
        border: Border.all(color: ds.borderDefault),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(ds.radiusMd),
              border: Border.all(color: color.withValues(alpha: 0.18)),
            ),
            child: Icon(icon, color: color, size: 24),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(title, style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
                const SizedBox(height: 4),
                Text(subtitle, style: theme.textTheme.bodySmall?.copyWith(color: ds.textSecondary, height: 1.45)),
                if (active && overdue > 0) ...<Widget>[
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(ds.radiusFull), border: Border.all(color: color.withValues(alpha: 0.2))),
                    child: Text('$overdue overdue', style: theme.textTheme.labelSmall?.copyWith(color: color, fontWeight: FontWeight.w700)),
                  ),
                ],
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
    final DsTokens ds = context.ds;
    final StatusInfo status = statusInfoFor(task.status);
    final bool resolved = isResolvedStatus(task.status);
    final bool highPriority = task.priority == 'High' || task.priority == 'Urgent';

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Stack(
          children: <Widget>[
            Positioned(left: 0, top: 0, bottom: 0, child: Container(width: 4, color: status.color)),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 16, 14, 14),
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
                  const SizedBox(height: 12),
                  Text(task.title, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 3),
                  Text(task.referenceNumber, style: theme.textTheme.bodySmall?.copyWith(color: ds.textSecondary, fontWeight: FontWeight.w500)),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(color: ds.surfaceRaised, borderRadius: BorderRadius.circular(ds.radiusMd)),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Icon(Icons.arrow_forward_rounded, size: 17, color: status.color),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            technicianNextStepFor(task.status),
                            style: theme.textTheme.bodySmall?.copyWith(color: ds.textPrimary, height: 1.4, fontWeight: FontWeight.w500),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  _metaRow(theme, ds, Icons.place_outlined, task.locationDisplay),
                  const SizedBox(height: 5),
                  _metaRow(theme, ds, Icons.category_outlined, task.categoryName),
                  const SizedBox(height: 14),
                  Row(
                    children: <Widget>[
                      if (task.hasFeedback || resolved)
                        Expanded(child: Align(alignment: Alignment.centerLeft, child: _studentVerificationPill(theme, ds)))
                      else
                        _deadlinePill(theme, ds),
                      const SizedBox(width: 8),
                      Icon(Icons.chevron_right_rounded, size: 20, color: ds.textSecondary),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _metaRow(ThemeData theme, DsTokens ds, IconData icon, String text) {
    return Row(
      children: <Widget>[
        Icon(icon, size: 16, color: ds.textSecondary),
        const SizedBox(width: 7),
        Expanded(
          child: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.bodySmall?.copyWith(color: ds.textSecondary)),
        ),
      ],
    );
  }

  Widget _studentVerificationPill(ThemeData theme, DsTokens ds) {
    final bool verified = task.hasFeedback;
    final Color color = verified ? ds.success : ds.warning;
    final Color bg = verified ? ds.successSoft : ds.warningSoft;
    final IconData icon = verified ? Icons.star_rounded : Icons.hourglass_top_rounded;
    final String label = verified
        ? (task.feedbackRating != null ? 'Student verified · ${task.feedbackRating}/5' : 'Student verified')
        : 'Awaiting student verification';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(ds.radiusFull), border: Border.all(color: color.withValues(alpha: 0.18))),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(icon, size: 15, color: color),
          const SizedBox(width: 5),
          Flexible(child: Text(label, style: theme.textTheme.labelSmall?.copyWith(color: color, fontWeight: FontWeight.w700))),
        ],
      ),
    );
  }

  Widget _deadlinePill(ThemeData theme, DsTokens ds) {
    final String label = dueBadgeLabel(task.dueAt, isOverdue: task.isOverdue);
    final bool soon = label == 'Due today' || label == 'Due tomorrow';
    final Color color = task.isOverdue ? ds.danger : (soon ? ds.warning : ds.textSecondary);
    final Color bg = task.isOverdue ? ds.dangerSoft : (soon ? ds.warningSoft : ds.surfaceRaised);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(ds.radiusFull), border: Border.all(color: color.withValues(alpha: 0.16))),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(Icons.schedule_rounded, size: 14, color: color),
          const SizedBox(width: 5),
          Text(label, style: theme.textTheme.labelSmall?.copyWith(color: color, fontWeight: task.isOverdue ? FontWeight.w700 : FontWeight.w600)),
        ],
      ),
    );
  }
}
