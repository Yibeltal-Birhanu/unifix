import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme.dart';
import '../../core/utils/formatters.dart';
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
    final AsyncValue<AssignmentPage> tasks = ref.watch(assignmentsProvider(tab));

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
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          if (tab == TechnicianTaskTab.active)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
              child: Row(
                children: <Widget>[
                  const Icon(Icons.swap_vert_rounded,
                      size: 16, color: AppColors.muted),
                  const SizedBox(width: 6),
                  Text(
                    'Overdue first, then earliest deadline',
                    style: theme.textTheme.bodySmall
                        ?.copyWith(color: AppColors.muted),
                  ),
                ],
              ),
            ),
          Expanded(
            child: tasks.when(
              loading: () => const LoadingListSkeleton(),
              error: (Object error, StackTrace stack) => ApiErrorView(
                error: error,
                onRetry: () => ref.invalidate(assignmentsProvider(tab)),
              ),
              data: (AssignmentPage page) => RefreshIndicator(
                onRefresh: () => _refresh(ref),
                child: page.items.isEmpty
                    ? ListView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        children: <Widget>[
                          SizedBox(
                            height: 380,
                            child: _emptyState(context, tab),
                          ),
                        ],
                      )
                    : ListView.separated(
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                        itemCount: page.items.length + 1,
                        separatorBuilder: (_, _) => const SizedBox(height: 12),
                        itemBuilder: (BuildContext context, int index) {
                          if (index == 0) {
                            return Padding(
                              padding: const EdgeInsets.only(bottom: 2),
                              child: Text(
                                '${page.total} ${page.total == 1 ? 'task' : 'tasks'}',
                                style: theme.textTheme.bodySmall
                                    ?.copyWith(color: AppColors.muted),
                              ),
                            );
                          }
                          final AssignmentItem task = page.items[index - 1];
                          return AssignmentTile(
                            task: task,
                            onTap: () => context.push('/tasks/${task.reportId}'),
                          );
                        },
                      ),
              ),
            ),
          ),
        ],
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

class AssignmentTile extends StatelessWidget {
  const AssignmentTile({super.key, required this.task, required this.onTap});

  final AssignmentItem task;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Card(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  StatusBadge(status: task.status),
                  const Spacer(),
                  PriorityBadge(priority: task.priority),
                ],
              ),
              const SizedBox(height: 12),
              Text(task.title, style: theme.textTheme.titleMedium),
              const SizedBox(height: 4),
              Text(
                task.referenceNumber,
                style: theme.textTheme.bodySmall
                    ?.copyWith(color: AppColors.muted),
              ),
              const SizedBox(height: 12),
              Row(
                children: <Widget>[
                  const Icon(Icons.place_outlined,
                      size: 16, color: AppColors.muted),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      task.locationDisplay,
                      style: theme.textTheme.bodySmall,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Row(
                children: <Widget>[
                  const Icon(Icons.category_outlined,
                      size: 16, color: AppColors.muted),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      task.categoryName,
                      style: theme.textTheme.bodySmall
                          ?.copyWith(color: AppColors.muted),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: <Widget>[
                  Icon(
                    Icons.schedule_rounded,
                    size: 16,
                    color: task.isOverdue ? AppColors.danger : AppColors.muted,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    dueLabel(task.dueAt, isOverdue: task.isOverdue),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: task.isOverdue ? AppColors.danger : AppColors.muted,
                      fontWeight:
                          task.isOverdue ? FontWeight.w700 : FontWeight.w400,
                    ),
                  ),
                  const Spacer(),
                  const Icon(Icons.chevron_right_rounded,
                      size: 20, color: AppColors.muted),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
