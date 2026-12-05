import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/api/api_client.dart';
import '../models/notification.dart';
import 'auth_providers.dart';

/// Inbox state: the loaded rows plus the keyset cursor for "load more".
/// Marking read updates rows in place and re-syncs the unread badge so the
/// bell and the list never disagree.
class InboxState {
  const InboxState({
    this.items = const <AppNotification>[],
    this.nextCursor,
    this.unread = 0,
    this.loadingMore = false,
  });

  final List<AppNotification> items;
  final String? nextCursor;
  final int unread;
  final bool loadingMore;

  bool get canLoadMore => nextCursor != null && !loadingMore;

  InboxState copyWith({
    List<AppNotification>? items,
    String? nextCursor,
    bool clearCursor = false,
    int? unread,
    bool? loadingMore,
  }) {
    return InboxState(
      items: items ?? this.items,
      nextCursor: clearCursor ? null : (nextCursor ?? this.nextCursor),
      unread: unread ?? this.unread,
      loadingMore: loadingMore ?? this.loadingMore,
    );
  }
}

class InboxNotifier extends AsyncNotifier<InboxState> {
  ApiClient get _api => ref.read(apiClientProvider);

  @override
  Future<InboxState> build() async {
    final NotificationPage page = await _api.notifications();
    final int unread = await _safeUnread();
    return InboxState(items: page.items, nextCursor: page.nextCursor, unread: unread);
  }

  Future<int> _safeUnread() async {
    try {
      return await _api.unreadCount();
    } catch (_) {
      // Badge is cosmetic; a failed count must not fail the inbox.
      return 0;
    }
  }

  /// Returns the fresh unread count so callers can update a badge elsewhere.
  Future<int> refreshUnread() async {
    final int unread = await _safeUnread();
    final InboxState? current = state.valueOrNull;
    if (current != null) state = AsyncData(current.copyWith(unread: unread));
    return unread;
  }

  Future<void> loadMore() async {
    final InboxState? current = state.valueOrNull;
    if (current == null || !current.canLoadMore) return;
    state = AsyncData(current.copyWith(loadingMore: true));
    try {
      final NotificationPage page =
          await _api.notifications(cursor: current.nextCursor);
      state = AsyncData(current.copyWith(
        items: <AppNotification>[...current.items, ...page.items],
        nextCursor: page.nextCursor,
        clearCursor: page.nextCursor == null,
        loadingMore: false,
      ));
    } catch (_) {
      // Keep what we have; the next pull retries.
      state = AsyncData(current.copyWith(loadingMore: false));
    }
  }

  Future<int> markRead(String id) async {
    final int remaining = await _api.markNotificationRead(id);
    final InboxState? current = state.valueOrNull;
    if (current != null) {
      state = AsyncData(current.copyWith(
        items: current.items
            .map((AppNotification n) =>
                n.id == id ? _asRead(n) : n)
            .toList(growable: false),
        unread: remaining,
      ));
    }
    return remaining;
  }

  Future<int> markAllRead() async {
    final int remaining = await _api.markAllNotificationsRead();
    final InboxState? current = state.valueOrNull;
    if (current != null) {
      state = AsyncData(current.copyWith(
        items: current.items
            .map(_asRead)
            .toList(growable: false),
        unread: remaining,
      ));
    }
    return remaining;
  }

  static AppNotification _asRead(AppNotification n) => AppNotification(
        id: n.id,
        type: n.type,
        title: n.title,
        body: n.body,
        reportId: n.reportId,
        reportReference: n.reportReference,
        isRead: true,
        createdAt: n.createdAt,
      );
}

final AsyncNotifierProvider<InboxNotifier, InboxState> inboxProvider =
    AsyncNotifierProvider<InboxNotifier, InboxState>(InboxNotifier.new);

/// Lightweight badge count for the home bar. Independent from the inbox so
/// the home screen can show a bell count without loading the full list.
final AutoDisposeFutureProvider<int> unreadBadgeProvider =
    FutureProvider.autoDispose<int>((Ref ref) async {
  final ApiClient api = ref.watch(apiClientProvider);
  try {
    return await api.unreadCount();
  } catch (_) {
    return 0;
  }
});
