import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/l10n/l10n.dart';
import '../core/theme.dart';

typedef GuideStep = ({GlobalKey target, String title, String note});

/// Shows one modal over the live page. Only the guide receives input, so
/// advancing a step can never open the camera, submit a form or change a job.
Future<void> showGuide(
  BuildContext context,
  List<GuideStep> steps,
  AppStrings strings,
) {
  FocusManager.instance.primaryFocus?.unfocus();
  return showGeneralDialog<void>(
    context: context,
    barrierColor: Colors.transparent,
    transitionDuration: MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 150),
    pageBuilder: (_, _, _) => _Guide(steps: steps, strings: strings),
  );
}

class _Guide extends StatefulWidget {
  const _Guide({required this.steps, required this.strings});
  final List<GuideStep> steps;
  final AppStrings strings;

  @override
  State<_Guide> createState() => _GuideState();
}

class _GuideState extends State<_Guide> {
  int index = 0;
  Rect? target;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Reposition after rotation, keyboard dismissal or a text scale change.
    MediaQuery.of(context);
    _locate();
  }

  void _locate() {
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final step = widget.steps[index];
      final anchor = step.target.currentContext;
      if (anchor != null && Scrollable.maybeOf(anchor) != null) {
        await Scrollable.ensureVisible(anchor, alignment: 0.12);
        await WidgetsBinding.instance.endOfFrame;
      }
      if (!mounted || widget.steps[index] != step) return;
      final box = step.target.currentContext?.findRenderObject() as RenderBox?;
      if (box == null || !box.hasSize || !box.attached) {
        setState(() => target = Rect.zero);
        return;
      }
      final origin = context.findRenderObject() as RenderBox;
      final rect =
          origin.globalToLocal(box.localToGlobal(Offset.zero)) & box.size;
      setState(
        () => target = rect.inflate(3).intersect(Offset.zero & origin.size),
      );
    });
  }

  void _move(int delta) {
    setState(() {
      index += delta;
      target = null;
    });
    _locate();
  }

  @override
  Widget build(BuildContext context) {
    final rect = target;
    if (rect == null) return const SizedBox.expand();
    return LayoutBuilder(
      builder: (_, constraints) => _panel(context, rect, constraints.biggest),
    );
  }

  Widget _panel(BuildContext context, Rect rect, Size size) {
    final safe = MediaQuery.paddingOf(context);
    final above = rect.top - safe.top;
    final below = size.height - safe.bottom - rect.bottom;
    final pointed = !rect.isEmpty && math.max(above, below) >= 160;
    final down = above > below;
    final width = math.min(400.0, size.width - safe.horizontal - 32);
    final left = (rect.center.dx - width / 2).clamp(
      safe.left + 16,
      size.width - safe.right - width - 16,
    );
    final step = widget.steps[index];
    final l = widget.strings;
    final last = index == widget.steps.length - 1;
    void close() => Navigator.of(context).pop();

    final note = Material(
      color: context.ds.surfaceCard,
      borderRadius: BorderRadius.circular(20),
      clipBehavior: Clip.antiAlias,
      child: SingleChildScrollView(
        key: ValueKey(index),
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                for (int i = 0; i < widget.steps.length; i++)
                  Container(
                    width: i == index ? 24 : 7,
                    height: 6,
                    margin: const EdgeInsets.only(right: 4),
                    decoration: BoxDecoration(
                      color: i <= index
                          ? context.ds.accentText
                          : context.ds.borderDefault,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                Expanded(
                  child: Text(
                    '${index + 1} / ${widget.steps.length}',
                    textAlign: TextAlign.end,
                    style: Theme.of(context).textTheme.labelMedium,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Semantics(
              liveRegion: true,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    step.title,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    step.note,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: context.ds.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            OverflowBar(
              alignment: MainAxisAlignment.spaceBetween,
              overflowAlignment: OverflowBarAlignment.end,
              children: [
                TextButton(onPressed: close, child: Text(l.skipGuide)),
                if (index > 0)
                  IconButton(
                    tooltip: l.back,
                    onPressed: () => _move(-1),
                    icon: const Icon(Icons.arrow_back_rounded),
                  ),
                FilledButton(
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(80, 48),
                  ),
                  onPressed: last ? close : () => _move(1),
                  child: Text(last ? l.finishGuide : l.nextGuide),
                ),
              ],
            ),
          ],
        ),
      ),
    );

    return Stack(
      fit: StackFit.expand,
      children: [
        CustomPaint(painter: _Spotlight(pointed ? rect : Rect.zero)),
        if (pointed) ...[
          Positioned(
            left: left,
            width: width,
            bottom: down ? size.height - rect.top + 32 : null,
            top: down ? null : rect.bottom + 32,
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: math.max(above, below) - 44,
              ),
              child: note,
            ),
          ),
          Positioned(
            left: rect.center.dx - 14,
            top: down ? rect.top - 30 : rect.bottom + 2,
            child: Icon(
              down ? Icons.arrow_downward_rounded : Icons.arrow_upward_rounded,
              size: 28,
              color: const Color(0xFF87FFE0),
            ),
          ),
        ] else
          SafeArea(
            child: Center(
              child: SizedBox(width: width, child: note),
            ),
          ),
      ],
    );
  }
}

class _Spotlight extends CustomPainter {
  const _Spotlight(this.rect);
  final Rect rect;

  @override
  void paint(Canvas canvas, Size size) {
    final shape = RRect.fromRectAndRadius(rect, const Radius.circular(18));
    final mask = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(Offset.zero & size);
    if (!rect.isEmpty) mask.addRRect(shape);
    canvas.drawPath(mask, Paint()..color = const Color(0xC0051827));
    if (!rect.isEmpty) {
      canvas.drawRRect(
        shape,
        Paint()
          ..color = const Color(0xFF87FFE0)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
    }
  }

  @override
  bool shouldRepaint(_Spotlight oldDelegate) => oldDelegate.rect != rect;
}
