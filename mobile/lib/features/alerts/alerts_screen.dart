import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/l10n/l10n.dart';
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

  static String timeAgo(DateTime createdAt) => AppStrings.en.timeAgo(createdAt);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<InboxState> inbox = ref.watch(inboxProvider);
    final AppStrings l10n = ref.watch(stringsProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.alertsTitle),
        actions: <Widget>[
          IconButton(
            tooltip: l10n.markAllRead,
            onPressed: inbox.hasValue ? () => markAllRead(ref) : null,
            icon: const Icon(Icons.done_all_rounded),
          ),
          IconButton(
            tooltip: l10n.refresh,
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
          ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(16),
            children: <Widget>[
              _AlertsIntro(l10n: l10n),
              const SizedBox(height: 24),
              EmptyState(
                icon: Icons.notifications_none_rounded,
                title: l10n.noAlertsTitle,
                message: l10n.noAlertsMessage,
              ),
            ],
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



class _AlertsIntro extends StatelessWidget {
  const _AlertsIntro({required this.l10n});
  final AppStrings l10n;

  @override
  Widget build(BuildContext context) {
    final DsTokens ds = context.ds;
    final ThemeData theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: ds.surfaceCard,
        borderRadius: BorderRadius.circular(ds.radiusLg),
        border: Border.all(color: ds.borderDefault),
      ),
      child: Row(
        children: <Widget>[
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(color: ds.accentSoft, borderRadius: BorderRadius.circular(ds.radiusMd), border: Border.all(color: ds.accentBorder)),
            child: Icon(Icons.notifications_active_outlined, color: ds.accentText),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(l10n.alertsTitle, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                const SizedBox(height: 2),
                Text(l10n.homeSubtitle, style: theme.textTheme.bodySmall?.copyWith(color: ds.textSecondary)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
class _InboxList extends ConsumerWidget {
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
  Widget build(BuildContext context, WidgetRef ref) {
    final ThemeData theme = Theme.of(context);
    final DsTokens ds = context.ds;
    final AppStrings l10n = ref.watch(stringsProvider);
    final int unread = state.items
        .where((AppNotification n) => !n.isRead)
        .length;

    return Column(
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          child: _AlertsIntro(l10n: l10n),
        ),
        if (unread > 0)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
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
                      l10n.unreadAlertCount(unread),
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
                    child: Text(l10n.markAllRead),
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
                          : Text(l10n.loadMore),
                    ),
                  ),
                );
              }
              final AppNotification item = state.items[index];
              return _InboxTile(
                item: item,
                icon: AlertsScreen.iconFor(item.type),
                timeLabel: l10n.timeAgo(item.createdAt),
                onTap: () => onOpen(item),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _InboxTile extends ConsumerWidget {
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
  Widget build(BuildContext context, WidgetRef ref) {
    final ThemeData theme = Theme.of(context);
    final DsTokens ds = context.ds;
    final bool unread = !item.isRead;
    final AppStrings l10n = ref.watch(stringsProvider);
    final title = l10n.alertTitle(item.title);
    final body = l10n.alertBody(item.title, item.body);

    return Semantics(
      button: true,
      label: l10n.notificationA11y(unread, title, body),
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
                                title,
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
                          body,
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
                                        border: Border.all(
                                          color: ds.borderDefault,
                                        ),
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
                                    style: theme.textTheme.labelSmall?.copyWith(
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
