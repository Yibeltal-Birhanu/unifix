import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme.dart';
import '../../models/notification.dart';
import '../../providers/inbox_providers.dart';
import '../../widgets/common.dart';

/// In-app inbox for the signed-in user. Tapping a row marks it read and, when
/// the notification is tied to a report, opens that report's detail screen.
class AlertsScreen extends ConsumerWidget {
  const AlertsScreen({super.key});

  Future<void> _refresh(WidgetRef ref) async {
    ref.invalidate(inboxProvider);
    try {
      await ref.read(inboxProvider.future);
    } catch (_) {
      // Rendered by the provider's error state.
    }
  }

  static Future<void> markAllRead(WidgetRef ref) async {
    try {
      await ref.read(inboxProvider.notifier).markAllRead();
    } catch (_) {
      // Badge and rows resync on the next refresh.
    }
  }

  /// Navigate first so the tap feels instant; the read mark follows.
  static Future<void> openItem(
      BuildContext context, WidgetRef ref, AppNotification item) async {
    if (item.opensReport) context.push('/reports/${item.reportId}');
    if (!item.isRead) {
      try {
        await ref.read(inboxProvider.notifier).markRead(item.id);
      } catch (_) {
        // Badge and rows resync on the next refresh.
      }
    }
  }

  static IconData iconFor(String type) => switch (type) {
        'ReportSubmitted' => Icons.mark_email_read_outlined,
        'ReportAssigned' => Icons.engineering_outlined,
        'ReportResolved' => Icons.check_circle_outline_rounded,
        'ReportRejected' => Icons.cancel_outlined,
        'NewComment' => Icons.chat_bubble_outline_rounded,
        _ => Icons.notifications_none_rounded,
      };

  static String timeAgo(DateTime createdAt) {
    final Duration age = DateTime.now().difference(createdAt);
    if (age.inMinutes < 1) return 'Just now';
    if (age.inMinutes < 60) return '${age.inMinutes}m ago';
    if (age.inHours < 24) return '${age.inHours}h ago';
    if (age.inDays < 7) return '${age.inDays}d ago';
    return '${createdAt.day}/${createdAt.month}/${createdAt.year}';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<InboxState> inbox = ref.watch(inboxProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Alerts'),
        actions: <Widget>[
          IconButton(
            tooltip: 'Mark all read',
            onPressed:
                inbox.hasValue ? () => markAllRead(ref) : null,
            icon: const Icon(Icons.done_all_rounded),
          ),
          IconButton(
            tooltip: 'Refresh',
            onPressed: () => _refresh(ref),
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: switch (inbox) {
        AsyncError<InboxState>(:final Object error) => ApiErrorView(
            error: error,
            onRetry: () => _refresh(ref),
          ),
        AsyncData<InboxState>(:final InboxState value)
            when value.items.isEmpty =>
          const EmptyState(
            icon: Icons.notifications_none_rounded,
            title: 'No alerts yet',
            message:
                'Updates about your reports — assignments, resolutions and reopens — will appear here.',
          ),
        AsyncData<InboxState>(:final InboxState value) => _InboxList(
            state: value,
            onOpen: (AppNotification item) => openItem(context, ref, item),
            onMarkAll: () => markAllRead(ref),
            onLoadMore: () => ref.read(inboxProvider.notifier).loadMore(),
          ),
        _ => const LoadingListSkeleton(),
      },
    );
  }
}

class _InboxList extends StatelessWidget {
  const _InboxList({
    required this.state,
    required this.onOpen,
    required this.onMarkAll,
    required this.onLoadMore,
  });

  final InboxState state;
  final ValueChanged<AppNotification> onOpen;
  final VoidCallback onMarkAll;
  final VoidCallback onLoadMore;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final int unread =
        state.items.where((AppNotification n) => !n.isRead).length;

    return Column(
      children: <Widget>[
        if (unread > 0)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    '$unread unread',
                    style: theme.textTheme.labelMedium
                        ?.copyWith(color: AppColors.primary),
                  ),
                ),
                TextButton(
                  onPressed: state.loadingMore ? null : onMarkAll,
                  child: const Text('Mark all read'),
                ),
              ],
            ),
          ),
        Expanded(
          child: ListView.separated(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(8, 8, 8, 24),
            itemCount: state.items.length + (state.canLoadMore ? 1 : 0),
            separatorBuilder: (_, _) => const SizedBox(height: 2),
            itemBuilder: (BuildContext context, int index) {
              if (index >= state.items.length) {
                return Center(
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: TextButton(
                      onPressed: onLoadMore,
                      child: state.loadingMore
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Text('Load more'),
                    ),
                  ),
                );
              }
              final AppNotification item = state.items[index];
              return _InboxTile(
                item: item,
                icon: AlertsScreen.iconFor(item.type),
                timeLabel: AlertsScreen.timeAgo(item.createdAt),
                onTap: () => onOpen(item),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _InboxTile extends StatelessWidget {
  const _InboxTile({
    required this.item,
    required this.icon,
    required this.timeLabel,
    required this.onTap,
  });

  final AppNotification item;
  final IconData icon;
  final String timeLabel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final bool unread = !item.isRead;

    return Semantics(
      button: true,
      label: '${unread ? 'Unread. ' : ''}${item.title}. ${item.body}',
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          decoration: BoxDecoration(
            color: unread
                ? AppColors.primary.withValues(alpha: 0.06)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: unread
                      ? AppColors.primary.withValues(alpha: 0.12)
                      : AppColors.surface,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppColors.border),
                ),
                child: Icon(
                  icon,
                  size: 20,
                  color: unread ? AppColors.primary : AppColors.muted,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: Text(
                            item.title,
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight:
                                  unread ? FontWeight.w700 : FontWeight.w500,
                            ),
                          ),
                        ),
                        if (unread)
                          Container(
                            width: 8,
                            height: 8,
                            margin: const EdgeInsets.only(left: 6),
                            decoration: const BoxDecoration(
                              color: AppColors.primary,
                              shape: BoxShape.circle,
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      item.body,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall
                          ?.copyWith(color: AppColors.muted),
                    ),
                    const SizedBox(height: 5),
                    Row(
                      children: <Widget>[
                        if (item.reportReference != null) ...<Widget>[
                          Text(
                            item.reportReference!,
                            style: theme.textTheme.labelSmall
                                ?.copyWith(color: AppColors.primary),
                          ),
                          const SizedBox(width: 8),
                        ],
                        Text(
                          timeLabel,
                          style: theme.textTheme.labelSmall
                              ?.copyWith(color: AppColors.muted),
                        ),
                        if (item.opensReport)
                          Icon(
                            Icons.chevron_right_rounded,
                            size: 16,
                            color: AppColors.muted,
                          ),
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
