import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../core/api/api_exception.dart';
import '../../core/l10n/l10n.dart';
import '../../core/theme.dart';
import '../../providers/auth_providers.dart';
import '../../widgets/common.dart';

class ScanScreen extends ConsumerStatefulWidget {
  const ScanScreen({super.key});

  @override
  ConsumerState<ScanScreen> createState() => _ScanScreenState();
}

class _ScanScreenState extends ConsumerState<ScanScreen> {
  MobileScannerController? _controller;
  final TextEditingController _webCodeController = TextEditingController();

  bool _busy = false;
  bool _permissionDenied = false;
  String? _errorTitle;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    if (!kIsWeb) {
      _controller = MobileScannerController(
        autoStart: true,
        detectionSpeed: DetectionSpeed.noDuplicates,
        formats: const <BarcodeFormat>[BarcodeFormat.qrCode],
      );
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    _webCodeController.dispose();
    super.dispose();
  }

  String _extractToken(String raw) {
    final String value = raw.trim();
    if (value.isEmpty) return '';
    final Uri? uri = Uri.tryParse(value);
    if (uri != null && uri.hasScheme && uri.pathSegments.isNotEmpty) {
      final int index = uri.pathSegments.indexOf('f');
      if (index >= 0 && index + 1 < uri.pathSegments.length) {
        return uri.pathSegments[index + 1];
      }
    }
    return value;
  }

  Future<void> _lookup(String rawCode) async {
    if (_busy) return;
    final String token = _extractToken(rawCode);
    if (token.isEmpty) return;

    setState(() {
      _busy = true;
      _errorTitle = null;
      _errorMessage = null;
      _permissionDenied = false;
    });

    if (!kIsWeb) {
      try {
        await _controller?.stop();
      } catch (_) {
        // The camera may already be stopped.
      }
    }

    try {
      await ref.read(apiClientProvider).facility(token);
      if (!mounted) return;
      await context.push('/facilities/${Uri.encodeComponent(token)}');
      if (!mounted) return;
      if (kIsWeb) {
        setState(() => _busy = false);
      } else {
        await _resumeScanner();
      }
    } on ApiException catch (error) {
      if (!mounted) return;
      _setLookupError(error);
    } catch (_) {
      if (!mounted) return;
      final AppStrings l10n = ref.read(stringsProvider);
      setState(() {
        _busy = false;
        _errorTitle = l10n.scanCouldNotCheckCode;
        _errorMessage = l10n.somethingWrongTryAgain;
      });
    }
  }

  void _setLookupError(ApiException error) {
    final AppStrings l10n = ref.read(stringsProvider);
    String title;
    String message;
    if (error.isTimeout) {
      title = l10n.scanCouldNotCheckCode;
      message = l10n.requestTimedOut;
    } else if (error.isNetwork) {
      title = l10n.offlineTitle;
      message = l10n.scanOfflineMsg;
    } else if (error.isRateLimited) {
      title = l10n.tooManyAttemptsTitle;
      message = l10n.scanRateLimitedMsg;
    } else if (error.isQrRevoked) {
      title = l10n.codeReplacedTitle;
      message = l10n.codeReplacedMsg;
    } else if (error.isQrNotFound) {
      title = l10n.codeNotRecognisedTitle;
      message = l10n.scanCodeNotFoundMsg;
    } else if (error.isFacilityInactive) {
      title = l10n.roomNotAvailableTitle;
      message = l10n.roomNotAvailableScanMsg;
    } else {
      title = l10n.scanCouldNotCheckCode;
      message = l10n.apiMessage(error);
    }
    setState(() {
      _busy = false;
      _errorTitle = title;
      _errorMessage = message;
    });
  }

  Future<void> _resumeScanner() async {
    if (!mounted) return;
    setState(() {
      _busy = false;
      _errorTitle = null;
      _errorMessage = null;
      _permissionDenied = false;
    });
    try {
      await _controller?.start();
    } on MobileScannerException catch (error) {
      if (!mounted) return;
      setState(() {
        _permissionDenied =
            error.errorCode == MobileScannerErrorCode.permissionDenied;
      });
    } catch (_) {
      // The error builder renders camera failures.
    }
  }

  Future<void> _openManualEntry() async {
    final String? code = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (BuildContext context) => const _ManualCodeSheet(),
    );
    if (!mounted || code == null || code.trim().isEmpty) return;
    await _lookup(code);
  }

  Future<void> _toggleTorch() async {
    try {
      await _controller?.toggleTorch();
    } catch (_) {
      if (!mounted) return;
      final AppStrings l10n = ref.read(stringsProvider);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(l10n.torchUnavailable)));
    }
  }

  void _onDetect(BarcodeCapture capture) {
    if (_busy) return;
    for (final Barcode barcode in capture.barcodes) {
      final String? raw = barcode.rawValue;
      if (raw != null && raw.trim().isNotEmpty) {
        _lookup(raw);
        return;
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppStrings l10n = ref.watch(stringsProvider);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.scanTitle)),
      body: kIsWeb ? _buildWebBody(context) : _buildMobileBody(context),
    );
  }

  Widget _buildWebBody(BuildContext context) {
    final DsTokens ds = context.ds;
    final ThemeData theme = Theme.of(context);
    final AppStrings l10n = ref.watch(stringsProvider);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Container(
                    width: 72,
                    height: 72,
                    decoration: BoxDecoration(
                      color: ds.accentSoft,
                      borderRadius: BorderRadius.circular(ds.radiusXl),
                      border: Border.all(color: ds.accentBorder),
                    ),
                    child: Icon(
                      Icons.qr_code_2_rounded,
                      size: 38,
                      color: ds.accentText,
                    ),
                  ),
                  const SizedBox(height: 20),
                  Text(
                    l10n.enterFacilityCodeTitle,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.titleLarge,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    l10n.webScanFallbackDesc,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: ds.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 22),
                  if (_errorMessage != null) ...<Widget>[
                    InlineMessage(
                      message: '$_errorTitle. $_errorMessage',
                      icon: Icons.error_outline_rounded,
                      tone: InlineTone.error,
                    ),
                    const SizedBox(height: 16),
                  ],
                  TextField(
                    controller: _webCodeController,
                    enabled: !_busy,
                    textCapitalization: TextCapitalization.characters,
                    textInputAction: TextInputAction.done,
                    decoration: InputDecoration(
                      labelText: l10n.facilityCodeLabel,
                      hintText: l10n.facilityCodeHint,
                      prefixIcon: const Icon(Icons.tag_rounded),
                    ),
                    onSubmitted: (String value) {
                      if (value.trim().isNotEmpty) _lookup(value);
                    },
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: _busy
                          ? null
                          : () {
                              final String value = _webCodeController.text
                                  .trim();
                              if (value.isEmpty) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(l10n.enterCodeFromLabel),
                                  ),
                                );
                                return;
                              }
                              _lookup(value);
                            },
                      child: _busy
                          ? const SizedBox(
                              width: 22,
                              height: 22,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.4,
                                color: Colors.white,
                              ),
                            )
                          : Text(l10n.findFacility),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildMobileBody(BuildContext context) {
    final DsTokens ds = context.ds;
    final AppStrings l10n = ref.watch(stringsProvider);
    final bool showCamera = _errorTitle == null && !_permissionDenied;

    return Column(
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
          child: Text(
            l10n.homeScanSubtitle,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: ds.textSecondary, height: 1.45),
          ),
        ),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(ds.radius2xl),
              child: ColoredBox(
                color: const Color(0xFF091514),
                child: Stack(
                  fit: StackFit.expand,
                  children: <Widget>[
                    if (_permissionDenied)
                      _PermissionPanel(
                        onRetry: _resumeScanner,
                        onManual: _openManualEntry,
                      )
                    else if (_errorTitle != null)
                      _ScanErrorPanel(
                        title: _errorTitle!,
                        message: _errorMessage ?? '',
                        onRetry: _resumeScanner,
                        onManual: _openManualEntry,
                      )
                    else
                      MobileScanner(
                        controller: _controller,
                        onDetect: _onDetect,
                        errorBuilder:
                            (
                              BuildContext context,
                              MobileScannerException error,
                            ) {
                              if (error.errorCode ==
                                  MobileScannerErrorCode.permissionDenied) {
                                return _PermissionPanel(
                                  onRetry: _resumeScanner,
                                  onManual: _openManualEntry,
                                );
                              }
                              return _ScanErrorPanel(
                                title: l10n.cameraUnavailableTitle,
                                message: l10n.cameraUnavailableMsg,
                                onRetry: _resumeScanner,
                                onManual: _openManualEntry,
                              );
                            },
                      ),
                    if (showCamera) ...<Widget>[
                      IgnorePointer(
                        child: Center(
                          child: SizedBox(
                            width: 236,
                            height: 236,
                            child: CustomPaint(
                              painter: _ReticlePainter(
                                color: const Color(0xFF2DD4BF),
                              ),
                            ),
                          ),
                        ),
                      ),
                      Positioned(
                        left: 16,
                        right: 16,
                        bottom: 18,
                        child: Center(
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.6),
                              borderRadius: BorderRadius.circular(
                                ds.radiusFull,
                              ),
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.14),
                              ),
                            ),
                            child: Text(
                              l10n.alignQrFrame,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 13.5,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                        ),
                      ),
                      if (_controller != null)
                        Positioned(
                          top: 12,
                          right: 12,
                          child: ValueListenableBuilder<MobileScannerState>(
                            valueListenable: _controller!,
                            builder:
                                (
                                  BuildContext context,
                                  MobileScannerState state,
                                  Widget? child,
                                ) {
                                  final bool on =
                                      state.torchState == TorchState.on;
                                  return Material(
                                    color: on
                                        ? ds.actionPrimary
                                        : Colors.black.withValues(alpha: 0.55),
                                    shape: const CircleBorder(),
                                    child: IconButton(
                                      tooltip: on
                                          ? l10n.turnTorchOff
                                          : l10n.turnTorchOn,
                                      onPressed: _toggleTorch,
                                      icon: Icon(
                                        on
                                            ? Icons.flashlight_on_rounded
                                            : Icons.flashlight_off_rounded,
                                        color: Colors.white,
                                      ),
                                    ),
                                  );
                                },
                          ),
                        ),
                    ],
                    if (_busy)
                      ColoredBox(
                        color: Colors.black.withValues(alpha: 0.65),
                        child: Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              const CircularProgressIndicator(
                                color: Colors.white,
                              ),
                              const SizedBox(height: 14),
                              Text(
                                l10n.checkingCode,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Text(
                    l10n.scanManualPrompt,
                    textAlign: TextAlign.center,
                    style: Theme.of(
                      context,
                    ).textTheme.bodySmall?.copyWith(color: ds.textSecondary),
                  ),
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    onPressed: _busy ? null : _openManualEntry,
                    icon: const Icon(Icons.keyboard_alt_outlined),
                    label: Text(l10n.enterCodeManually),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _ReticlePainter extends CustomPainter {
  const _ReticlePainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final Paint dimBorder = Paint()
      ..color = Colors.white.withValues(alpha: 0.25)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;

    final RRect frame = RRect.fromRectAndRadius(
      Offset.zero & size,
      const Radius.circular(20),
    );
    canvas.drawRRect(frame, dimBorder);

    final Paint corner = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 4;

    const double len = 30;
    const double r = 20;

    // Top-left
    canvas.drawPath(
      Path()
        ..moveTo(0, len)
        ..lineTo(0, r)
        ..quadraticBezierTo(0, 0, r, 0)
        ..lineTo(len, 0),
      corner,
    );
    // Top-right
    canvas.drawPath(
      Path()
        ..moveTo(size.width - len, 0)
        ..lineTo(size.width - r, 0)
        ..quadraticBezierTo(size.width, 0, size.width, r)
        ..lineTo(size.width, len),
      corner,
    );
    // Bottom-left
    canvas.drawPath(
      Path()
        ..moveTo(0, size.height - len)
        ..lineTo(0, size.height - r)
        ..quadraticBezierTo(0, size.height, r, size.height)
        ..lineTo(len, size.height),
      corner,
    );
    // Bottom-right
    canvas.drawPath(
      Path()
        ..moveTo(size.width - len, size.height)
        ..lineTo(size.width - r, size.height)
        ..quadraticBezierTo(
          size.width,
          size.height,
          size.width,
          size.height - r,
        )
        ..lineTo(size.width, size.height - len),
      corner,
    );
  }

  @override
  bool shouldRepaint(covariant _ReticlePainter oldDelegate) =>
      oldDelegate.color != color;
}

class _ScanErrorPanel extends StatelessWidget {
  const _ScanErrorPanel({
    required this.title,
    required this.message,
    required this.onRetry,
    required this.onManual,
  });

  final String title;
  final String message;
  final VoidCallback onRetry;
  final VoidCallback onManual;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            const Icon(
              Icons.qr_code_scanner_rounded,
              size: 42,
              color: Colors.white70,
            ),
            const SizedBox(height: 16),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 19,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Colors.white70,
                fontSize: 15,
                height: 1.45,
              ),
            ),
            const SizedBox(height: 20),
            FilledButton(
              onPressed: onRetry,
              child: L10nConsumer(
                builder: (BuildContext context, AppStrings l10n) =>
                    Text(l10n.scanAgain),
              ),
            ),
            const SizedBox(height: 4),
            TextButton(
              onPressed: onManual,
              style: TextButton.styleFrom(foregroundColor: Colors.white),
              child: L10nConsumer(
                builder: (BuildContext context, AppStrings l10n) =>
                    Text(l10n.enterCodeManually),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PermissionPanel extends ConsumerWidget {
  const _PermissionPanel({required this.onRetry, required this.onManual});

  final VoidCallback onRetry;
  final VoidCallback onManual;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings l10n = ref.watch(stringsProvider);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            const Icon(
              Icons.no_photography_outlined,
              size: 42,
              color: Colors.white70,
            ),
            const SizedBox(height: 16),
            Text(
              l10n.cameraBlockedTitle,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 19,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              l10n.cameraBlockedMsg,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Colors.white70,
                fontSize: 15,
                height: 1.45,
              ),
            ),
            const SizedBox(height: 20),
            FilledButton(onPressed: onRetry, child: Text(l10n.tryAgain)),
            const SizedBox(height: 4),
            TextButton(
              onPressed: onManual,
              style: TextButton.styleFrom(foregroundColor: Colors.white),
              child: Text(l10n.enterCodeManually),
            ),
          ],
        ),
      ),
    );
  }
}

class _ManualCodeSheet extends ConsumerStatefulWidget {
  const _ManualCodeSheet();

  @override
  ConsumerState<_ManualCodeSheet> createState() => _ManualCodeSheetState();
}

class _ManualCodeSheetState extends ConsumerState<_ManualCodeSheet> {
  final TextEditingController _controller = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final String value = _controller.text.trim();
    if (value.isEmpty) {
      setState(
        () => _error = ref.read(stringsProvider).enterCodePrintedUnderQr,
      );
      return;
    }
    Navigator.of(context).pop(value);
  }

  @override
  Widget build(BuildContext context) {
    final DsTokens ds = context.ds;
    final ThemeData theme = Theme.of(context);
    final AppStrings l10n = ref.watch(stringsProvider);
    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 12,
        bottom: MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Center(
            child: Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: ds.borderDefault,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 18),
          Text(l10n.enterCodeManually, style: theme.textTheme.titleLarge),
          const SizedBox(height: 6),
          Text(
            l10n.manualCodeSubtitle,
            style: theme.textTheme.bodySmall?.copyWith(color: ds.textSecondary),
          ),
          const SizedBox(height: 18),
          TextField(
            controller: _controller,
            autofocus: true,
            textCapitalization: TextCapitalization.characters,
            textInputAction: TextInputAction.done,
            decoration: InputDecoration(
              labelText: l10n.facilityCodeLabel,
              hintText: l10n.facilityCodeHint,
              prefixIcon: const Icon(Icons.tag_rounded),
              errorText: _error,
            ),
            onSubmitted: (_) => _submit(),
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: _submit,
              child: Text(l10n.findFacility),
            ),
          ),
        ],
      ),
    );
  }
}
