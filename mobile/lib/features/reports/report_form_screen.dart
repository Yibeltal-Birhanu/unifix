import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:uuid/uuid.dart';

import '../../core/api/api_exception.dart';
import '../../core/l10n/l10n.dart';
import '../../core/storage/report_draft.dart';
import '../../core/theme.dart';
import '../../core/utils/status_labels.dart';
import '../../models/duplicate_hint.dart';
import '../../models/facility.dart';
import '../../models/report.dart';
import '../../providers/auth_providers.dart';
import '../../providers/report_providers.dart';
import '../../widgets/common.dart';
import '../../widgets/guide.dart';

class _PickedPhoto {
  const _PickedPhoto({
    required this.bytes,
    required this.name,
    required this.contentType,
    this.path,
  });

  final Uint8List bytes;
  final String name;
  final String contentType;
  final String? path;
}

class ReportFormScreen extends ConsumerStatefulWidget {
  const ReportFormScreen({super.key, this.token});

  final String? token;

  @override
  ConsumerState<ReportFormScreen> createState() => _ReportFormScreenState();
}

class _ReportFormScreenState extends ConsumerState<ReportFormScreen> {
  static const int _maxPhotos = 5;
  static const int _maxPhotoBytes = 10 * 1024 * 1024;

  final _locationHeading = GlobalKey();
  final _detailsHeading = GlobalKey();
  final _photosHeading = GlobalKey();
  final _priorityHeading = GlobalKey();
  final _sendButton = GlobalKey();
  final _categoryLabel = GlobalKey();
  final _descriptionField = GlobalKey();

  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _titleController = TextEditingController();
  final TextEditingController _descriptionController = TextEditingController();
  final ImagePicker _picker = ImagePicker();
  final ReportDraftStore _drafts = const ReportDraftStore();

  late String _idempotencyKey;

  bool _loading = true;
  Object? _loadError;

  Facility? _facility;
  List<Category> _categories = const <Category>[];
  List<Building> _buildings = const <Building>[];
  List<LocationItem> _locations = const <LocationItem>[];
  bool _locationsLoading = false;
  Object? _locationsError;

  Category? _category;
  Building? _building;
  LocationItem? _location;
  String _priority = 'Normal';
  bool _priorityTouched = false;

  final List<_PickedPhoto> _photos = <_PickedPhoto>[];

  DuplicateHint? _duplicateHint;
  bool _checkingDuplicate = false;
  int _duplicateRequest = 0;
  bool _restoringDraft = false;

  bool _attemptedSubmit = false;
  bool _submitting = false;
  int _uploadedPhotos = 0;
  double _currentPhotoProgress = 0;
  ApiException? _submitError;

  bool get _isScanned => widget.token != null;

  @override
  void initState() {
    super.initState();
    _idempotencyKey = const Uuid().v4();
    _load();
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _loadError = null;
    });
    try {
      final api = ref.read(apiClientProvider);
      if (_isScanned) {
        final Facility facility = await api.facility(widget.token!);
        if (!mounted) return;
        setState(() {
          _facility = facility;
          _categories = facility.categories;
          _loading = false;
        });
      } else {
        final List<Category> categories = await api.categories();
        final List<Building> buildings = await api.buildings();
        if (!mounted) return;
        setState(() {
          _categories = categories;
          _buildings = buildings;
          _loading = false;
        });
      }
      await _restoreDraft();
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _loadError = error;
      });
    }
  }

  /// Restores text, selections, photos and the original idempotency key. A draft
  /// belonging to a different QR token is ignored so a stale room cannot leak in.
  Future<void> _restoreDraft() async {
    final ReportDraft? draft = await _drafts.read();
    if (draft == null || draft.token != widget.token || !mounted) return;

    setState(() {
      _restoringDraft = true;
      if (draft.idempotencyKey.isNotEmpty) {
        _idempotencyKey = draft.idempotencyKey;
      }
      _titleController.text = draft.title;
      _descriptionController.text = draft.description;
      _priority = draft.priority;
      _priorityTouched = draft.priorityTouched;
      _category = _categories
          .where((Category c) => c.id == draft.categoryId)
          .cast<Category?>()
          .firstOrNull;
    });

    final List<_PickedPhoto> restored = <_PickedPhoto>[];
    for (final String path in draft.photos) {
      final File file = File(path);
      if (!file.existsSync()) continue;
      final String name = file.path.split(Platform.pathSeparator).last;
      restored.add(
        _PickedPhoto(
          bytes: await file.readAsBytes(),
          name: name.replaceFirst(RegExp(r'^\d+_'), ''),
          contentType: _contentTypeFor(name),
          path: path,
        ),
      );
    }

    if (!_isScanned && draft.buildingId != null) {
      final Building? building = _buildings
          .where((Building b) => b.id == draft.buildingId)
          .cast<Building?>()
          .firstOrNull;
      if (building != null) {
        await _onBuildingChanged(building, restoring: true);
        if (mounted) {
          setState(() {
            _location = _locations
                .where((LocationItem l) => l.id == draft.locationId)
                .cast<LocationItem?>()
                .firstOrNull;
          });
        }
      }
    }

    if (!mounted) return;
    setState(() {
      _photos
        ..clear()
        ..addAll(restored);
      _restoringDraft = false;
    });
    _checkDuplicate();
    _showStringsMessage((AppStrings l10n) => l10n.draftRestored);
  }

  Future<void> _saveDraft() async {
    if (_restoringDraft) return;
    await _drafts.write(
      ReportDraft(
        idempotencyKey: _idempotencyKey,
        token: widget.token,
        title: _titleController.text,
        description: _descriptionController.text,
        categoryId: _category?.id,
        buildingId: _building?.id,
        locationId: _isScanned ? _facility?.locationId : _location?.id,
        priority: _priority,
        priorityTouched: _priorityTouched,
        photos: _photos
            .where((_PickedPhoto photo) => photo.path != null)
            .map((_PickedPhoto photo) => photo.path!)
            .toList(growable: false),
      ),
    );
  }

  Future<void> _checkDuplicate() async {
    final String? locationId = _isScanned
        ? _facility?.locationId
        : _location?.id;
    final String? categoryId = _category?.id;
    final int request = ++_duplicateRequest;
    if (locationId == null || categoryId == null) {
      if (mounted) setState(() => _duplicateHint = null);
      return;
    }
    if (mounted) setState(() => _checkingDuplicate = true);
    try {
      final DuplicateHint hint = await ref
          .read(apiClientProvider)
          .duplicateHint(locationId: locationId, categoryId: categoryId);
      if (!mounted || request != _duplicateRequest) return;
      setState(() {
        _duplicateHint = hint;
        _checkingDuplicate = false;
      });
    } catch (_) {
      if (mounted && request == _duplicateRequest) {
        setState(() => _checkingDuplicate = false);
      }
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  void _showStringsMessage(String Function(AppStrings l10n) message) {
    if (!mounted) return;
    _showMessage(message(ref.read(stringsProvider)));
  }

  Future<void> _onBuildingChanged(
    Building? building, {
    bool restoring = false,
  }) async {
    if (building == null) return;
    setState(() {
      _building = building;
      _location = null;
      _locations = const <LocationItem>[];
      _locationsError = null;
      _locationsLoading = true;
    });
    try {
      final List<LocationItem> locations = await ref
          .read(apiClientProvider)
          .locations(buildingId: building.id);
      if (!mounted) return;
      setState(() {
        _locations = locations;
        _locationsLoading = false;
      });
      if (!restoring) await _saveDraft();
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _locationsLoading = false;
        _locationsError = error;
      });
    }
  }

  Future<void> _retryLocations() async {
    final Building? building = _building;
    if (building == null) return;
    await _onBuildingChanged(building);
  }

  void _selectCategory(Category category) {
    setState(() {
      _category = category;
      if (!_priorityTouched) {
        _priority = priorityOrder.contains(category.defaultPriority)
            ? category.defaultPriority
            : 'Normal';
      }
    });
    _saveDraft();
    _checkDuplicate();
  }

  Future<void> _addPhoto() async {
    if (_photos.length >= _maxPhotos) {
      _showStringsMessage((AppStrings l10n) => l10n.maxPhotosMsg(_maxPhotos));
      return;
    }
    final AppStrings l10n = ref.read(stringsProvider);
    final ImageSource? source = await showModalBottomSheet<ImageSource>(
      context: context,
      builder: (BuildContext sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Container(
                  width: 36,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 12),
                  decoration: BoxDecoration(
                    color: sheetContext.ds.borderStrong,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                ListTile(
                  leading: const Icon(Icons.photo_camera_outlined),
                  title: Text(l10n.takePhoto),
                  onTap: () =>
                      Navigator.of(sheetContext).pop(ImageSource.camera),
                ),
                ListTile(
                  leading: const Icon(Icons.photo_library_outlined),
                  title: Text(l10n.chooseFromGallery),
                  onTap: () =>
                      Navigator.of(sheetContext).pop(ImageSource.gallery),
                ),
              ],
            ),
          ),
        );
      },
    );
    if (source == null || !mounted) return;
    await _pickPhoto(source);
  }

  Future<void> _pickPhoto(ImageSource source) async {
    try {
      final XFile? file = await _picker.pickImage(
        source: source,
        maxWidth: 1600,
        imageQuality: 85,
      );
      if (file == null) return;
      final Uint8List bytes = await file.readAsBytes();
      if (bytes.lengthInBytes > _maxPhotoBytes) {
        _showStringsMessage((AppStrings l10n) => l10n.photoTooLarge10Mb);
        return;
      }
      if (!mounted) return;
      if (_photos.length >= _maxPhotos) {
        _showStringsMessage((AppStrings l10n) => l10n.maxPhotosMsg(_maxPhotos));
        return;
      }
      final String name = file.name.isEmpty ? 'photo.jpg' : file.name;
      final String path = await _drafts.savePhoto(bytes, name);
      if (!mounted) return;
      setState(() {
        _photos.add(
          _PickedPhoto(
            bytes: bytes,
            name: name,
            contentType: _contentTypeFor(name),
            path: path,
          ),
        );
      });
      _saveDraft();
    } catch (_) {
      _showStringsMessage((AppStrings l10n) => l10n.couldNotAddPhoto);
    }
  }

  String _contentTypeFor(String name) {
    final String lower = name.toLowerCase();
    if (lower.endsWith('.png')) return 'image/png';
    if (lower.endsWith('.webp')) return 'image/webp';
    return 'image/jpeg';
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    if (_submitting) return;

    setState(() => _attemptedSubmit = true);
    final bool formValid = _formKey.currentState?.validate() ?? false;
    final bool categoryValid = _category != null;
    final bool locationValid = _isScanned
        ? _facility != null
        : _location != null;
    if (!formValid || !categoryValid || !locationValid) {
      final target = !locationValid
          ? _locationHeading
          : _titleController.text.trim().length < 5
          ? _detailsHeading
          : !categoryValid
          ? _categoryLabel
          : _descriptionField;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final anchor = target.currentContext;
        if (anchor != null) Scrollable.ensureVisible(anchor, alignment: 0.15);
      });
      return;
    }

    setState(() {
      _submitting = true;
      _submitError = null;
      _uploadedPhotos = 0;
      _currentPhotoProgress = 0;
    });

    final api = ref.read(apiClientProvider);
    final String locationId = _isScanned
        ? _facility!.locationId
        : _location!.id;

    CreatedReport created;
    try {
      created = await api.createReport(
        title: _titleController.text,
        categoryId: _category!.id,
        locationId: locationId,
        description: _descriptionController.text,
        priority: _priority,
        idempotencyKey: _idempotencyKey,
        qrToken: widget.token,
      );
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _submitError = _friendlySubmitError(error);
      });
      return;
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _submitError = ApiException(
          message: ref.read(stringsProvider).reportSubmitFailed,
        );
      });
      return;
    }

    bool photosFailed = false;
    for (int i = 0; i < _photos.length; i++) {
      final _PickedPhoto photo = _photos[i];
      try {
        await api.uploadReportImage(
          reportId: created.id,
          bytes: photo.bytes,
          filename: photo.name,
          contentType: photo.contentType,
          onProgress: (int sent, int total) {
            if (!mounted || total <= 0) return;
            setState(() => _currentPhotoProgress = sent / total);
          },
        );
        if (!mounted) return;
        setState(() {
          _uploadedPhotos = i + 1;
          _currentPhotoProgress = 0;
        });
      } on ApiException catch (error) {
        photosFailed = true;
        if (mounted) {
          setState(() => _submitError = _friendlySubmitError(error));
        }
        break;
      } catch (_) {
        photosFailed = true;
        break;
      }
    }

    for (final _PickedPhoto photo in _photos) {
      if (photo.path != null) await _drafts.removePhoto(photo.path!);
    }
    await _drafts.clear();

    if (!mounted) return;
    ref.invalidate(homeSummaryProvider);
    ref.invalidate(reportsProvider);
    await _showSuccessSheet(created, photosFailed: photosFailed);
  }

  ApiException _friendlySubmitError(ApiException error) {
    final AppStrings l10n = ref.read(stringsProvider);
    if (error.isTimeout) {
      return ApiException(message: l10n.requestTimedOut, code: error.code);
    }
    if (error.isNetwork) {
      return ApiException(
        message: l10n.reportOfflineKeepDetails,
        isNetwork: true,
      );
    }
    if (error.code == 'location_mismatch') {
      return ApiException(
        message: l10n.locationMismatchMsg,
        statusCode: error.statusCode,
        code: error.code,
      );
    }
    if (error.code == 'duplicate_idempotency_key') {
      return ApiException(
        message: l10n.duplicateIdempotencyMsg,
        statusCode: error.statusCode,
        code: error.code,
      );
    }
    if (error.statusCode == 429) {
      return ApiException(message: l10n.rateLimitReportMsg, statusCode: 429);
    }
    return ApiException(
      message: l10n.apiMessage(error, fallback: l10n.reportSubmitFailed),
      statusCode: error.statusCode,
      code: error.code,
    );
  }

  Future<void> _showSuccessSheet(
    CreatedReport report, {
    required bool photosFailed,
  }) {
    final DsTokens ds = context.ds;
    final AppStrings l10n = ref.read(stringsProvider);
    return showModalBottomSheet<void>(
      context: context,
      isDismissible: false,
      enableDrag: false,
      builder: (BuildContext sheetContext) {
        return PopScope(
          canPop: false,
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 28, 24, 24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Center(
                    child: Container(
                      width: 68,
                      height: 68,
                      decoration: BoxDecoration(
                        color: ds.successSoft,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: ds.success.withValues(alpha: 0.3),
                        ),
                      ),
                      child: Icon(
                        Icons.check_rounded,
                        color: ds.success,
                        size: 36,
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Text(
                    l10n.reportSubmittedTitle,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    l10n.reportSubmittedSubtitle,
                    textAlign: TextAlign.center,
                    style: Theme.of(
                      context,
                    ).textTheme.bodySmall?.copyWith(color: ds.textSecondary),
                  ),
                  const SizedBox(height: 20),
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: ds.surfaceSunken,
                      borderRadius: BorderRadius.circular(ds.radiusMd),
                      border: Border.all(color: ds.borderDefault),
                    ),
                    child: Column(
                      children: <Widget>[
                        Text(
                          l10n.referenceNumberLabel,
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(color: ds.textSecondary),
                        ),
                        const SizedBox(height: 6),
                        SelectableText(
                          report.referenceNumber,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                            color: ds.accentText,
                            letterSpacing: 0.6,
                            fontFeatures: const <FontFeature>[
                              FontFeature.tabularFigures(),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (photosFailed) ...<Widget>[
                    const SizedBox(height: 14),
                    InlineMessage(
                      message: l10n.partialPhotoUploadWarning,
                      icon: Icons.image_not_supported_outlined,
                      tone: InlineTone.warning,
                    ),
                  ],
                  const SizedBox(height: 22),
                  FilledButton(
                    onPressed: () {
                      Navigator.of(sheetContext).pop();
                      context.go('/reports/${report.id}');
                    },
                    child: Text(l10n.trackThisReport),
                  ),
                  const SizedBox(height: 6),
                  TextButton(
                    onPressed: () {
                      Navigator.of(sheetContext).pop();
                      context.go('/home');
                    },
                    child: Text(l10n.backToHome),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final AppStrings l10n = ref.watch(stringsProvider);
    return PopScope(
      canPop: !_submitting,
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(
            tooltip: l10n.back,
            icon: const Icon(Icons.arrow_back_rounded),
            onPressed: _submitting
                ? null
                : () {
                    if (context.canPop()) {
                      context.pop();
                    } else {
                      context.go('/home');
                    }
                  },
          ),
          title: Text(l10n.reportProblemTitle),
          actions: [
            if (!_loading && _loadError == null && !_submitting)
              IconButton(
                tooltip: l10n.reportGuide,
                icon: const Icon(Icons.help_outline_rounded),
                onPressed: () => showGuide(context, [
                  (
                    target: _locationHeading,
                    title: l10n.locationLabel,
                    note: _isScanned
                        ? l10n.lockedFromQrMsg
                        : l10n.homeManualSubtitle,
                  ),
                  (
                    target: _detailsHeading,
                    title: l10n.problemDetailsTitle,
                    note: l10n.detailsGuide,
                  ),
                  (
                    target: _photosHeading,
                    title: l10n.photosLabel,
                    note: l10n.photosOptionalHelp(_maxPhotos),
                  ),
                  (
                    target: _priorityHeading,
                    title: l10n.priorityTitle,
                    note: l10n.priorityRaiseHint,
                  ),
                  (
                    target: _sendButton,
                    title: l10n.submitReport,
                    note: l10n.submitGuide,
                  ),
                ], l10n),
              ),
          ],
        ),
        body: _loading
            ? const _FormSkeleton()
            : _loadError != null
            ? ApiErrorView(error: _loadError!, onRetry: _load)
            : _buildForm(context, l10n),
      ),
    );
  }

  Widget _buildForm(BuildContext context, AppStrings l10n) {
    final ThemeData theme = Theme.of(context);
    final DsTokens ds = context.ds;
    final double totalUploadProgress = _photos.isEmpty
        ? 0
        : (_uploadedPhotos + _currentPhotoProgress) / _photos.length;

    return Form(
      key: _formKey,
      child: SingleChildScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 32),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            SectionCard(
              step: 1,
              headingKey: _locationHeading,
              title: l10n.locationLabel,
              child: _isScanned
                  ? _scannedLocation(context, l10n)
                  : _manualLocation(context, l10n),
            ),
            const SizedBox(height: 12),
            SectionCard(
              step: 2,
              headingKey: _detailsHeading,
              title: l10n.problemDetailsTitle,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  TextFormField(
                    controller: _titleController,
                    maxLength: 160,
                    textInputAction: TextInputAction.next,
                    textCapitalization: TextCapitalization.sentences,
                    enabled: !_submitting,
                    onChanged: (_) => _saveDraft(),
                    decoration: InputDecoration(
                      labelText: l10n.titleFieldLabel,
                      hintText: l10n.titleFieldHint,
                    ),
                    validator: (String? value) {
                      final String title = (value ?? '').trim();
                      if (title.length < 5) {
                        return l10n.titleMinChars;
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 14),
                  Text(
                    l10n.categoryLabel,
                    key: _categoryLabel,
                    style: theme.textTheme.labelMedium,
                  ),
                  const SizedBox(height: 8),
                  if (_categories.isEmpty)
                    InlineMessage(
                      message: l10n.noCategoriesAvailable,
                      icon: Icons.info_outline_rounded,
                      tone: InlineTone.warning,
                    )
                  else
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: <Widget>[
                        for (final Category category in _categories)
                          _SelectablePill(
                            label: l10n.categoryNameFor(category.name),
                            selected: _category?.id == category.id,
                            enabled: !_submitting,
                            onTap: () => _selectCategory(category),
                          ),
                      ],
                    ),
                  if (_attemptedSubmit && _category == null) ...<Widget>[
                    const SizedBox(height: 8),
                    Text(
                      l10n.chooseCategory,
                      style: TextStyle(color: ds.danger, fontSize: 12.5),
                    ),
                  ],
                  if (_checkingDuplicate) ...<Widget>[
                    const SizedBox(height: 12),
                    const LinearProgressIndicator(minHeight: 3),
                  ],
                  if (_duplicateHint?.hasOpenReport == true) ...<Widget>[
                    const SizedBox(height: 12),
                    InlineMessage(
                      message: _duplicateHint!.openCount == 1
                          ? l10n.duplicateHintOne(
                              _duplicateHint!.latestReferenceNumber ??
                                  l10n.seeMyReportsFallback,
                            )
                          : l10n.duplicateHintMany(_duplicateHint!.openCount),
                      icon: Icons.info_outline_rounded,
                      tone: InlineTone.warning,
                    ),
                  ],
                  const SizedBox(height: 18),
                  TextFormField(
                    key: _descriptionField,
                    controller: _descriptionController,
                    minLines: 4,
                    maxLines: 7,
                    maxLength: 4000,
                    textCapitalization: TextCapitalization.sentences,
                    enabled: !_submitting,
                    onChanged: (_) => _saveDraft(),
                    decoration: InputDecoration(
                      labelText: l10n.descriptionLabel,
                      hintText: l10n.descriptionHint,
                      alignLabelWithHint: true,
                    ),
                    validator: (String? value) {
                      final String description = (value ?? '').trim();
                      if (description.length < 10) {
                        return l10n.descriptionMinChars;
                      }
                      return null;
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            SectionCard(
              step: 3,
              headingKey: _photosHeading,
              title: l10n.photosLabel,
              trailing: Text(
                '${_photos.length}/$_maxPhotos',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: ds.textSecondary,
                  fontFeatures: const <FontFeature>[
                    FontFeature.tabularFigures(),
                  ],
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    l10n.photosOptionalHelp(_maxPhotos),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: ds.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: <Widget>[
                      for (int i = 0; i < _photos.length; i++)
                        _PhotoThumb(
                          photo: _photos[i],
                          index: i,
                          enabled: !_submitting,
                          onRemove: () {
                            final String? path = _photos[i].path;
                            if (path != null) _drafts.removePhoto(path);
                            setState(() => _photos.removeAt(i));
                            _saveDraft();
                          },
                        ),
                      if (_photos.length < _maxPhotos)
                        _AddPhotoTile(
                          enabled: !_submitting,
                          onTap: _addPhoto,
                          count: _photos.length,
                          max: _maxPhotos,
                        ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            SectionCard(
              step: 4,
              headingKey: _priorityHeading,
              title: l10n.priorityTitle,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: <Widget>[
                      for (final String priority in priorityOrder)
                        _SelectablePill(
                          label: l10n.priorityLabel(priority),
                          selected: _priority == priority,
                          enabled: !_submitting,
                          onTap: () {
                            setState(() {
                              _priority = priority;
                              _priorityTouched = true;
                            });
                            _saveDraft();
                          },
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: ds.surfaceSunken,
                      borderRadius: BorderRadius.circular(ds.radiusMd),
                      border: Border.all(color: ds.borderDefault),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Row(
                          children: <Widget>[
                            Icon(
                              Icons.schedule_rounded,
                              size: 16,
                              color: ds.textPrimary,
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                l10n.priorityDescription(_priority),
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: ds.textPrimary,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          _category != null && !_priorityTouched
                              ? l10n.priorityDefaultForCategory(l10n.categoryNameFor(_category!.name))
                              : l10n.priorityRaiseHint,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: ds.textSecondary,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            if (_submitError != null) ...<Widget>[
              const SizedBox(height: 16),
              InlineMessage(
                message: _submitError!.message,
                icon: _submitError!.isNetwork
                    ? Icons.wifi_off_rounded
                    : Icons.error_outline_rounded,
                tone: InlineTone.error,
              ),
            ],
            if (_submitting) ...<Widget>[
              const SizedBox(height: 16),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        _photos.isEmpty || _uploadedPhotos == 0
                            ? l10n.submittingReport
                            : l10n.uploadingPhotoProgress(
                                _uploadedPhotos + 1,
                                _photos.length,
                              ),
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: ds.textPrimary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 10),
                      LinearProgressIndicator(
                        value: _photos.isEmpty
                            ? null
                            : totalUploadProgress.clamp(0.0, 1.0),
                        minHeight: 6,
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ],
                  ),
                ),
              ),
            ],
            const SizedBox(height: 20),
            DsPressable(
              key: _sendButton,
              onTap: _submitting ? null : _submit,
              child: SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: _submitting ? null : _submit,
                  icon: _submitting
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.send_rounded, size: 20),
                  label: Text(
                    _submitting ? l10n.submittingShort : l10n.submitReport,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _scannedLocation(BuildContext context, AppStrings l10n) {
    final DsTokens ds = context.ds;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: ds.accentSoft,
        borderRadius: BorderRadius.circular(ds.radiusMd),
        border: Border.all(color: ds.accentBorder),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: ds.surfaceCard,
              borderRadius: BorderRadius.circular(ds.radiusMd),
              border: Border.all(color: ds.accentBorder),
            ),
            child: Icon(Icons.place_outlined, color: ds.accentText, size: 21),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  _facility?.buildingAndRoom ?? l10n.scannedLocation,
                  style: Theme.of(
                    context,
                  ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 3),
                Row(
                  children: <Widget>[
                    Icon(
                      Icons.lock_outline_rounded,
                      size: 13,
                      color: ds.accentText,
                    ),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        l10n.lockedFromQrMsg,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: ds.textSecondary,
                          fontSize: 13,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _manualLocation(BuildContext context, AppStrings l10n) {
    final DsTokens ds = context.ds;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          l10n.chooseProblemLocation,
          style: Theme.of(
            context,
          ).textTheme.bodySmall?.copyWith(color: ds.textSecondary),
        ),
        const SizedBox(height: 12),
        DropdownButtonFormField<Building>(
          initialValue: _building,
          isExpanded: true,
          decoration: InputDecoration(
            labelText: l10n.buildingLabel,
            prefixIcon: const Icon(Icons.business_outlined),
          ),
          hint: Text(l10n.selectBuildingHint),
          items: <DropdownMenuItem<Building>>[
            for (final Building building in _buildings)
              DropdownMenuItem<Building>(
                value: building,
                child: Text(building.name, overflow: TextOverflow.ellipsis),
              ),
          ],
          onChanged: _submitting ? null : _onBuildingChanged,
        ),
        const SizedBox(height: 12),
        DropdownButtonFormField<LocationItem>(
          key: ValueKey<String>('room-${_building?.id ?? 'none'}'),
          initialValue: _location,
          isExpanded: true,
          decoration: InputDecoration(
            labelText: l10n.roomLabel,
            prefixIcon: const Icon(Icons.meeting_room_outlined),
          ),
          hint: Text(
            _building == null ? l10n.selectBuildingFirst : l10n.selectRoomHint,
          ),
          items: <DropdownMenuItem<LocationItem>>[
            for (final LocationItem location in _locations)
              DropdownMenuItem<LocationItem>(
                value: location,
                child: Text(
                  location.code.isEmpty
                      ? location.name
                      : '${location.name} (${location.code})',
                  overflow: TextOverflow.ellipsis,
                ),
              ),
          ],
          onChanged: _submitting || _locationsLoading
              ? null
              : (LocationItem? value) {
                  setState(() => _location = value);
                  _saveDraft();
                  _checkDuplicate();
                },
        ),
        if (_locationsLoading) ...<Widget>[
          const SizedBox(height: 10),
          const LinearProgressIndicator(minHeight: 3),
        ],
        if (_locationsError != null) ...<Widget>[
          const SizedBox(height: 10),
          ApiErrorView(
            error: _locationsError!,
            compact: true,
            onRetry: _retryLocations,
          ),
        ],
        if (!_locationsLoading &&
            _locationsError == null &&
            _building != null &&
            _locations.isEmpty) ...<Widget>[
          const SizedBox(height: 8),
          Text(
            l10n.noRoomsInBuilding,
            style: Theme.of(
              context,
            ).textTheme.bodySmall?.copyWith(color: ds.textSecondary),
          ),
        ],
        if (_attemptedSubmit && _location == null) ...<Widget>[
          const SizedBox(height: 8),
          Text(
            l10n.chooseRoom,
            style: TextStyle(color: ds.danger, fontSize: 12.5),
          ),
        ],
      ],
    );
  }
}

class _SelectablePill extends StatelessWidget {
  const _SelectablePill({
    required this.label,
    required this.selected,
    required this.enabled,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final DsTokens ds = context.ds;
    final bool disableAnimations = MediaQuery.of(context).disableAnimations;

    return Semantics(
      button: true,
      selected: selected,
      enabled: enabled,
      label: label,
      child: InkWell(
        borderRadius: BorderRadius.circular(ds.radiusMd),
        onTap: enabled ? onTap : null,
        child: AnimatedContainer(
          duration: disableAnimations ? Duration.zero : ds.durationFast,
          curve: ds.curveStandard,
          constraints: const BoxConstraints(minHeight: 42),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: selected ? ds.accentSoft : ds.surfaceCard,
            borderRadius: BorderRadius.circular(ds.radiusMd),
            border: Border.all(
              color: selected ? ds.accentText : ds.borderDefault,
              width: selected ? 1.5 : 1,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              if (selected) ...<Widget>[
                Icon(Icons.check_rounded, size: 16, color: ds.accentText),
                const SizedBox(width: 6),
              ],
              Text(
                label,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  color: selected ? ds.accentText : ds.textPrimary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PhotoThumb extends ConsumerWidget {
  const _PhotoThumb({
    required this.photo,
    required this.index,
    required this.enabled,
    required this.onRemove,
  });

  final _PickedPhoto photo;
  final int index;
  final bool enabled;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings l10n = ref.watch(stringsProvider);
    final DsTokens ds = context.ds;
    return Stack(
      children: <Widget>[
        Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(ds.radiusMd),
            border: Border.all(color: ds.borderDefault),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(ds.radiusMd - 1),
            child: Image.memory(
              photo.bytes,
              width: 92,
              height: 92,
              fit: BoxFit.cover,
            ),
          ),
        ),
        if (enabled)
          Positioned(
            top: 4,
            right: 4,
            child: Semantics(
              button: true,
              label: l10n.removePhotoA11y(index + 1),
              child: Material(
                color: Colors.black.withValues(alpha: 0.65),
                shape: const CircleBorder(),
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: onRemove,
                  child: const Padding(
                    padding: EdgeInsets.all(6),
                    child: Icon(
                      Icons.close_rounded,
                      size: 15,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
            ),
          ),
        Positioned(
          left: 6,
          bottom: 6,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.60),
              borderRadius: BorderRadius.circular(4),
            ),
            child: Text(
              '${index + 1}',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 11,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _AddPhotoTile extends ConsumerWidget {
  const _AddPhotoTile({
    required this.enabled,
    required this.onTap,
    required this.count,
    required this.max,
  });

  final bool enabled;
  final VoidCallback onTap;
  final int count;
  final int max;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings l10n = ref.watch(stringsProvider);
    final DsTokens ds = context.ds;
    return Semantics(
      button: true,
      label: l10n.addPhotoA11y(count, max),
      child: InkWell(
        onTap: enabled ? onTap : null,
        borderRadius: BorderRadius.circular(ds.radiusMd),
        child: Container(
          width: 92,
          height: 92,
          decoration: BoxDecoration(
            color: ds.surfaceSunken,
            borderRadius: BorderRadius.circular(ds.radiusMd),
            border: Border.all(color: ds.borderDefault),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              Icon(
                Icons.add_a_photo_outlined,
                size: 22,
                color: enabled ? ds.accentText : ds.textTertiary,
              ),
              const SizedBox(height: 5),
              Text(
                l10n.countOfMax(count, max),
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: ds.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FormSkeleton extends StatelessWidget {
  const _FormSkeleton();

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: <Widget>[
        for (int i = 0; i < 3; i++) ...<Widget>[
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: const <Widget>[
                  SkeletonBox(width: 100, height: 15),
                  SizedBox(height: 14),
                  SkeletonBox(width: double.infinity, height: 48, radius: 10),
                  SizedBox(height: 12),
                  SkeletonBox(width: double.infinity, height: 48, radius: 10),
                ],
              ),
            ),
          ),
          if (i != 2) const SizedBox(height: 12),
        ],
      ],
    );
  }
}
