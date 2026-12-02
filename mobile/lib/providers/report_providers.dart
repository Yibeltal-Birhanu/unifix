import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/api/api_client.dart';
import '../core/utils/status_labels.dart';
import '../models/report.dart';
import '../models/technician.dart';
import 'auth_providers.dart';

enum ReportFilter { all, open, resolved }

extension ReportFilterStatuses on ReportFilter {
  List<String> get statuses => switch (this) {
        ReportFilter.all => const <String>[],
        ReportFilter.open => openStatuses,
        ReportFilter.resolved => const <String>['Resolved'],
      };

  String get label => switch (this) {
        ReportFilter.all => 'All',
        ReportFilter.open => 'Open',
        ReportFilter.resolved => 'Resolved',
      };
}

final StateProvider<ReportFilter> reportFilterProvider =
    StateProvider<ReportFilter>((Ref ref) => ReportFilter.all);

final AutoDisposeFutureProvider<ReportPage> reportsProvider =
    FutureProvider.autoDispose<ReportPage>((Ref ref) async {
  final ReportFilter filter = ref.watch(reportFilterProvider);
  final ApiClient api = ref.watch(apiClientProvider);
  return api.reports(limit: 25, statuses: filter.statuses);
});

/// Resolved reports the reporter still needs to answer "Is the problem solved?"
/// for. The flag comes from the list API so an answered report stops prompting.
final AutoDisposeFutureProvider<List<ReportSummary>> feedbackPendingProvider =
    FutureProvider.autoDispose<List<ReportSummary>>((Ref ref) async {
  final ApiClient api = ref.watch(apiClientProvider);
  final ReportPage resolved = await api.reports(
    limit: 25,
    statuses: ReportFilter.resolved.statuses,
  );
  return resolved.items
      .where((ReportSummary report) => !report.hasFeedback)
      .toList(growable: false);
});

final AutoDisposeFutureProviderFamily<ReportDetail, String> reportDetailProvider =
    FutureProvider.autoDispose.family<ReportDetail, String>((Ref ref, String id) {
  return ref.watch(apiClientProvider).report(id);
});

enum TechnicianTaskTab { active, history }

extension TechnicianTaskTabX on TechnicianTaskTab {
  String get apiStatus => switch (this) {
        TechnicianTaskTab.active => 'active',
        TechnicianTaskTab.history => 'history',
      };

  String get label => switch (this) {
        TechnicianTaskTab.active => 'My tasks',
        TechnicianTaskTab.history => 'Work history',
      };
}

final AutoDisposeFutureProviderFamily<AssignmentPage, TechnicianTaskTab>
    assignmentsProvider =
    FutureProvider.autoDispose.family<AssignmentPage, TechnicianTaskTab>((
  Ref ref,
  TechnicianTaskTab tab,
) {
  return ref.watch(apiClientProvider).assignments(status: tab.apiStatus, limit: 100);
});

final AutoDisposeFutureProviderFamily<List<WorkUpdateItem>, String>
    workUpdatesProvider =
    FutureProvider.autoDispose.family<List<WorkUpdateItem>, String>((
  Ref ref,
  String reportId,
) {
  return ref.watch(apiClientProvider).workUpdates(reportId);
});

class HomeSummary {
  const HomeSummary({
    required this.total,
    required this.open,
    required this.resolved,
    required this.recent,
  });

  final int total;
  final int? open;
  final int? resolved;
  final List<ReportSummary> recent;
}

Future<int?> _safeTotal(ApiClient api, List<String> statuses) async {
  try {
    final ReportPage page = await api.reports(limit: 1, statuses: statuses);
    return page.total;
  } catch (_) {
    return null;
  }
}

final AutoDisposeFutureProvider<HomeSummary> homeSummaryProvider =
    FutureProvider.autoDispose<HomeSummary>((Ref ref) async {
  final ApiClient api = ref.watch(apiClientProvider);
  final ReportPage recent = await api.reports(limit: 5);
  final List<int?> counts = await Future.wait<int?>(<Future<int?>>[
    _safeTotal(api, openStatuses),
    _safeTotal(api, const <String>['Resolved']),
  ]);
  return HomeSummary(
    total: recent.total,
    open: counts[0],
    resolved: counts[1],
    recent: recent.items.take(3).toList(growable: false),
  );
});
