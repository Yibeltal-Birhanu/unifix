import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/l10n/l10n.dart';
import '../../core/theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/status_labels.dart';
import '../../models/technician.dart';
import '../../providers/dashboard_cache_provider.dart';
import '../../providers/report_providers.dart';
import '../../widgets/app_shell.dart';
import '../../widgets/cache_notice.dart';
import '../../widgets/common.dart';
import '../../widgets/unifix_mark.dart';

class TasksScreen extends ConsumerStatefulWidget {
  const TasksScreen({super.key, required this.tab});

  final TechnicianTaskTab tab;

  @override
  ConsumerState<TasksScreen> createState() => _TasksScreenState();
}

class _TasksScreenState extends ConsumerState<TasksScreen> {
  String? _status;

  Future<void> _refresh() async {
    ref.invalidate(assignmentsProvider(widget.tab));
    try {
      await ref.read(assignmentsProvider(widget.tab).future);
    } catch (_) {
      // Rendered by the provider's error state.
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = ref.watch(stringsProvider);
    final live = ref.watch(assignmentsProvider(widget.tab));
    final tasks = dashboardView(
      ref,
      widget.tab.cacheSlot,
      live,
      AssignmentPage.fromJson,
    );
    final active = widget.tab == TechnicianTaskTab.active;
    final theme = Theme.of(context).textTheme;
    final ds = context.ds;
    return Scaffold(
      appBar: AppBar(
        title: Text(l.technicianTabLabel(widget.tab.apiStatus)),
        actions: [
          IconButton(
            tooltip: l.refresh,
            onPressed: _refresh,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: tasks.state.when(
        loading: () => const LoadingListSkeleton(),
        error: (error, _) => ApiErrorView(error: error, onRetry: _refresh),
        data: (page) {
          final statuses = page.items.map((t) => t.status).toSet();
          final selected = statuses.contains(_status) ? _status : null;
          final items = selected == null
              ? page.items
              : page.items.where((t) => t.status == selected).toList();
          final overdue = page.items.where((t) => t.isOverdue).length;
          return RefreshIndicator(
            onRefresh: _refresh,
            child: ListView.builder(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 24),
              itemCount: items.length + 1,
              itemBuilder: (context, index) {
                if (index == 0) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (tasks.savedAt case final savedAt?)
                        CacheNotice(
                          savedAt: savedAt,
                          refreshing: live.isLoading,
                          onRetry: _refresh,
                        ),
                      Container(
                        padding: const EdgeInsets.fromLTRB(20, 18, 8, 18),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [ds.heroEnd, ds.heroStart],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                          borderRadius: BorderRadius.circular(ds.radiusXl),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    active
                                        ? l.activeJobsCount(page.total)
                                        : l.completedJobsCount(page.total),
                                    style: theme.headlineSmall?.copyWith(
                                      color: Colors.white,
                                    ),
                                  ),
                                  if (page.items.isNotEmpty) ...[
                                    const SizedBox(height: 8),
                                    Text(
                                      active
                                          ? (overdue > 0
                                                ? l.overdueJobsBanner(overdue)
                                                : l.techSortHint)
                                          : l.checkedAndClosedByOffice,
                                      style: theme.bodySmall?.copyWith(
                                        color: active && overdue > 0
                                            ? const Color(0xFFFFE1A3)
                                            : const Color(0xFFD1F2F3),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                            const UniFixMark(size: 96),
                          ],
                        ),
                      ),
                      if (active && statuses.length > 1) ...[
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          children: [
                            for (final status in [null, ...statuses])
                              ChoiceChip(
                                selected: selected == status,
                                showCheckmark: false,
                                label: Text(
                                  status == null
                                      ? l.reportFilterLabel('all')
                                      : l.statusLabel(status),
                                ),
                                labelStyle: theme.labelMedium?.copyWith(
                                  color: selected == status
                                      ? ds.onAction
                                      : ds.textSecondary,
                                ),
                                selectedColor: ds.actionPrimary,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 4,
                                  vertical: 5,
                                ),
                                onSelected: (on) => setState(
                                  () => _status = on ? status : null,
                                ),
                              ),
                          ],
                        ),
                      ],
                      if (items.isEmpty)
                        EmptyState(
                          icon: active
                              ? Icons.task_alt_rounded
                              : Icons.history_rounded,
                          title: active
                              ? l.noTasksAssignedTitle
                              : l.noCompletedWorkTitle,
                          message: active
                              ? l.noTasksAssignedMsg
                              : l.noCompletedWorkMsg,
                        ),
                      const SizedBox(height: 14),
                    ],
                  );
                }
                final task = items[index - 1];
                return Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: AssignmentTile(
                    key: active && index == 1
                        ? TourTargets.of(context)?.job
                        : null,
                    task: task,
                    onTap: () => context.push('/tasks/${task.reportId}'),
                  ),
                );
              },
            ),
          );
        },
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
    final ds = context.ds;
    final theme = Theme.of(context).textTheme;
    final completed = isResolvedStatus(task.status) || task.hasFeedback;
    return L10nConsumer(
      builder: (context, l) {
        final deadline = dueBadgeLabel(
          task.dueAt,
          isOverdue: task.isOverdue,
          l10n: l,
        );
        final color = completed
            ? (task.hasFeedback ? ds.success : ds.textSecondary)
            : task.isOverdue
            ? ds.danger
            : deadline == l.dueToday
            ? ds.warning
            : ds.textSecondary;
        final action = switch (task.status) {
          'Assigned' => l.acceptTask,
          'InProgress' => l.workActionsTitle,
          'OnHold' => l.resumeTask,
          _ => l.reportDetailsTitle,
        };
        return Card(
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      StatusBadge(status: task.status),
                      if (task.priority == 'High' || task.priority == 'Urgent')
                        PriorityBadge(priority: task.priority),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    task.title,
                    style: theme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    [
                      task.referenceNumber,
                      l.categoryNameFor(task.categoryName),
                    ].where((s) => s.isNotEmpty).join('  ·  '),
                    style: theme.bodySmall,
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Icon(
                        Icons.place_outlined,
                        size: 18,
                        color: ds.textSecondary,
                      ),
                      const SizedBox(width: 7),
                      Expanded(
                        child: Text(
                          task.locationDisplay,
                          style: theme.bodyMedium,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Icon(
                        completed
                            ? Icons.rate_review_outlined
                            : Icons.schedule_rounded,
                        size: 17,
                        color: color,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          completed
                              ? (task.hasFeedback
                                    ? l.studentVerifiedBadge(
                                        task.feedbackRating,
                                      )
                                    : l.awaitingVerification)
                              : deadline,
                          style: theme.bodySmall?.copyWith(
                            color: color,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const Divider(height: 26),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          action,
                          style: theme.labelLarge?.copyWith(
                            color: ds.accentText,
                          ),
                        ),
                      ),
                      Icon(
                        Icons.arrow_forward_rounded,
                        size: 19,
                        color: ds.accentText,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
