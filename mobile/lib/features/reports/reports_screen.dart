import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme.dart';
import '../../models/report.dart';
import '../../providers/report_providers.dart';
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
    final ReportFilter filter = ref.watch(reportFilterProvider);
    final AsyncValue<ReportPage> reports = ref.watch(reportsProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('My reports'),
        actions: <Widget>[
          IconButton(
            tooltip: 'New report',
            onPressed: () => context.push('/report/new'),
            icon: const Icon(Icons.add_rounded),
          ),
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
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            child: Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: ds.surfaceSunken,
                borderRadius: BorderRadius.circular(ds.radiusMd),
                border: Border.all(color: ds.borderDefault),
              ),
              child: Row(
                children: <Widget>[
                  for (final ReportFilter option in ReportFilter.values)
                    Expanded(
                      child: _FilterTab(
                        label: option.label,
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
          Expanded(
            child: reports.when(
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
                              child: _emptyState(context, filter),
                            ),
                          ],
                        )
                      : ListView.separated(
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
                          itemCount: page.items.length + 1,
                          separatorBuilder:
                              (BuildContext context, int index) =>
                                  const SizedBox(height: 10),
                          itemBuilder: (BuildContext context, int index) {
                            if (index == 0) {
                              return Padding(
                                padding: const EdgeInsets.only(bottom: 2),
                                child: Row(
                                  children: <Widget>[
                                    Text(
                                      '${page.total} ${page.total == 1 ? 'report' : 'reports'}',
                                      style:
                                          theme.textTheme.labelMedium?.copyWith(
                                        color: ds.textSecondary,
                                        fontFeatures: const <FontFeature>[
                                          FontFeature.tabularFigures(),
                                        ],
                                      ),
                                    ),
                                    if (filter != ReportFilter.all) ...<Widget>[
                                      const SizedBox(width: 6),
                                      Text(
                                        '(${filter.label})',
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

  Widget _emptyState(BuildContext context, ReportFilter filter) {
    switch (filter) {
      case ReportFilter.all:
        return EmptyState(
          icon: Icons.receipt_long_outlined,
          title: 'No reports yet',
          message:
              'Scan a QR code on a room or building label to report your first problem.',
          action: FilledButton.icon(
            onPressed: () => context.go('/scan'),
            icon: const Icon(Icons.qr_code_scanner_rounded),
            label: const Text('Scan QR code'),
          ),
        );
      case ReportFilter.open:
        return const EmptyState(
          icon: Icons.task_alt_rounded,
          title: 'No open reports',
          message: 'Everything you reported is resolved.',
        );
      case ReportFilter.resolved:
        return const EmptyState(
          icon: Icons.history_rounded,
          title: 'Nothing resolved yet',
          message:
              'Reports appear here once the maintenance office has fixed and verified them.',
        );
    }
  }
}

class _FilterTab extends StatelessWidget {
  const _FilterTab({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final DsTokens ds = context.ds;
    final bool disableAnimations = MediaQuery.of(context).disableAnimations;

    return Semantics(
      selected: selected,
      button: true,
      label: '$label filter',
      child: InkWell(
        borderRadius: BorderRadius.circular(ds.radiusSm + 2),
        onTap: onTap,
        child: AnimatedContainer(
          duration: disableAnimations ? Duration.zero : ds.durationFast,
          curve: ds.curveStandard,
          height: 40,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? ds.surfaceCard : Colors.transparent,
            borderRadius: BorderRadius.circular(ds.radiusSm + 2),
            border: selected ? Border.all(color: ds.borderDefault) : null,
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              color: selected ? ds.textPrimary : ds.textSecondary,
            ),
          ),
        ),
      ),
    );
  }
}
