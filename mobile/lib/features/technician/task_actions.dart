import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/api/api_exception.dart';
import '../../core/theme.dart';
import '../../core/l10n/l10n.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/status_labels.dart';
import '../../models/report.dart';
import '../../models/technician.dart';
import '../../providers/auth_providers.dart';
import '../../providers/report_providers.dart';
import '../../widgets/common.dart';

/// Technician-only panel inside the shared task detail screen.
///
/// Every mutation uses the row version from the currently loaded detail, so a
/// stale screen gets a clear 409 instead of silently overwriting someone else.
class TechnicianTaskActions extends ConsumerStatefulWidget {
  const TechnicianTaskActions({
    super.key,
    required this.reportId,
    required this.detail,
  });

  final String reportId;
  final ReportDetail detail;

  @override
  ConsumerState<TechnicianTaskActions> createState() =>
      _TechnicianTaskActionsState();
}

class _TechnicianTaskActionsState extends ConsumerState<TechnicianTaskActions> {
  static const int _maxPhotoBytes = 10 * 1024 * 1024;

  AppStrings get _strings => ref.read(stringsProvider);

  final ImagePicker _picker = ImagePicker();
  final List<String> _evidenceIds = <String>[];

  bool _busy = false;
  String? _busyLabel;
  String? _error;
  bool _errorIsStale = false;
  String? _notice;

  @override
  void initState() {
    super.initState();
    _evidenceIds.addAll(_mineEvidenceIds(widget.detail));
  }

  @override
  void didUpdateWidget(covariant TechnicianTaskActions oldWidget) {
    super.didUpdateWidget(oldWidget);
    final List<String> next = _mineEvidenceIds(widget.detail);
    if (!_sameEvidence(next)) {
      setState(() {
        _evidenceIds
          ..clear()
          ..addAll(next);
      });
    }
  }

  /// Only this technician's completion photos are valid evidence. The API
  /// rejects a colleague's photo from an earlier visit, even though it is still
  /// attached to the report.
  List<String> _mineEvidenceIds(ReportDetail detail) {
    return detail.media
        .where(
          (ReportMedia media) =>
              media.kind == 'Completion' && media.uploadedByMe,
        )
        .map((ReportMedia media) => media.id)
        .where((String id) => id.isNotEmpty)
        .toSet()
        .toList(growable: false);
  }

  bool _sameEvidence(List<String> ids) {
    if (ids.length != _evidenceIds.length) return false;
    return ids.every((String id) => _evidenceIds.contains(id));
  }

  ReportMedia? _mediaFor(String id) {
    for (final ReportMedia media in widget.detail.media) {
      if (media.id == id) return media;
    }
    return null;
  }

  void _reload() {
    if (!mounted) return;
    setState(() {
      _error = null;
      _errorIsStale = false;
    });
    ref.invalidate(reportDetailProvider(widget.reportId));
    ref.invalidate(workUpdatesProvider(widget.reportId));
    ref.invalidate(assignmentsProvider);
  }

  Future<void> _run(
    Future<void> Function() operation, {
    String? busyLabel,
    String? successMessage,
  }) async {
    if (_busy || !mounted) return;
    setState(() {
      _busy = true;
      _busyLabel = busyLabel;
      _error = null;
      _errorIsStale = false;
      _notice = null;
    });
    try {
      await operation();
      if (!mounted) return;
      ref.invalidate(reportDetailProvider(widget.reportId));
      ref.invalidate(workUpdatesProvider(widget.reportId));
      ref.invalidate(assignmentsProvider);
      setState(() {
        _busy = false;
        _busyLabel = null;
        if (successMessage != null) _notice = successMessage;
      });
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _busyLabel = null;
        _error = _strings.apiMessage(error, fallback: _strings.actionCouldNotComplete);
        _errorIsStale = error.code == 'stale_row';
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _busyLabel = null;
        _error = _strings.actionCouldNotComplete;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final l = ref.watch(stringsProvider);
    final String status = widget.detail.status;
    final StatusInfo statusInfo = statusInfoFor(status);
    final bool canWork = status == 'InProgress' || status == 'OnHold';
    final bool canSubmit = status == 'InProgress';
    final String? token = ref.watch(apiClientProvider).accessToken;
    final Map<String, String>? photoHeaders = token == null
        ? null
        : <String, String>{'Authorization': 'Bearer $token'};

    return SectionCard(
      title: l.workActionsTitle,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          _statusCallout(statusInfo, status),
          if (_error != null) ...<Widget>[
            const SizedBox(height: 10),
            InlineMessage(
              message: _error!,
              icon: Icons.error_outline_rounded,
              tone: InlineTone.error,
              actionLabel: _errorIsStale ? _strings.refresh : null,
              onAction: _errorIsStale ? _reload : null,
            ),
          ],
          if (_notice != null) ...<Widget>[
            const SizedBox(height: 10),
            InlineMessage(
              message: _notice!,
              icon: Icons.check_circle_outline_rounded,
              tone: InlineTone.success,
            ),
          ],
          const SizedBox(height: 14),
          if (status == 'Assigned')
            FilledButton.icon(
              onPressed: _busy ? null : _accept,
              icon: _busy
                  ? const _ButtonSpinner()
                  : const Icon(Icons.play_arrow_rounded),
              label: Text(
                _busy
                    ? (_busyLabel ?? _strings.startingEllipsis)
                    : _strings.acceptTask,
              ),
            ),
          if (status == 'OnHold') ...[
            FilledButton.icon(
              onPressed: _busy ? null : _resume,
              icon: _busy
                  ? const _ButtonSpinner()
                  : const Icon(Icons.play_circle_outline_rounded),
              label: Text(
                _busy
                    ? (_busyLabel ?? _strings.resumingEllipsis)
                    : _strings.resumeTask,
              ),
            ),
            const SizedBox(height: 10),
          ],
          if (canWork) ...<Widget>[
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                OutlinedButton.icon(
                  onPressed: _busy ? null : _addNote,
                  icon: const Icon(Icons.note_add_outlined, size: 19),
                  label: Text(_strings.addNote),
                ),
                OutlinedButton.icon(
                  onPressed: _busy ? null : _logTime,
                  icon: const Icon(Icons.timer_outlined, size: 19),
                  label: Text(_strings.logTime),
                ),
                if (canSubmit)
                  OutlinedButton.icon(
                    onPressed: _busy ? null : _hold,
                    icon: const Icon(
                      Icons.pause_circle_outline_rounded,
                      size: 19,
                    ),
                    label: Text(_strings.putOnHold),
                  ),
              ],
            ),
          ],
          if (canSubmit) ...<Widget>[
            const SizedBox(height: 22),
            _evidenceSection(theme, photoHeaders),
          ],
          if (!canWork &&
              status != 'Assigned' &&
              status != 'PendingVerification') ...<Widget>[
            const SizedBox(height: 12),
            InlineMessage(
              message: _strings.taskClosedMsg,
              icon: Icons.info_outline_rounded,
              tone: InlineTone.info,
            ),
          ],
        ],
      ),
    );
  }

  Widget _statusCallout(StatusInfo info, String status) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 11, 12, 11),
      decoration: BoxDecoration(
        color: info.color.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(_iconFor(status), size: 19, color: info.color),
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              _strings.technicianNextStep(status),
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                height: 1.4,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }

  IconData _iconFor(String status) => switch (status) {
    'Assigned' => Icons.assignment_turned_in_outlined,
    'OnHold' => Icons.pause_circle_outline_rounded,
    'InProgress' => Icons.handyman_outlined,
    'PendingVerification' => Icons.hourglass_top_rounded,
    'Resolved' => Icons.verified_outlined,
    _ => Icons.info_outline_rounded,
  };

  Widget _evidenceSection(ThemeData theme, Map<String, String>? headers) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: Text(
                _strings.completionPhotoTitle,
                style: theme.textTheme.titleSmall,
              ),
            ),
            Text(
              _evidenceIds.isEmpty
                  ? _strings.requiredLabel
                  : _strings.photosReadyCount(_evidenceIds.length),
              style: theme.textTheme.labelSmall?.copyWith(
                color: _evidenceIds.isEmpty
                    ? context.ds.warning
                    : context.ds.success,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (_evidenceIds.isEmpty)
          Container(
            padding: const EdgeInsets.all(13),
            decoration: BoxDecoration(
              color: context.ds.surfaceRaised,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: context.ds.borderDefault),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Icon(
                  Icons.add_a_photo_outlined,
                  size: 20,
                  color: context.ds.accentText,
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: Text(
                    _strings.completionPhotoHint,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: context.ds.textSecondary,
                      height: 1.4,
                    ),
                  ),
                ),
              ],
            ),
          )
        else
          SizedBox(
            height: 92,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: _evidenceIds.length,
              separatorBuilder: (_, _) => const SizedBox(width: 10),
              itemBuilder: (BuildContext context, int index) {
                return _evidenceTile(
                  id: _evidenceIds[index],
                  index: index,
                  headers: headers,
                );
              },
            ),
          ),
        const SizedBox(height: 10),
        OutlinedButton.icon(
          onPressed: _busy ? null : _pickCompletionPhoto,
          icon: _busy
              ? _ButtonSpinner(color: context.ds.accentText)
              : const Icon(Icons.add_a_photo_outlined, size: 19),
          label: Text(
            _busy
                ? (_busyLabel ?? _strings.workingEllipsis)
                : _evidenceIds.isEmpty
                ? _strings.addCompletionPhoto
                : _strings.addAnotherPhoto,
          ),
        ),
        const SizedBox(height: 10),
        FilledButton.icon(
          onPressed: _busy ? null : _submit,
          icon: _busy && _busyLabel == _strings.sendingFixEllipsis
              ? const _ButtonSpinner()
              : const Icon(Icons.send_rounded),
          label: Text(
            _busy && _busyLabel == _strings.sendingFixEllipsis
                ? _strings.sendingFixEllipsis
                : _strings.sendFixToAdmin,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          _evidenceIds.isEmpty
              ? _strings.existingPhotoWillBeUsed
              : _strings.adminChecksBeforeClosing,
          textAlign: TextAlign.center,
          style: theme.textTheme.bodySmall?.copyWith(
            color: context.ds.textSecondary,
            height: 1.4,
          ),
        ),
      ],
    );
  }

  Widget _evidenceTile({
    required String id,
    required int index,
    required Map<String, String>? headers,
  }) {
    final ReportMedia? media = _mediaFor(id);
    final String? url = media == null
        ? null
        : ref.read(apiClientProvider).mediaUrl(media.url);
    return Semantics(
      image: true,
      label: _strings.completionPhotoA11y(index + 1),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(context.ds.radiusMd),
        child: Container(
          width: 92,
          height: 92,
          color: context.ds.accentSoft,
          child: Stack(
            fit: StackFit.expand,
            children: <Widget>[
              if (url == null || url.isEmpty)
                Icon(Icons.image_outlined, color: context.ds.accentText)
              else
                Image.network(
                  url,
                  headers: headers,
                  fit: BoxFit.cover,
                  errorBuilder:
                      (BuildContext context, Object error, StackTrace? stack) {
                        return Icon(
                          Icons.broken_image_outlined,
                          color: context.ds.textSecondary,
                        );
                      },
                ),
              Positioned(
                top: 5,
                right: 5,
                child: Container(
                  width: 22,
                  height: 22,
                  decoration: BoxDecoration(
                    color: context.ds.success,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.check_rounded,
                    size: 15,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _accept() {
    return _run(
      () => ref
          .read(apiClientProvider)
          .acceptTask(widget.reportId, widget.detail.rowVersion)
          .then((_) {}),
      busyLabel: _strings.acceptingTaskEllipsis,
      successMessage: _strings.taskAcceptedSuccess,
    );
  }

  Future<void> _hold() async {
    final String? note = await _promptText(
      context,
      title: _strings.whyOnHoldTitle,
      hintText: _strings.holdReasonHint,
      labelText: _strings.reasonLabel,
      mustEnter: true,
      maxLines: 3,
      confirmLabel: _strings.putOnHold,
    );
    if (note == null || !mounted) return;
    await _run(
      () => ref
          .read(apiClientProvider)
          .holdTask(widget.reportId, note, widget.detail.rowVersion)
          .then((_) {}),
      busyLabel: _strings.savingEllipsis,
      successMessage: _strings.taskOnHoldSuccess,
    );
  }

  Future<void> _resume() async {
    final String? note = await _promptText(
      context,
      title: _strings.readyToResumeTitle,
      hintText: _strings.whatChangedHint,
      labelText: _strings.noteLabel,
      mustEnter: true,
      maxLines: 3,
      confirmLabel: _strings.resumeTask,
    );
    if (note == null || !mounted) return;
    await _run(
      () => ref
          .read(apiClientProvider)
          .resumeTask(widget.reportId, note, widget.detail.rowVersion)
          .then((_) {}),
      busyLabel: _strings.resumingEllipsis,
      successMessage: _strings.taskResumedSuccess,
    );
  }

  Future<void> _addNote() async {
    final String? note = await _promptText(
      context,
      title: _strings.addInternalNoteTitle,
      hintText: _strings.whatFoundOrDidHint,
      labelText: _strings.noteLabel,
      mustEnter: true,
      maxLines: 4,
      confirmLabel: _strings.saveNote,
    );
    if (note == null || !mounted) return;
    await _run(
      () => ref
          .read(apiClientProvider)
          .addWorkNote(widget.reportId, note)
          .then((_) {}),
      busyLabel: _strings.savingNoteEllipsis,
      successMessage: _strings.noteSavedSuccess,
    );
  }

  Future<void> _logTime() async {
    final String? value = await _promptText(
      context,
      title: _strings.logTime,
      hintText: _strings.minutesSpentHint,
      labelText: _strings.minutesLabel,
      mustEnter: true,
      keyboardType: TextInputType.number,
      confirmLabel: _strings.logTime,
      validator: (String? raw) {
        final int? minutes = int.tryParse((raw ?? '').trim());
        if (minutes == null || minutes < 1 || minutes > 1440) {
          return _strings.enterMinutesRange;
        }
        return null;
      },
    );
    if (value == null || !mounted) return;
    final int minutes = int.parse(value.trim());
    await _run(
      () => ref
          .read(apiClientProvider)
          .logWorkTime(widget.reportId, minutes: minutes)
          .then((_) {}),
      busyLabel: _strings.savingTimeEllipsis,
      successMessage: _strings.minutesLoggedSuccess(minutes),
    );
  }

  Future<void> _submit() async {
    final String? note = await _promptText(
      context,
      title: _strings.sendFixConfirmTitle,
      hintText: _strings.sendFixSummaryHint,
      labelText: _strings.summaryOptionalLabel,
      mustEnter: false,
      maxLines: 3,
      confirmLabel: _strings.sendFix,
    );
    if (note == null || !mounted) return;
    await _run(
      () => ref
          .read(apiClientProvider)
          .submitForVerification(
            widget.reportId,
            evidenceMediaIds: _evidenceIds,
            rowVersion: widget.detail.rowVersion,
            note: note,
          )
          .then((_) {}),
      busyLabel: _strings.sendingFixEllipsis,
      successMessage: _strings.fixSentSuccess,
    );
  }

  Future<void> _pickCompletionPhoto() async {
    if (_busy) return;
    final ImageSource? source = await showModalBottomSheet<ImageSource>(
      context: context,
      builder: (BuildContext context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: Text(_strings.takePhoto),
              onTap: () => Navigator.of(context).pop(ImageSource.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: Text(_strings.chooseFromGallery),
              onTap: () => Navigator.of(context).pop(ImageSource.gallery),
            ),
          ],
        ),
      ),
    );
    if (source == null || !mounted) return;

    XFile? file;
    try {
      file = await _picker.pickImage(
        source: source,
        imageQuality: 85,
        maxWidth: 2400,
      );
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = _strings.couldNotOpenCameraGallery;
        _errorIsStale = false;
      });
      return;
    }
    if (file == null || !mounted) return;

    final XFile picked = file;
    final Uint8List bytes;
    try {
      bytes = await file.readAsBytes();
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = _strings.photoUnreadable;
        _errorIsStale = false;
      });
      return;
    }
    if (!mounted) return;

    if (bytes.isEmpty) {
      setState(() {
        _error = _strings.photoEmpty;
        _errorIsStale = false;
      });
      return;
    }
    if (bytes.length > _maxPhotoBytes) {
      setState(() {
        _error = _strings.photoTooLargeChooseUnder10;
        _errorIsStale = false;
      });
      return;
    }

    await _run(
      () async {
        final MediaUpload upload = await ref
            .read(apiClientProvider)
            .uploadCompletionImage(
              reportId: widget.reportId,
              bytes: bytes,
              filename: picked.name,
              contentType: _contentType(picked),
            );
        if (!_evidenceIds.contains(upload.id)) _evidenceIds.add(upload.id);
      },
      busyLabel: _strings.uploadingPhotoEllipsis,
      successMessage: _strings.completionPhotoAdded,
    );
  }

  String _contentType(XFile file) {
    final String? mime = file.mimeType;
    if (mime != null && mime.startsWith('image/')) return mime;
    final String name = file.name.toLowerCase();
    if (name.endsWith('.png')) return 'image/png';
    if (name.endsWith('.webp')) return 'image/webp';
    return 'image/jpeg';
  }

  Future<String?> _promptText(
    BuildContext context, {
    required String title,
    required String hintText,
    required String labelText,
    required bool mustEnter,
    int maxLines = 1,
    TextInputType keyboardType = TextInputType.text,
    required String confirmLabel,
    String? Function(String?)? validator,
  }) {
    final TextEditingController controller = TextEditingController();
    final GlobalKey<FormState> formKey = GlobalKey<FormState>();
    return showDialog<String>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        title: Text(title),
        content: Form(
          key: formKey,
          child: TextFormField(
            controller: controller,
            autofocus: true,
            maxLines: maxLines,
            keyboardType: keyboardType,
            decoration: InputDecoration(
              labelText: labelText,
              hintText: hintText,
              border: const OutlineInputBorder(),
            ),
            validator:
                validator ??
                (String? value) {
                  if (mustEnter && (value ?? '').trim().isEmpty) {
                    return _strings.pleaseEnterValue;
                  }
                  return null;
                },
          ),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(_strings.cancel),
          ),
          FilledButton(
            onPressed: () {
              if (formKey.currentState?.validate() ?? false) {
                Navigator.of(context).pop(controller.text.trim());
              }
            },
            child: Text(confirmLabel),
          ),
        ],
      ),
    ).whenComplete(controller.dispose);
  }
}

class _ButtonSpinner extends StatelessWidget {
  const _ButtonSpinner({this.color = Colors.white});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 17,
      height: 17,
      child: CircularProgressIndicator(strokeWidth: 2, color: color),
    );
  }
}

/// Internal notes and logged time. Visible to the technician and the office,
/// never to the student.
class TechnicianWorkLog extends ConsumerWidget {
  const TechnicianWorkLog({super.key, required this.reportId});

  final String reportId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ThemeData theme = Theme.of(context);
    final strings = ref.watch(stringsProvider);
    final AsyncValue<List<WorkUpdateItem>> updates = ref.watch(
      workUpdatesProvider(reportId),
    );
    return SectionCard(
      title: strings.workLogTitle,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(
            strings.workLogPrivacyNote,
            style: theme.textTheme.bodySmall?.copyWith(
              color: context.ds.textSecondary,
            ),
          ),
          const SizedBox(height: 12),
          updates.when(
            loading: () => const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
            ),
            error: (Object error, StackTrace stack) => ApiErrorView(
              error: error,
              compact: true,
              onRetry: () => ref.invalidate(workUpdatesProvider(reportId)),
            ),
            data: (List<WorkUpdateItem> items) {
              if (items.isEmpty) {
                return Text(
                  strings.noNotesOrTimeLogged,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: context.ds.textSecondary,
                  ),
                );
              }
              return Column(
                children: <Widget>[
                  for (final WorkUpdateItem item in items)
                    _WorkLogRow(item: item, strings: strings),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

class _WorkLogRow extends StatelessWidget {
  const _WorkLogRow({required this.item, required this.strings});

  final AppStrings strings;

  final WorkUpdateItem item;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final (IconData icon, String title, Color color) = switch (item.type) {
      'Hold' => (
        Icons.pause_circle_outline_rounded,
        strings.putOnHold,
        context.ds.warning,
      ),
      'Resume' => (
        Icons.play_circle_outline_rounded,
        strings.workLogResumed,
        context.ds.success,
      ),
      'Time' => (
        Icons.timer_outlined,
        strings.minutesLoggedEntry(item.minutesSpent ?? 0),
        context.ds.accentText,
      ),
      _ => (Icons.note_outlined, strings.internalNoteEntry, context.ds.accentText),
    };
    final bool hasDescription = item.description.trim().isNotEmpty;
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(9),
            ),
            child: Icon(icon, size: 18, color: color),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(title, style: theme.textTheme.labelLarge),
                    ),
                    Text(
                      formatDateTime(item.createdAt, l10n: strings),
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: context.ds.textSecondary,
                      ),
                    ),
                  ],
                ),
                if (hasDescription) ...<Widget>[
                  const SizedBox(height: 3),
                  Text(
                    item.description,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: context.ds.textSecondary,
                      height: 1.45,
                    ),
                  ),
                ],
                const SizedBox(height: 2),
                Text(
                  item.authorName,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: context.ds.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
