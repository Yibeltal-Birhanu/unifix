import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api/api_exception.dart';
import '../../core/l10n/l10n.dart';
import '../../core/roles.dart';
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
    final DsTokens ds = context.ds;
    final AppStrings l10n = ref.watch(stringsProvider);
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final AsyncValue<ReportDetail> report = ref.watch(
      reportDetailProvider(reportId),
    );
    final AuthState auth = ref.watch(authControllerProvider);
    final bool isStudent = isReportingMember(auth.user?.roles);
    final bool isTechnician = auth.user?.roles.contains('Technician') ?? false;
    final String? token = ref.watch(apiClientProvider).accessToken;
    final Map<String, String>? headers = token == null
        ? null
        : <String, String>{'Authorization': 'Bearer $token'};

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: l10n.back,
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () {
            if (context.canPop()) {
              context.pop();
            } else {
              context.go('/reports');
            }
          },
        ),
        title: Text(l10n.reportDetailsTitle),
      ),
      body: report.when(
        loading: () => const _DetailSkeleton(),
        error: (Object error, StackTrace stack) {
          final bool notFound =
              error is ApiException && error.statusCode == 404;
          return ApiErrorView(
            error: notFound
                ? ApiException(message: l10n.reportNotFoundMsg, statusCode: 404)
                : error,
            title: notFound ? l10n.reportNotFoundTitle : null,
            onRetry: () => ref.invalidate(reportDetailProvider(reportId)),
          );
        },
        data: (ReportDetail detail) {
          final StatusInfo status = statusInfoFor(detail.status);
          final Color statusFg = isDark
              ? Color.lerp(status.color, Colors.white, 0.35)!
              : status.color;

          return RefreshIndicator(
            onRefresh: () => _refresh(ref),
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 32),
              children: <Widget>[
                DsEntrance(
                  child: Card(
                    clipBehavior: Clip.antiAlias,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.fromLTRB(18, 14, 18, 14),
                          decoration: BoxDecoration(
                            color: ds.accentSoft,
                            border: Border(bottom: BorderSide(color: ds.accentBorder)),
                          ),
                          child: Row(
                            children: <Widget>[
                              Icon(Icons.track_changes_rounded, size: 18, color: ds.accentText),
                              const SizedBox(width: 8),
                              Expanded(child: Text(l10n.reportDetailsTitle, style: Theme.of(context).textTheme.labelLarge?.copyWith(color: ds.accentText, fontWeight: FontWeight.w700))),
                              Text(formatDate(detail.submittedAt), style: Theme.of(context).textTheme.bodySmall?.copyWith(color: ds.textSecondary)),
                            ],
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.all(18),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: <Widget>[
                                  StatusBadge(status: detail.status, large: true),
                                  PriorityBadge(priority: detail.priority),
                                ],
                              ),
                          const SizedBox(height: 16),
                          Text(
                            detail.title,
                            style: Theme.of(context).textTheme.headlineSmall,
                          ),
                          const SizedBox(height: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: ds.surfaceSunken,
                              borderRadius: BorderRadius.circular(ds.radiusSm),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: <Widget>[
                                Icon(
                                  Icons.tag_rounded,
                                  size: 14,
                                  color: ds.textSecondary,
                                ),
                                const SizedBox(width: 4),
                                SelectableText(
                                  detail.referenceNumber,
                                  style: Theme.of(context).textTheme.labelSmall
                                      ?.copyWith(
                                        color: ds.textSecondary,
                                        fontFeatures: const <FontFeature>[
                                          FontFeature.tabularFigures(),
                                        ],
                                      ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 16),
                          Container(
                            padding: const EdgeInsets.all(13),
                            decoration: BoxDecoration(
                              color: status.color.withValues(
                                alpha: isDark ? 0.16 : 0.08,
                              ),
                              borderRadius: BorderRadius.circular(ds.radiusMd),
                              border: Border.all(
                                color: status.color.withValues(
                                  alpha: isDark ? 0.38 : 0.24,
                                ),
                              ),
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Icon(
                                  statusIconFor(detail.status),
                                  size: 19,
                                  color: statusFg,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    l10n.statusExplanation(detail.status),
                                    style: Theme.of(context).textTheme.bodySmall
                                        ?.copyWith(
                                          color: ds.textPrimary,
                                          height: 1.45,
                                        ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 16),
                          const Divider(height: 1),
                          const SizedBox(height: 14),
                          Row(
                            children: <Widget>[
                              Icon(
                                Icons.calendar_today_outlined,
                                size: 15,
                                color: ds.textSecondary,
                              ),
                              const SizedBox(width: 7),
                              Text(
                                l10n.submittedAtLabel(
                                  formatDateTime(detail.submittedAt),
                                ),
                                style: Theme.of(context).textTheme.bodySmall
                                    ?.copyWith(
                                      color: ds.textSecondary,
                                      fontFeatures: const <FontFeature>[
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: <Widget>[
                              Icon(
                                Icons.schedule_rounded,
                                size: 15,
                                color: detail.isOverdue
                                    ? ds.danger
                                    : ds.textSecondary,
                              ),
                              const SizedBox(width: 7),
                              Text(
                                dueLabel(
                                  detail.dueAt,
                                  isOverdue: detail.isOverdue,
                                  l10n: l10n,
                                ),
                                style: Theme.of(context).textTheme.bodySmall
                                    ?.copyWith(
                                      color: detail.isOverdue
                                          ? ds.danger
                                          : ds.textSecondary,
                                      fontWeight: detail.isOverdue
                                          ? FontWeight.w700
                                          : FontWeight.w500,
                                      fontFeatures: const <FontFeature>[
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
                ),
                if (isTechnician) ...<Widget>[
                  const SizedBox(height: 12),
                  TechnicianTaskActions(reportId: reportId, detail: detail),
                ],
                if (!isStudent &&
                    (detail.status == 'Resolved' ||
                        detail.status == 'Reopened' ||
                        detail.feedback != null)) ...<Widget>[
                  const SizedBox(height: 12),
                  _StudentVerificationCard(detail: detail),
                ],
                const SizedBox(height: 12),
                SectionCard(
                  title: l10n.descriptionLabel,
                  child: Text(
                    detail.description.isEmpty
                        ? l10n.noDescriptionProvided
                        : detail.description,
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                ),
                const SizedBox(height: 12),
                SectionCard(
                  title: l10n.locationLabel,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          color: ds.accentSoft,
                          borderRadius: BorderRadius.circular(ds.radiusMd),
                          border: Border.all(color: ds.accentBorder),
                        ),
                        child: Icon(
                          Icons.meeting_room_outlined,
                          color: ds.accentText,
                          size: 21,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              detail.location.display,
                              style: Theme.of(context).textTheme.titleSmall
                                  ?.copyWith(fontWeight: FontWeight.w700),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              detail.categoryName,
                              style: Theme.of(context).textTheme.bodySmall
                                  ?.copyWith(color: ds.textSecondary),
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
                    title: l10n.photosLabel,
                    trailing: Text(
                      '${detail.media.length}',
                      style: Theme.of(
                        context,
                      ).textTheme.labelSmall?.copyWith(color: ds.textSecondary),
                    ),
                    child: SizedBox(
                      height: 100,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: detail.media.length,
                        separatorBuilder: (_, _) => const SizedBox(width: 10),
                        itemBuilder: (BuildContext context, int index) {
                          final ReportMedia media = detail.media[index];
                          final String url = ref
                              .read(apiClientProvider)
                              .mediaUrl(media.url);
                          return Semantics(
                            button: true,
                            label: l10n.openPhotoA11y(index + 1),
                            child: GestureDetector(
                              onTap: () =>
                                  _openPhoto(context, url, headers, l10n),
                              child: Container(
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(
                                    ds.radiusMd,
                                  ),
                                  border: Border.all(color: ds.borderDefault),
                                ),
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(
                                    ds.radiusMd - 1,
                                  ),
                                  child: Image.network(
                                    url,
                                    headers: headers,
                                    width: 100,
                                    height: 100,
                                    fit: BoxFit.cover,
                                    errorBuilder:
                                        (
                                          BuildContext context,
                                          Object error,
                                          StackTrace? stack,
                                        ) {
                                          return Container(
                                            width: 100,
                                            height: 100,
                                            color: ds.surfaceSunken,
                                            child: Icon(
                                              Icons.broken_image_outlined,
                                              color: ds.textSecondary,
                                            ),
                                          );
                                        },
                                  ),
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
                  title: l10n.historyTitle,
                  child: detail.timeline.isEmpty
                      ? Text(
                          l10n.noUpdatesYet,
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(color: ds.textSecondary),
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
                if (isStudent &&
                    (detail.status == 'Resolved' ||
                        detail.feedback != null)) ...<Widget>[
                  const SizedBox(height: 12),
                  _FeedbackCard(
                    reportId: reportId,
                    feedback: detail.feedback,
                    canSubmit: detail.status == 'Resolved',
                  ),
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
    AppStrings l10n,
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
                    loadingBuilder:
                        (
                          BuildContext context,
                          Widget child,
                          ImageChunkEvent? progress,
                        ) {
                          if (progress == null) return child;
                          return const Center(
                            child: CircularProgressIndicator(
                              color: Colors.white,
                            ),
                          );
                        },
                    errorBuilder:
                        (
                          BuildContext context,
                          Object error,
                          StackTrace? stack,
                        ) {
                          return const Center(
                            child: Icon(
                              Icons.broken_image_outlined,
                              color: Colors.white54,
                              size: 48,
                            ),
                          );
                        },
                  ),
                ),
              ),
              Positioned(
                top: 8,
                right: 8,
                child: Material(
                  color: Colors.black.withValues(alpha: 0.55),
                  shape: const CircleBorder(),
                  child: IconButton(
                    tooltip: l10n.closePhotoTooltip,
                    onPressed: () => Navigator.of(dialogContext).pop(),
                    icon: const Icon(Icons.close_rounded, color: Colors.white),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _TimelineItem extends ConsumerWidget {
  const _TimelineItem({required this.entry, required this.isLast});

  final ReportTimelineEntry entry;
  final bool isLast;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings l10n = ref.watch(stringsProvider);
    final DsTokens ds = context.ds;
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final StatusInfo info = statusInfoFor(entry.newStatus);
    final Color fg = isDark
        ? Color.lerp(info.color, Colors.white, 0.35)!
        : info.color;

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          SizedBox(
            width: 22,
            child: Column(
              children: <Widget>[
                Container(
                  width: 14,
                  height: 14,
                  margin: const EdgeInsets.only(top: 3),
                  decoration: BoxDecoration(
                    color: info.color.withValues(alpha: isDark ? 0.24 : 0.14),
                    shape: BoxShape.circle,
                    border: Border.all(color: fg, width: 2.5),
                  ),
                ),
                if (!isLast)
                  Expanded(
                    child: Container(
                      width: 2,
                      margin: const EdgeInsets.symmetric(vertical: 4),
                      color: ds.borderDefault,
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
                          l10n.statusLabel(entry.newStatus),
                          style: Theme.of(context).textTheme.titleSmall
                              ?.copyWith(
                                color: fg,
                                fontWeight: FontWeight.w700,
                              ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        formatDateTime(entry.at),
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: ds.textTertiary,
                          fontSize: 12.5,
                          fontFeatures: const <FontFeature>[
                            FontFeature.tabularFigures(),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    entry.by,
                    style: Theme.of(
                      context,
                    ).textTheme.bodySmall?.copyWith(color: ds.textSecondary),
                  ),
                  if (entry.note != null &&
                      entry.note!.trim().isNotEmpty) ...<Widget>[
                    const SizedBox(height: 8),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(11),
                      decoration: BoxDecoration(
                        color: ds.surfaceSunken,
                        borderRadius: BorderRadius.circular(ds.radiusMd),
                        border: Border.all(color: ds.borderDefault),
                      ),
                      child: Text(
                        entry.note!,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: ds.textPrimary,
                          height: 1.45,
                        ),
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
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: const <Widget>[
                Row(
                  children: <Widget>[
                    SkeletonBox(width: 110, height: 28, radius: 999),
                    SizedBox(width: 8),
                    SkeletonBox(width: 96, height: 24, radius: 999),
                  ],
                ),
                SizedBox(height: 16),
                SkeletonBox(width: double.infinity, height: 24),
                SizedBox(height: 10),
                SkeletonBox(width: 140, height: 20),
                SizedBox(height: 18),
                SkeletonBox(width: double.infinity, height: 48, radius: 12),
                SizedBox(height: 16),
                SkeletonBox(width: 210, height: 12),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(18),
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
  const _FeedbackCard({
    required this.reportId,
    this.feedback,
    this.canSubmit = true,
  });

  final String reportId;
  final ReportFeedback? feedback;
  final bool canSubmit;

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
      await ref
          .read(apiClientProvider)
          .submitFeedback(
            widget.reportId,
            rating: _rating,
            comment: _comment.text.trim().isEmpty ? null : _comment.text.trim(),
          );
      ref.invalidate(reportDetailProvider(widget.reportId));
      if (mounted) {
        final AppStrings l10n = ref.read(stringsProvider);
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(l10n.thankYouFeedback)));
      }
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } catch (_) {
      if (mounted) {
        final AppStrings l10n = ref.read(stringsProvider);
        setState(() => _error = l10n.couldNotSubmitFeedback);
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppStrings l10n = ref.watch(stringsProvider);
    final DsTokens ds = context.ds;
    final ReportFeedback? feedback = widget.feedback;
    if (feedback != null) {
      return SectionCard(
        title: l10n.yourFeedbackTitle,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                for (int i = 1; i <= 5; i++)
                  Icon(
                    i <= feedback.rating
                        ? Icons.star_rounded
                        : Icons.star_border_rounded,
                    color: i <= feedback.rating ? ds.warning : ds.borderStrong,
                    size: 22,
                  ),
                const SizedBox(width: 8),
                Text(
                  '${feedback.rating}/5',
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    fontFeatures: const <FontFeature>[
                      FontFeature.tabularFigures(),
                    ],
                  ),
                ),
              ],
            ),
            if (feedback.comment != null &&
                feedback.comment!.isNotEmpty) ...<Widget>[
              const SizedBox(height: 10),
              Text(
                feedback.comment!,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ],
          ],
        ),
      );
    }

    if (!widget.canSubmit) {
      return const SizedBox.shrink();
    }

    return SectionCard(
      title: l10n.isTheProblemSolvedTitle,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            l10n.feedbackPromptBody,
            style: Theme.of(
              context,
            ).textTheme.bodySmall?.copyWith(color: ds.textSecondary),
          ),
          const SizedBox(height: 12),
          Row(
            children: <Widget>[
              for (int i = 1; i <= 5; i++)
                IconButton(
                  tooltip: l10n.starTooltip(i),
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(
                    minWidth: 44,
                    minHeight: 44,
                  ),
                  icon: Icon(
                    i <= _rating
                        ? Icons.star_rounded
                        : Icons.star_border_rounded,
                    color: i <= _rating ? ds.warning : ds.borderStrong,
                    size: 30,
                  ),
                  onPressed: () => setState(() => _rating = i),
                ),
              const SizedBox(width: 6),
              Text(
                '$_rating/5',
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  color: ds.textSecondary,
                  fontFeatures: const <FontFeature>[
                    FontFeature.tabularFigures(),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _comment,
            maxLines: 3,
            maxLength: 1000,
            decoration: InputDecoration(labelText: l10n.commentOptionalLabel),
          ),
          if (_error != null) ...<Widget>[
            const SizedBox(height: 8),
            InlineMessage(
              message: _error!,
              icon: Icons.error_outline_rounded,
              tone: InlineTone.error,
            ),
          ],
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: _saving ? null : _submit,
              child: _saving
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.2,
                        color: Colors.white,
                      ),
                    )
                  : Text(l10n.submitFeedback),
            ),
          ),
        ],
      ),
    );
  }
}

class _StudentVerificationCard extends ConsumerWidget {
  const _StudentVerificationCard({required this.detail});

  final ReportDetail detail;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings l10n = ref.watch(stringsProvider);
    final ThemeData theme = Theme.of(context);
    final DsTokens ds = context.ds;
    final ReportFeedback? feedback = detail.feedback;
    final bool isReopened = detail.status == 'Reopened';

    final (
      String badgeLabel,
      Color badgeColor,
      Color badgeBg,
      IconData badgeIcon,
    ) = feedback != null
        ? (isReopened
              ? (
                  l10n.reopenedAfterRating,
                  ds.warning,
                  ds.warningSoft,
                  Icons.replay_rounded,
                )
              : (
                  l10n.verifiedByStudent,
                  ds.success,
                  ds.successSoft,
                  Icons.verified_rounded,
                ))
        : isReopened
        ? (
            l10n.reopenedByStudent,
            ds.warning,
            ds.warningSoft,
            Icons.replay_rounded,
          )
        : (
            l10n.awaitingStudent,
            ds.warning,
            ds.warningSoft,
            Icons.hourglass_top_rounded,
          );

    String? reopenNote;
    if (isReopened) {
      for (final ReportTimelineEntry entry in detail.timeline.reversed) {
        if (entry.newStatus == 'Reopened' &&
            entry.note != null &&
            entry.note!.trim().isNotEmpty) {
          reopenNote = entry.note!.trim();
          break;
        }
      }
    }

    return SectionCard(
      title: l10n.studentVerificationTitle,
      trailing: Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
        decoration: BoxDecoration(
          color: badgeBg,
          borderRadius: BorderRadius.circular(ds.radiusFull),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(badgeIcon, size: 14, color: badgeColor),
            const SizedBox(width: 5),
            Text(
              badgeLabel,
              style: theme.textTheme.labelSmall?.copyWith(
                color: badgeColor,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          if (feedback != null) ...<Widget>[
            Row(
              children: <Widget>[
                for (int i = 1; i <= 5; i++)
                  Icon(
                    i <= feedback.rating
                        ? Icons.star_rounded
                        : Icons.star_border_rounded,
                    color: i <= feedback.rating ? ds.warning : ds.borderStrong,
                    size: 22,
                  ),
                const SizedBox(width: 8),
                Text(
                  '${feedback.rating}/5',
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontFeatures: const <FontFeature>[
                      FontFeature.tabularFigures(),
                    ],
                  ),
                ),
                if (feedback.createdAt != null) ...<Widget>[
                  const Spacer(),
                  Text(
                    formatDateTime(feedback.createdAt),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: ds.textSecondary,
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 10),
            if (feedback.comment != null && feedback.comment!.trim().isNotEmpty)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: ds.surfaceSunken,
                  borderRadius: BorderRadius.circular(ds.radiusMd),
                ),
                child: Text(
                  '“${feedback.comment!.trim()}”',
                  style: theme.textTheme.bodyMedium,
                ),
              )
            else
              Text(
                l10n.noWrittenComment,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: ds.textSecondary,
                ),
              ),
          ] else if (isReopened) ...<Widget>[
            Text(
              reopenNote ?? l10n.studentReopenedDefault,
              style: theme.textTheme.bodyMedium,
            ),
          ] else ...<Widget>[
            Text(
              l10n.awaitingStudentMsg,
              style: theme.textTheme.bodySmall?.copyWith(
                color: ds.textSecondary,
                height: 1.45,
              ),
            ),
          ],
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
      final AppStrings l10n = ref.read(stringsProvider);
      setState(() => _error = l10n.tellUsStillWrong);
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ref
          .read(apiClientProvider)
          .changeStatus(
            widget.detail.id,
            to: 'Reopened',
            rowVersion: widget.detail.rowVersion,
            note: reason,
          );
      ref.invalidate(reportDetailProvider(widget.detail.id));
      if (mounted) {
        final AppStrings l10n = ref.read(stringsProvider);
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(l10n.reportReopenedSnack)));
      }
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } catch (_) {
      if (mounted) {
        final AppStrings l10n = ref.read(stringsProvider);
        setState(() => _error = l10n.couldNotReopenReport);
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppStrings l10n = ref.watch(stringsProvider);
    final ThemeData theme = Theme.of(context);
    final DsTokens ds = context.ds;
    final bool eligible = canReporterReopen(
      status: widget.detail.status,
      resolvedAt: widget.detail.resolvedAt,
    );

    if (!eligible) {
      final int days = reopenDaysLeft(resolvedAt: widget.detail.resolvedAt);
      return SectionCard(
        title: l10n.stillNotFixedTitle,
        child: Text(
          widget.detail.resolvedAt == null
              ? l10n.reopeningNotAvailable
              : days == 0
              ? l10n.reopenWindowPassed
              : l10n.reopenWindowDaysLeft(days),
          style: theme.textTheme.bodySmall?.copyWith(color: ds.textSecondary),
        ),
      );
    }

    final int days = reopenDaysLeft(resolvedAt: widget.detail.resolvedAt);
    return SectionCard(
      title: l10n.stillNotFixedTitle,
      trailing: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: ds.surfaceSunken,
          borderRadius: BorderRadius.circular(ds.radiusFull),
          border: Border.all(color: ds.borderDefault),
        ),
        child: Text(
          l10n.daysLeftChip(days),
          style: theme.textTheme.labelSmall?.copyWith(color: ds.textSecondary),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            l10n.reopenBodyDaysLeft(days),
            style: theme.textTheme.bodySmall?.copyWith(color: ds.textSecondary),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _reason,
            maxLines: 3,
            maxLength: 1000,
            decoration: InputDecoration(labelText: l10n.whatIsStillWrongLabel),
          ),
          if (_error != null) ...<Widget>[
            const SizedBox(height: 8),
            InlineMessage(
              message: _error!,
              icon: Icons.error_outline_rounded,
              tone: InlineTone.error,
            ),
          ],
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: _saving ? null : _reopen,
              icon: const Icon(Icons.replay_rounded, size: 20),
              label: _saving
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Text(l10n.reopenReportButton),
            ),
          ),
        ],
      ),
    );
  }
}
