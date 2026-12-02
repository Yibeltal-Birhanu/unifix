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
    final ReportFilter filter = ref.watch(reportFilterProvider);
    final AsyncValue<ReportPage> reports = ref.watch(reportsProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('My reports'),
        actions: <Widget>[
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
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                for (final ReportFilter option in ReportFilter.values)
                  ChoiceChip(
                    label: Text(option.label),
                    selected: filter == option,
                    showCheckmark: false,
                    onSelected: (_) {
                      ref.read(reportFilterProvider.notifier).state = option;
                    },
                  ),
              ],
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
                              height: 360,
                              child: _emptyState(context, filter),
                            ),
                          ],
                        )
                      : ListView.separated(
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                          itemCount: page.items.length + 1,
                          separatorBuilder: (BuildContext context, int index) =>
                              const SizedBox(height: 12),
                          itemBuilder: (BuildContext context, int index) {
                            if (index == 0) {
                              return Padding(
                                padding: const EdgeInsets.only(bottom: 2),
                                child: Text(
                                  '${page.total} ${page.total == 1 ? 'report' : 'reports'}',
                                  style: theme.textTheme.bodySmall
                                      ?.copyWith(color: AppColors.muted),
                                ),
                              );
                            }
                            final ReportSummary report = page.items[index - 1];
                            return ReportTile(
                              report: report,
                              onTap: () => context.push('/reports/${report.id}'),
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
          message: 'Scan a QR code on a room or building label to report your first problem.',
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
          message: 'Everything you reported is resolved. Nice.',
        );
      case ReportFilter.resolved:
        return const EmptyState(
          icon: Icons.history_rounded,
          title: 'Nothing resolved yet',
          message: 'Reports appear here once the maintenance office has fixed and verified them.',
        );
    }
  }
}
