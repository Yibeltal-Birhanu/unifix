import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/l10n/l10n.dart';
import '../../core/theme.dart';
import '../../models/report.dart';
import '../../providers/dashboard_cache_provider.dart';
import '../../providers/report_providers.dart';
import '../../widgets/cache_notice.dart';
import '../../widgets/common.dart';
import '../../widgets/report_tile.dart';

class ReportsScreen extends ConsumerWidget {
  const ReportsScreen({super.key});

  Future<void> _refresh(WidgetRef ref) async {
    ref.invalidate(reportsProvider);
    try {
      await ref.read(reportsProvider.future);
    } catch (_) {
      // Rendered by the provider's error state.
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ThemeData theme = Theme.of(context);
    final DsTokens ds = context.ds;
    final AppStrings l10n = ref.watch(stringsProvider);
    final ReportFilter filter = ref.watch(reportFilterProvider);
    final live = ref.watch(reportsProvider);
    final reports = dashboardView(
      ref,
      filter.cacheSlot,
      live,
      ReportPage.fromJson,
    );

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.myReportsTitle),
        actions: <Widget>[
          IconButton(
            tooltip: l10n.newReportTooltip,
            onPressed: () => context.push('/report/new'),
            icon: const Icon(Icons.add_rounded),
          ),
          IconButton(
            tooltip: l10n.refresh,
            onPressed: () => _refresh(ref),
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: ds.surfaceCard,
                borderRadius: BorderRadius.circular(ds.radiusLg),
                border: Border.all(color: ds.borderDefault),
              ),
              child: Row(
                children: <Widget>[
                  for (final ReportFilter option in ReportFilter.values)
                    Expanded(
                      child: _FilterTab(
                        label: l10n.reportFilterLabel(option.name),
                        selected: filter == option,
                        onTap: () {
                          ref.read(reportFilterProvider.notifier).state =
                              option;
                        },
                      ),
                    ),
                ],
              ),
            ),
          ),
          if (reports.savedAt case final savedAt?)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: CacheNotice(
                savedAt: savedAt,
                refreshing: live.isLoading,
                onRetry: () => _refresh(ref),
              ),
            ),
          Expanded(
            child: reports.state.when(
              loading: () => const LoadingListSkeleton(),
              error: (Object error, StackTrace stack) => ApiErrorView(
                error: error,
                onRetry: () => ref.invalidate(reportsProvider),
              ),
              data: (ReportPage page) {
                return RefreshIndicator(
                  onRefresh: () => _refresh(ref),
                  child: page.items.isEmpty
                      ? ListView(
                          physics: const AlwaysScrollableScrollPhysics(),
                          children: <Widget>[
                            SizedBox(
                              height: 380,
                              child: _emptyState(context, filter, l10n),
                            ),
                          ],
                        )
                      : ListView.separated(
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
                          itemCount: page.items.length + 1,
                          separatorBuilder: (BuildContext context, int index) =>
                              const SizedBox(height: 10),
                          itemBuilder: (BuildContext context, int index) {
                            if (index == 0) {
                              return Padding(
                                padding: const EdgeInsets.only(bottom: 2),
                                child: Row(
                                  children: <Widget>[
                                    Text(
                                      l10n.reportCount(page.total),
                                      style: theme.textTheme.labelMedium
                                          ?.copyWith(
                                            color: ds.textSecondary,
                                            fontFeatures: const <FontFeature>[
                                              FontFeature.tabularFigures(),
                                            ],
                                          ),
                                    ),
                                    if (filter != ReportFilter.all) ...<Widget>[
                                      const SizedBox(width: 6),
                                      Text(
                                        '(${l10n.reportFilterLabel(filter.name)})',
                                        style: theme.textTheme.bodySmall
                                            ?.copyWith(
                                              color: ds.textTertiary,
                                              fontSize: 13,
                                            ),
                                      ),
                                    ],
                                  ],
                                ),
                              );
                            }
                            final ReportSummary report = page.items[index - 1];
                            return DsEntrance(
                              delay: Duration(
                                milliseconds: ((index - 1).clamp(0, 5)) * 35,
                              ),
                              child: ReportTile(
                                report: report,
                                onTap: () =>
                                    context.push('/reports/${report.id}'),
                              ),
                            );
                          },
                        ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _emptyState(
    BuildContext context,
    ReportFilter filter,
    AppStrings l10n,
  ) {
    switch (filter) {
      case ReportFilter.all:
        return EmptyState(
          icon: Icons.receipt_long_outlined,
          title: l10n.noReportsYetTitle,
          message: l10n.noReportsYetReportsMsg,
          action: FilledButton.icon(
            onPressed: () => context.go('/scan'),
            icon: const Icon(Icons.qr_code_scanner_rounded),
            label: Text(l10n.scanTitle),
          ),
        );
      case ReportFilter.open:
        return EmptyState(
          icon: Icons.task_alt_rounded,
          title: l10n.noOpenReportsTitle,
          message: l10n.noOpenReportsMsg,
        );
      case ReportFilter.resolved:
        return EmptyState(
          icon: Icons.history_rounded,
          title: l10n.nothingResolvedTitle,
          message: l10n.nothingResolvedMsg,
        );
    }
  }
}

class _FilterTab extends ConsumerWidget {
  const _FilterTab({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings l10n = ref.watch(stringsProvider);
    final DsTokens ds = context.ds;
    final bool disableAnimations = MediaQuery.of(context).disableAnimations;

    return Semantics(
      selected: selected,
      button: true,
      label: l10n.filterA11y(label),
      child: InkWell(
        borderRadius: BorderRadius.circular(ds.radiusSm + 2),
        onTap: onTap,
        child: AnimatedContainer(
          duration: disableAnimations ? Duration.zero : ds.durationFast,
          curve: ds.curveStandard,
          constraints: const BoxConstraints(minHeight: 48),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? ds.accentSoft : Colors.transparent,
            borderRadius: BorderRadius.circular(ds.radiusSm + 2),
            border: selected ? Border.all(color: ds.accentBorder) : null,
          ),
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              color: selected ? ds.accentText : ds.textSecondary,
            ),
          ),
        ),
      ),
    );
  }
}
