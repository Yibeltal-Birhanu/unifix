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
    BuildContext context,
    WidgetRef ref,
    AppNotification item,
  ) async {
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
            onPressed: inbox.hasValue ? () => markAllRead(ref) : null,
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
                'Updates about your reports (assignments, resolutions, and reopens) will appear here.',
          ),
        AsyncData<InboxState>(:final InboxState value) => RefreshIndicator(
            onRefresh: () => _refresh(ref),
            child: _InboxList(
              state: value,
              onOpen: (AppNotification item) => openItem(context, ref, item),
              onMarkAll: () => markAllRead(ref),
              onLoadMore: () => ref.read(inboxProvider.notifier).loadMore(),
            ),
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
    final DsTokens ds = context.ds;
    final int unread =
        state.items.where((AppNotification n) => !n.isRead).length;

    return Column(
      children: <Widget>[
        if (unread > 0)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 6),
            child: Container(
              padding: const EdgeInsets.fromLTRB(14, 6, 8, 6),
              decoration: BoxDecoration(
                color: ds.accentSoft,
                borderRadius: BorderRadius.circular(ds.radiusMd),
                border: Border.all(color: ds.accentBorder),
              ),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      '$unread unread ${unread == 1 ? 'alert' : 'alerts'}',
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: ds.accentText,
                        fontFeatures: const <FontFeature>[
                          FontFeature.tabularFigures(),
                        ],
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: state.loadingMore ? null : onMarkAll,
                    child: const Text('Mark all read'),
                  ),
                ],
              ),
            ),
          ),
        Expanded(
          child: ListView.separated(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
            itemCount: state.items.length + (state.canLoadMore ? 1 : 0),
            separatorBuilder: (_, _) => const SizedBox(height: 10),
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
    final DsTokens ds = context.ds;
    final bool unread = !item.isRead;

    return Semantics(
      button: true,
      label: '${unread ? 'Unread. ' : ''}${item.title}. ${item.body}',
      child: DsPressable(
        onTap: onTap,
        child: Material(
          color: unread ? ds.accentSoft : ds.surfaceCard,
          borderRadius: BorderRadius.circular(ds.radiusLg),
          child: InkWell(
            borderRadius: BorderRadius.circular(ds.radiusLg),
            onTap: onTap,
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(ds.radiusLg),
                border: Border.all(
                  color: unread ? ds.accentBorder : ds.borderDefault,
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: unread ? ds.surfaceCard : ds.surfaceSunken,
                      borderRadius: BorderRadius.circular(ds.radiusMd),
                      border: Border.all(
                        color: unread ? ds.accentBorder : ds.borderDefault,
                      ),
                    ),
                    child: Icon(
                      icon,
                      size: 20,
                      color: unread ? ds.accentText : ds.textSecondary,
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
                                  fontWeight: unread
                                      ? FontWeight.w700
                                      : FontWeight.w600,
                                ),
                              ),
                            ),
                            if (unread)
                              Container(
                                width: 8,
                                height: 8,
                                margin: const EdgeInsets.only(left: 8),
                                decoration: BoxDecoration(
                                  color: ds.actionPrimary,
                                  shape: BoxShape.circle,
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          item.body,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: ds.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: <Widget>[
                            Expanded(
                              child: Wrap(
                                spacing: 8,
                                runSpacing: 4,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: <Widget>[
                                  if (item.reportReference != null)
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 7,
                                        vertical: 2.5,
                                      ),
                                      decoration: BoxDecoration(
                                        color: ds.surfaceCard,
                                        borderRadius: BorderRadius.circular(6),
                                        border:
                                            Border.all(color: ds.borderDefault),
                                      ),
                                      child: Text(
                                        item.reportReference!,
                                        overflow: TextOverflow.ellipsis,
                                        style: theme.textTheme.labelSmall
                                            ?.copyWith(
                                          color: ds.accentText,
                                          fontFeatures: const <FontFeature>[
                                            FontFeature.tabularFigures(),
                                          ],
                                        ),
                                      ),
                                    ),
                                  Text(
                                    timeLabel,
                                    style:
                                        theme.textTheme.labelSmall?.copyWith(
                                      color: ds.textTertiary,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (item.opensReport) ...<Widget>[
                              const SizedBox(width: 6),
                              Icon(
                                Icons.chevron_right_rounded,
                                size: 17,
                                color: ds.textTertiary,
                              ),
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
        ),
      ),
    );
  }
}
