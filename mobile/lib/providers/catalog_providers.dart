import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/api/api_client.dart';
import '../models/facility.dart';
import 'auth_providers.dart';

final AutoDisposeFutureProvider<List<Category>> categoriesProvider =
    FutureProvider.autoDispose<List<Category>>((Ref ref) {
  return ref.watch(apiClientProvider).categories();
});

final AutoDisposeFutureProvider<List<Building>> buildingsProvider =
    FutureProvider.autoDispose<List<Building>>((Ref ref) {
  return ref.watch(apiClientProvider).buildings();
});

final AutoDisposeFutureProviderFamily<List<LocationItem>, String?> locationsProvider =
    FutureProvider.autoDispose.family<List<LocationItem>, String?>((Ref ref, String? buildingId) {
  return ref.watch(apiClientProvider).locations(buildingId: buildingId);
});

final AutoDisposeFutureProviderFamily<Facility, String> facilityProvider =
    FutureProvider.autoDispose.family<Facility, String>((Ref ref, String token) {
  return ref.watch(apiClientProvider).facility(token);
});

/// Used by widgets that need the raw client outside a provider body.
ApiClient apiClient(Ref ref) => ref.watch(apiClientProvider);
