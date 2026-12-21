import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/api/api_exception.dart';
import '../core/storage/dashboard_cache.dart';
import 'auth_providers.dart';

final _savedPage = FutureProvider.autoDispose.family<Snapshot?, CacheSlot>((
  ref,
  slot,
) {
  final user = ref.watch(authControllerProvider.select((auth) => auth.user));
  if (user == null || user.id.isEmpty) return null;
  return ref.watch(tokenStoreProvider).dashboardCache.read(user, slot);
});

/// The provider's future always represents a real refresh. A saved page is a
/// display fallback only and can never make a failed network operation succeed.
Future<T> refreshPage<T>(
  Ref ref,
  CacheSlot slot,
  Future<T> Function() fetch,
  Map<String, dynamic> Function(T) encode,
) async {
  final user = ref.watch(authControllerProvider.select((auth) => auth.user));
  if (user == null || user.id.isEmpty) return fetch();
  final write = ref.watch(tokenStoreProvider).dashboardCache.writer(user, slot);
  var disposed = false;
  ref.onDispose(() => disposed = true);
  final page = await fetch();
  if (!disposed) unawaited(write(encode(page)));
  return page;
}

typedef DashboardView<T> = ({AsyncValue<T> state, DateTime? savedAt});

DashboardView<T> dashboardView<T>(
  WidgetRef ref,
  CacheSlot slot,
  AsyncValue<T> live,
  T Function(Map<String, dynamic>) decode,
) {
  // Never fall back after authentication, authorization or server errors.
  final error = live.error;
  if (live is AsyncLoading<T> || (error is ApiException && error.isNetwork)) {
    final saved = ref.watch(_savedPage(slot));
    if (saved is AsyncData<Snapshot?> && saved.value != null) {
      final entry = saved.value!;
      try {
        return (state: AsyncData(decode(entry.body)), savedAt: entry.savedAt);
      } catch (_) {
        // Discard incompatible entries after an app update.
      }
    }
  }
  return (state: live, savedAt: null);
}
