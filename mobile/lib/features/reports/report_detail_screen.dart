import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api/api_exception.dart';
import '../../core/theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/status_labels.dart';
import '../../models/report.dart';
import '../../providers/auth_providers.dart';
import '../../providers/report_providers.dart';
import '../../widgets/common.dart';
import '../technician/task_actions.dart';

class ReportDetailScreen extends ConsumerWidget {
  const ReportDetailScreen({super.key, required this.reportId});

  final String reportId;

  Future<void> _refresh(WidgetRef ref) async {
    ref.invalidate(reportDetailProvider(reportId));
    try {
      await ref.read(reportDetailProvider(reportId).future);
    } catch (_) {
      // Rendered by the provider's error state.
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<ReportDetail> report = ref.watch(reportDetailProvider(reportId));
    final AuthState auth = ref.watch(authControllerProvider);
    final bool isStudent = auth.user?.roles.contains('Student') ?? false;
    final bool isTechnician = auth.user?.roles.contains('Technician') ?? false;
    final String? token = ref.watch(apiClientProvider).accessToken;
    final Map<String, String>? headers =
        token == null ? null : <String, String>{'Authorization': 'Bearer $token'};

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Back',
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () {
            if (context.canPop()) {
              context.pop();
            } else {
              context.go('/reports');
            }
          },
        ),
        title: const Text('Report details'),
      ),
      body: report.when(
        loading: () => const _DetailSkeleton(),
        error: (Object error, StackTrace stack) {
          final bool notFound = error is ApiException && error.statusCode == 404;
          return ApiErrorView(
            error: notFound
                ? ApiException(
                    message:
                        'This report may have been removed, or it is not available on your account.',
                    statusCode: 404,
                  )
                : error,
            title: notFound ? 'Report not found' : null,
            onRetry: () => ref.invalidate(reportDetailProvider(reportId)),
          );
        },
        data: (ReportDetail detail) {
          final StatusInfo status = statusInfoFor(detail.status);
          return RefreshIndicator(
            onRefresh: () => _refresh(ref),
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
              children: <Widget>[
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Row(
                          children: <Widget>[
                            StatusBadge(status: detail.status, large: true),
                            const Spacer(),
                            PriorityBadge(priority: detail.priority),
                          ],
                        ),
                        const SizedBox(height: 14),
                        Text(detail.title,
                            style: Theme.of(context).textTheme.titleLarge),
                        const SizedBox(height: 6),
                        Row(
                          children: <Widget>[
                            const Icon(Icons.tag_rounded,
                                size: 15, color: AppColors.muted),
                            const SizedBox(width: 4),
                            Text(
                              detail.referenceNumber,
                              style: Theme.of(context)
                                  .textTheme
                                  .bodySmall
                                  ?.copyWith(color: AppColors.muted),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: status.color.withValues(alpha: 0.07),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Icon(Icons.info_outline_rounded,
                                  size: 19, color: status.color),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  status.explanation,
                                  style: Theme.of(context)
                                      .textTheme
                                      .bodySmall
                                      ?.copyWith(height: 1.45),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),
                        Row(
                          children: <Widget>[
                            const Icon(Icons.calendar_today_outlined,
                                size: 15, color: AppColors.muted),
                            const SizedBox(width: 6),
                            Text(
                              'Submitted ${formatDateTime(detail.submittedAt)}',
                              style: Theme.of(context)
                                  .textTheme
                                  .bodySmall
                                  ?.copyWith(color: AppColors.muted),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Row(
                          children: <Widget>[
                            Icon(
                              Icons.schedule_rounded,
                              size: 15,
                              color: detail.isOverdue
                                  ? AppColors.danger
                                  : AppColors.muted,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              dueLabel(detail.dueAt, isOverdue: detail.isOverdue),
                              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                    color: detail.isOverdue
                                        ? AppColors.danger
                                        : AppColors.muted,
                                    fontWeight: detail.isOverdue
                                        ? FontWeight.w600
                                        : FontWeight.w400,
                                  ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                if (isTechnician) ...<Widget>[
                  const SizedBox(height: 12),
                  TechnicianTaskActions(reportId: reportId, detail: detail),
                ],
                const SizedBox(height: 12),
                SectionCard(
                  title: 'Description',
                  child: Text(
                    detail.description.isEmpty
                        ? 'No description was provided.'
                        : detail.description,
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                ),
                const SizedBox(height: 12),
                SectionCard(
                  title: 'Location',
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: AppColors.primary.withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(Icons.place_outlined,
                            color: AppColors.primary, size: 21),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              detail.location.display,
                              style: Theme.of(context).textTheme.titleSmall,
                            ),
                            const SizedBox(height: 2),
                            Text(
                              detail.categoryName,
                              style: Theme.of(context)
                                  .textTheme
                                  .bodySmall
                                  ?.copyWith(color: AppColors.muted),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                if (detail.media.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 12),
                  SectionCard(
                    title: 'Photos',
                    child: SizedBox(
                      height: 96,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: detail.media.length,
                        separatorBuilder: (_, _) => const SizedBox(width: 10),
                        itemBuilder: (BuildContext context, int index) {
                          final ReportMedia media = detail.media[index];
                          final String url =
                              ref.read(apiClientProvider).mediaUrl(media.url);
                          return Semantics(
                            button: true,
                            label: 'Open photo ${index + 1}',
                            child: GestureDetector(
                              onTap: () => _openPhoto(context, url, headers),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(8),
                                child: Image.network(
                                  url,
                                  headers: headers,
                                  width: 96,
                                  height: 96,
                                  fit: BoxFit.cover,
                                  errorBuilder: (BuildContext context, Object error,
                                      StackTrace? stack) {
                                    return Container(
                                      width: 96,
                                      height: 96,
                                      color: AppColors.border,
                                      child: const Icon(Icons.broken_image_outlined,
                                          color: AppColors.muted),
                                    );
                                  },
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                SectionCard(
                  title: 'History',
                  child: detail.timeline.isEmpty
                      ? Text(
                          'No updates yet.',
                          style: Theme.of(context)
                              .textTheme
                              .bodySmall
                              ?.copyWith(color: AppColors.muted),
                        )
                      : Column(
                          children: <Widget>[
                            for (int i = 0; i < detail.timeline.length; i++)
                              _TimelineItem(
                                entry: detail.timeline[i],
                                isLast: i == detail.timeline.length - 1,
                              ),
                          ],
                        ),
                ),
                if (isTechnician) ...<Widget>[
                  const SizedBox(height: 12),
                  TechnicianWorkLog(reportId: reportId),
                ],
                if (isStudent && detail.status == 'Resolved') ...<Widget>[
                  const SizedBox(height: 12),
                  _FeedbackCard(reportId: reportId, feedback: detail.feedback),
                ],
                if (isStudent && detail.status == 'Resolved') ...<Widget>[
                  const SizedBox(height: 12),
                  _ReopenCard(detail: detail),
                ],
              ],
            ),
          );
        },
      ),
    );
  }

  void _openPhoto(
    BuildContext context,
    String url,
    Map<String, String>? headers,
  ) {
    showDialog<void>(
      context: context,
      barrierColor: Colors.black87,
      builder: (BuildContext dialogContext) {
        return Dialog(
          backgroundColor: Colors.black,
          insetPadding: const EdgeInsets.all(12),
          child: Stack(
            children: <Widget>[
              SizedBox.expand(
                child: InteractiveViewer(
                  child: Image.network(
                    url,
                    headers: headers,
                    fit: BoxFit.contain,
                    loadingBuilder: (BuildContext context, Widget child,
                        ImageChunkEvent? progress) {
                      if (progress == null) return child;
                      return const Center(
                        child: CircularProgressIndicator(color: Colors.white),
                      );
                    },
                    errorBuilder: (BuildContext context, Object error,
                        StackTrace? stack) {
                      return const Center(
                        child: Icon(Icons.broken_image_outlined,
                            color: Colors.white54, size: 48),
                      );
                    },
                  ),
                ),
              ),
              Positioned(
                top: 4,
                right: 4,
                child: IconButton(
                  tooltip: 'Close photo',
                  onPressed: () => Navigator.of(dialogContext).pop(),
                  icon: const Icon(Icons.close_rounded, color: Colors.white),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _TimelineItem extends StatelessWidget {
  const _TimelineItem({required this.entry, required this.isLast});

  final ReportTimelineEntry entry;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    final StatusInfo info = statusInfoFor(entry.newStatus);
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          SizedBox(
            width: 18,
            child: Column(
              children: <Widget>[
                Container(
                  width: 10,
                  height: 10,
                  margin: const EdgeInsets.only(top: 4),
                  decoration: BoxDecoration(
                    color: info.color,
                    shape: BoxShape.circle,
                  ),
                ),
                if (!isLast)
                  Expanded(
                    child: Container(
                      width: 2,
                      margin: const EdgeInsets.only(top: 4),
                      color: AppColors.border,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: isLast ? 0 : 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          info.label,
                          style: Theme.of(context)
                              .textTheme
                              .titleSmall
                              ?.copyWith(color: info.color),
                        ),
                      ),
                      Text(
                        formatDateTime(entry.at),
                        style: Theme.of(context)
                            .textTheme
                            .bodySmall
                            ?.copyWith(color: AppColors.muted),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    entry.by,
                    style: Theme.of(context)
                        .textTheme
                        .bodySmall
                        ?.copyWith(color: AppColors.muted),
                  ),
                  if (entry.note != null && entry.note!.trim().isNotEmpty) ...<Widget>[
                    const SizedBox(height: 8),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: AppColors.background,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        entry.note!,
                        style: Theme.of(context)
                            .textTheme
                            .bodySmall
                            ?.copyWith(height: 1.45),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DetailSkeleton extends StatelessWidget {
  const _DetailSkeleton();

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: <Widget>[
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: const <Widget>[
                Row(
                  children: <Widget>[
                    SkeletonBox(width: 96, height: 28, radius: 8),
                    Spacer(),
                    SkeletonBox(width: 86, height: 20, radius: 6),
                  ],
                ),
                SizedBox(height: 16),
                SkeletonBox(width: double.infinity, height: 22),
                SizedBox(height: 10),
                SkeletonBox(width: 140, height: 12),
                SizedBox(height: 18),
                SkeletonBox(width: double.infinity, height: 48, radius: 10),
                SizedBox(height: 16),
                SkeletonBox(width: 210, height: 12),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: const <Widget>[
                SkeletonBox(width: 100, height: 14),
                SizedBox(height: 12),
                SkeletonBox(width: double.infinity, height: 14),
                SizedBox(height: 8),
                SkeletonBox(width: double.infinity, height: 14),
                SizedBox(height: 8),
                SkeletonBox(width: 220, height: 14),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _FeedbackCard extends ConsumerStatefulWidget {
  const _FeedbackCard({required this.reportId, this.feedback});

  final String reportId;
  final ReportFeedback? feedback;

  @override
  ConsumerState<_FeedbackCard> createState() => _FeedbackCardState();
}

class _FeedbackCardState extends ConsumerState<_FeedbackCard> {
  final TextEditingController _comment = TextEditingController();
  int _rating = 5;
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_saving) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ref.read(apiClientProvider).submitFeedback(
            widget.reportId,
            rating: _rating,
            comment: _comment.text.trim().isEmpty ? null : _comment.text.trim(),
          );
      ref.invalidate(reportDetailProvider(widget.reportId));
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Thank you for your feedback.')),
        );
      }
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } catch (_) {
      if (mounted) setState(() => _error = 'Could not submit feedback. Try again.');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ReportFeedback? feedback = widget.feedback;
    if (feedback != null) {
      return SectionCard(
        title: 'Your feedback',
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                for (int i = 1; i <= 5; i++)
                  Icon(
                    i <= feedback.rating ? Icons.star_rounded : Icons.star_border_rounded,
                    color: i <= feedback.rating ? Colors.amber : AppColors.border,
                    size: 22,
                  ),
                const SizedBox(width: 8),
                Text('${feedback.rating}/5',
                    style: Theme.of(context).textTheme.titleSmall),
              ],
            ),
            if (feedback.comment != null && feedback.comment!.isNotEmpty) ...<Widget>[
              const SizedBox(height: 10),
              Text(feedback.comment!, style: Theme.of(context).textTheme.bodyMedium),
            ],
          ],
        ),
      );
    }

    return SectionCard(
      title: 'Is the problem solved?',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            'The maintenance office approved this fix. Confirm whether it worked '
            'by rating the work and adding an optional comment.',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(color: AppColors.muted),
          ),
          const SizedBox(height: 12),
          Row(
            children: <Widget>[
              for (int i = 1; i <= 5; i++)
                IconButton(
                  tooltip: '$i star${i == 1 ? '' : 's'}',
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                  icon: Icon(
                    i <= _rating ? Icons.star_rounded : Icons.star_border_rounded,
                    color: i <= _rating ? Colors.amber : AppColors.border,
                    size: 30,
                  ),
                  onPressed: () => setState(() => _rating = i),
                ),
            ],
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _comment,
            maxLines: 3,
            maxLength: 1000,
            decoration: const InputDecoration(
              labelText: 'Comment (optional)',
              border: OutlineInputBorder(),
            ),
          ),
          if (_error != null) ...<Widget>[
            const SizedBox(height: 8),
            Text(_error!, style: TextStyle(color: AppColors.danger, fontSize: 12)),
          ],
          const SizedBox(height: 12),
          FilledButton(
            onPressed: _saving ? null : _submit,
            child: _saving
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text('Submit feedback'),
          ),
        ],
      ),
    );
  }
}

/// Reporter's "the problem is still there" path. Mirrors the server rule:
/// only from Resolved, only within 14 days, reason required. Outside the
/// window the card explains why the action is gone instead of hiding it.
class _ReopenCard extends ConsumerStatefulWidget {
  const _ReopenCard({required this.detail});

  final ReportDetail detail;

  @override
  ConsumerState<_ReopenCard> createState() => _ReopenCardState();
}

class _ReopenCardState extends ConsumerState<_ReopenCard> {
  final TextEditingController _reason = TextEditingController();
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  Future<void> _reopen() async {
    if (_saving) return;
    final String reason = _reason.text.trim();
    if (reason.isEmpty) {
      setState(() => _error = 'Tell us what is still wrong.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ref.read(apiClientProvider).changeStatus(
            widget.detail.id,
            to: 'Reopened',
            rowVersion: widget.detail.rowVersion,
            note: reason,
          );
      ref.invalidate(reportDetailProvider(widget.detail.id));
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Report reopened for review.')),
        );
      }
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Could not reopen the report. Try again.');
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final bool eligible = canReporterReopen(
      status: widget.detail.status,
      resolvedAt: widget.detail.resolvedAt,
    );

    if (!eligible) {
      final int days = reopenDaysLeft(resolvedAt: widget.detail.resolvedAt);
      return SectionCard(
        title: 'Still not fixed?',
        child: Text(
          widget.detail.resolvedAt == null
              ? 'Reopening is not available for this report.'
              : days == 0
                  ? 'The 14-day window to reopen this report has passed. '
                      'Contact the maintenance office directly.'
                  : 'You can reopen this report if the problem returns '
                      'within $days more day${days == 1 ? '' : 's'}.',
          style: theme.textTheme.bodySmall?.copyWith(color: AppColors.muted),
        ),
      );
    }

    final int days = reopenDaysLeft(resolvedAt: widget.detail.resolvedAt);
    return SectionCard(
      title: 'Still not fixed?',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            days <= 0
                ? 'If the problem is back, reopen this report and the office '
                    'will review it again. Today is the last day to do so.'
                : 'If the problem is back, reopen this report and the office '
                    'will review it again. You have $days day${days == 1 ? '' : 's'} left '
                    'to do so.',
            style:
                theme.textTheme.bodySmall?.copyWith(color: AppColors.muted),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _reason,
            maxLines: 3,
            maxLength: 1000,
            decoration: const InputDecoration(
              labelText: 'What is still wrong? (required)',
              border: OutlineInputBorder(),
            ),
          ),
          if (_error != null) ...<Widget>[
            const SizedBox(height: 8),
            Text(_error!,
                style: const TextStyle(color: AppColors.danger, fontSize: 12)),
          ],
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: _saving ? null : _reopen,
              icon: const Icon(Icons.replay_rounded, size: 20),
              label: _saving
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Reopen report'),
            ),
          ),
        ],
      ),
    );
  }
}
