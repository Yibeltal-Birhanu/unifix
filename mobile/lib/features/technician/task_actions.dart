import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/api/api_exception.dart';
import '../../core/theme.dart';
import '../../core/utils/formatters.dart';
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

  final ImagePicker _picker = ImagePicker();
  final List<String> _evidenceIds = <String>[];

  bool _busy = false;
  String? _error;
  String? _notice;

  @override
  void initState() {
    super.initState();
    _syncExistingEvidence();
  }

  @override
  void didUpdateWidget(covariant TechnicianTaskActions oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.detail.media.length != widget.detail.media.length) {
      _syncExistingEvidence();
    }
  }

  void _syncExistingEvidence() {
    final List<String> ids = widget.detail.media
        .where((ReportMedia media) => media.kind == 'Completion')
        .map((ReportMedia media) => media.id)
        .where((String id) => id.isNotEmpty)
        .toList(growable: false);
    if (ids.length == _evidenceIds.length &&
        ids.every((String id) => _evidenceIds.contains(id))) {
      return;
    }
    setState(() {
      _evidenceIds
        ..clear()
        ..addAll(ids);
    });
  }

  Future<void> _run(
    Future<void> Function() operation, {
    String? successMessage,
  }) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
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
        if (successMessage != null) _notice = successMessage;
      });
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = error.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = 'That action could not be completed. Please try again.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final String status = widget.detail.status;
    final bool canWork = status == 'InProgress' || status == 'OnHold';
    final bool canSubmit = status == 'InProgress';

    return SectionCard(
      title: 'Work actions',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          if (_error != null) ...<Widget>[
            InlineMessage(
              message: _error!,
              icon: Icons.error_outline_rounded,
              tone: InlineTone.error,
            ),
            const SizedBox(height: 10),
          ],
          if (_notice != null) ...<Widget>[
            InlineMessage(
              message: _notice!,
              icon: Icons.check_circle_outline_rounded,
              tone: InlineTone.success,
            ),
            const SizedBox(height: 10),
          ],
          if (status == 'Assigned') ...<Widget>[
            FilledButton.icon(
              onPressed: _busy ? null : _accept,
              icon: const Icon(Icons.play_arrow_rounded),
              label: const Text('Accept task'),
            ),
          ],
          if (status == 'OnHold') ...<Widget>[
            FilledButton.icon(
              onPressed: _busy ? null : _resume,
              icon: const Icon(Icons.play_circle_outline_rounded),
              label: const Text('Resume task'),
            ),
            const SizedBox(height: 8),
          ],
          if (canWork) ...<Widget>[
            OutlinedButton.icon(
              onPressed: _busy ? null : _addNote,
              icon: const Icon(Icons.note_add_outlined),
              label: const Text('Add internal note'),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: _busy ? null : _logTime,
              icon: const Icon(Icons.timer_outlined),
              label: const Text('Log time'),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: _busy ? null : _hold,
              icon: const Icon(Icons.pause_circle_outline_rounded),
              label: const Text('Put on hold'),
            ),
          ],
          if (canSubmit) ...<Widget>[
            const SizedBox(height: 18),
            Text('Completion evidence', style: theme.textTheme.titleSmall),
            const SizedBox(height: 6),
            Text(
              'Upload at least one photo of the finished work, then send it to the admin for approval.',
              style: theme.textTheme.bodySmall
                  ?.copyWith(color: AppColors.muted, height: 1.4),
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: _busy ? null : _pickCompletionPhoto,
              icon: const Icon(Icons.add_a_photo_outlined),
              label: const Text('Upload completion photo'),
            ),
            if (_evidenceIds.isNotEmpty) ...<Widget>[
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                children: <Widget>[
                  for (final String id in _evidenceIds)
                    Chip(
                      avatar: const Icon(Icons.check_circle_outline_rounded,
                          size: 17),
                      label: Text('Photo ${id.substring(0, 6)}'),
                    ),
                ],
              ),
            ],
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: _busy ? null : _submit,
              icon: const Icon(Icons.send_rounded),
              label: const Text('Send fix to admin'),
            ),
          ],
          if (!canWork && status != 'Assigned') ...<Widget>[
            InlineMessage(
              message: status == 'PendingVerification'
                  ? 'Fix sent to the admin. Waiting for approval.'
                  : 'This task is closed. No further technician action is needed.',
              icon: Icons.info_outline_rounded,
              tone: InlineTone.info,
            ),
          ],
          const SizedBox(height: 18),
          Text('Internal work log', style: theme.textTheme.titleSmall),
          const SizedBox(height: 8),
          _WorkLogList(reportId: widget.reportId),
        ],
      ),
    );
  }

  Future<void> _accept() {
    return _run(
      () => ref
          .read(apiClientProvider)
          .acceptTask(widget.reportId, widget.detail.rowVersion)
          .then((_) {}),
      successMessage: 'Task accepted. You can now log work.',
    );
  }

  Future<void> _hold() async {
    final String? note = await _promptText(
      context,
      title: 'Why is this task on hold?',
      hintText: 'Waiting for a replacement part, access, approval…',
      labelText: 'Reason',
      mustEnter: true,
      maxLines: 3,
    );
    if (note == null) return;
    await _run(
      () => ref
          .read(apiClientProvider)
          .holdTask(widget.reportId, note, widget.detail.rowVersion)
          .then((_) {}),
      successMessage: 'Task is on hold.',
    );
  }

  Future<void> _resume() async {
    final String? note = await _promptText(
      context,
      title: 'Ready to resume?',
      hintText: 'What changed?',
      labelText: 'Note',
      mustEnter: true,
      maxLines: 3,
    );
    if (note == null) return;
    await _run(
      () => ref
          .read(apiClientProvider)
          .resumeTask(widget.reportId, note, widget.detail.rowVersion)
          .then((_) {}),
      successMessage: 'Task resumed.',
    );
  }

  Future<void> _addNote() async {
    final String? note = await _promptText(
      context,
      title: 'Add internal note',
      hintText: 'What did you find or do?',
      labelText: 'Note',
      mustEnter: true,
      maxLines: 4,
    );
    if (note == null) return;
    await _run(
      () => ref
          .read(apiClientProvider)
          .addWorkNote(widget.reportId, note)
          .then((_) {}),
      successMessage: 'Note saved.',
    );
  }

  Future<void> _logTime() async {
    final String? value = await _promptText(
      context,
      title: 'Log time',
      hintText: 'Minutes spent on this task',
      labelText: 'Minutes',
      mustEnter: true,
      keyboardType: TextInputType.number,
      validator: (String? raw) {
        final int? minutes = int.tryParse((raw ?? '').trim());
        if (minutes == null || minutes < 1 || minutes > 1440) {
          return 'Enter a whole number from 1 to 1440.';
        }
        return null;
      },
    );
    if (value == null) return;
    final int minutes = int.parse(value.trim());
    await _run(
      () => ref
          .read(apiClientProvider)
          .logWorkTime(widget.reportId, minutes: minutes)
          .then((_) {}),
      successMessage: '$minutes minutes logged.',
    );
  }

  Future<void> _submit() async {
    if (_evidenceIds.isEmpty) {
      setState(() {
        _error = 'Upload a completion photo before sending the fix to the admin.';
        _notice = null;
      });
      return;
    }
    final String? note = await _promptText(
      context,
      title: 'Send fix to admin?',
      hintText: 'Optional summary of the work completed',
      labelText: 'Summary',
      mustEnter: false,
      maxLines: 3,
    );
    if (note == null) return;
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
      successMessage: 'Fix sent to the admin for approval.',
    );
  }

  Future<void> _pickCompletionPhoto() async {
    final ImageSource? source = await showModalBottomSheet<ImageSource>(
      context: context,
      builder: (BuildContext context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: const Text('Take a photo'),
              onTap: () => Navigator.of(context).pop(ImageSource.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Choose from gallery'),
              onTap: () => Navigator.of(context).pop(ImageSource.gallery),
            ),
          ],
        ),
      ),
    );
    if (source == null) return;

    final XFile? file = await _picker.pickImage(
      source: source,
      imageQuality: 85,
      maxWidth: 2400,
    );
    if (file == null) return;

    final Uint8List bytes = await file.readAsBytes();
    if (bytes.length > _maxPhotoBytes) {
      setState(() {
        _error = 'That photo is too large. Choose one under 10 MB.';
      });
      return;
    }

    await _run(() async {
      final MediaUpload upload = await ref.read(apiClientProvider).uploadCompletionImage(
            reportId: widget.reportId,
            bytes: bytes,
            filename: file.name,
            contentType: _contentType(file),
          );
      if (!_evidenceIds.contains(upload.id)) _evidenceIds.add(upload.id);
    }, successMessage: 'Completion photo added.');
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
            validator: validator ??
                (String? value) {
                  if (mustEnter && (value ?? '').trim().isEmpty) {
                    return 'Please enter a value.';
                  }
                  return null;
                },
          ),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              if (formKey.currentState?.validate() ?? false) {
                Navigator.of(context).pop(controller.text.trim());
              }
            },
            child: const Text('Save'),
          ),
        ],
      ),
    ).whenComplete(controller.dispose);
  }
}

class _WorkLogList extends ConsumerWidget {
  const _WorkLogList({required this.reportId});

  final String reportId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<List<WorkUpdateItem>> updates =
        ref.watch(workUpdatesProvider(reportId));
    return updates.when(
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
            'No notes or time logged yet.',
            style: Theme.of(context)
                .textTheme
                .bodySmall
                ?.copyWith(color: AppColors.muted),
          );
        }
        return Column(
          children: <Widget>[
            for (final WorkUpdateItem item in items) _WorkLogRow(item: item),
          ],
        );
      },
    );
  }
}

class _WorkLogRow extends StatelessWidget {
  const _WorkLogRow({required this.item});

  final WorkUpdateItem item;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final IconData icon = switch (item.type) {
      'Hold' => Icons.pause_circle_outline_rounded,
      'Resume' => Icons.play_circle_outline_rounded,
      'Time' => Icons.timer_outlined,
      _ => Icons.note_outlined,
    };
    final String title = switch (item.type) {
      'Hold' => 'Put on hold',
      'Resume' => 'Resumed',
      'Time' => '${item.minutesSpent ?? 0} minutes logged',
      _ => 'Note',
    };
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(icon, size: 18, color: AppColors.primary),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Text(title, style: theme.textTheme.labelLarge),
                    const Spacer(),
                    Text(
                      formatDateTime(item.createdAt),
                      style: theme.textTheme.bodySmall
                          ?.copyWith(color: AppColors.muted),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  item.description,
                  style: theme.textTheme.bodySmall
                      ?.copyWith(color: AppColors.muted, height: 1.4),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
