import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/api/api_client.dart';
import '../core/storage/dashboard_cache.dart';
import '../core/utils/status_labels.dart';
import '../models/report.dart';
import '../models/technician.dart';
import 'auth_providers.dart';
import 'dashboard_cache_provider.dart';

enum ReportFilter { all, open, resolved }

extension ReportFilterStatuses on ReportFilter {
  CacheSlot get cacheSlot => switch (this) {
    ReportFilter.all => CacheSlot.allReports,
    ReportFilter.open => CacheSlot.openReports,
    ReportFilter.resolved => CacheSlot.resolvedReports,
  };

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
      return refreshPage(
        ref,
        filter.cacheSlot,
        () => api.reports(limit: 25, statuses: filter.statuses),
        (page) => {
          'total': page.total,
          'items': page.items.map(_reportPreview).toList(),
        },
      );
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

final AutoDisposeFutureProviderFamily<ReportDetail, String>
reportDetailProvider = FutureProvider.autoDispose.family<ReportDetail, String>((
  Ref ref,
  String id,
) {
  return ref.watch(apiClientProvider).report(id);
});

enum TechnicianTaskTab { active, history }

extension TechnicianTaskTabX on TechnicianTaskTab {
  CacheSlot get cacheSlot =>
      this == TechnicianTaskTab.active ? CacheSlot.tasks : CacheSlot.history;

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
assignmentsProvider = FutureProvider.autoDispose
    .family<AssignmentPage, TechnicianTaskTab>((
      Ref ref,
      TechnicianTaskTab tab,
    ) {
      final api = ref.watch(apiClientProvider);
      return refreshPage(
        ref,
        tab.cacheSlot,
        () => api.assignments(status: tab.apiStatus, limit: 100),
        (page) => {
          'total': page.total,
          'items': [
            for (final job in page.items)
              {
                'reportId': job.reportId,
                'title': job.title,
                'referenceNumber': job.referenceNumber,
                'categoryName': job.categoryName,
                'status': job.status,
                'priority': job.priority,
                'locationName': job.locationName,
                'buildingName': job.buildingName,
                'isOverdue': job.isOverdue,
                'dueAt': job.dueAt?.toUtc().toIso8601String(),
                'hasFeedback': job.hasFeedback,
                'feedbackRating': job.feedbackRating,
              },
          ],
        },
      );
    });

final AutoDisposeFutureProviderFamily<List<WorkUpdateItem>, String>
workUpdatesProvider = FutureProvider.autoDispose
    .family<List<WorkUpdateItem>, String>((Ref ref, String reportId) {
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

  factory HomeSummary.fromCache(Map<String, dynamic> json) => HomeSummary(
    total: json['total'] as int,
    open: json['open'] as int?,
    resolved: json['resolved'] as int?,
    recent: ReportPage.fromJson(json).items,
  );
}

Map<String, dynamic> _reportPreview(ReportSummary report) => {
  'id': report.id,
  'referenceNumber': report.referenceNumber,
  'title': report.title,
  'status': report.status,
  'priority': report.priority,
  'submittedAt': report.submittedAt?.toUtc().toIso8601String(),
  'isOverdue': report.isOverdue,
  'dueAt': report.dueAt?.toUtc().toIso8601String(),
  'location': {
    'name': report.location.name,
    'building': report.location.building,
  },
  'category': {'name': report.categoryName},
};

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
      return refreshPage(
        ref,
        CacheSlot.home,
        () async {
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
        },
        (summary) => {
          'total': summary.total,
          'open': summary.open,
          'resolved': summary.resolved,
          'items': summary.recent.map(_reportPreview).toList(),
        },
      );
    });
