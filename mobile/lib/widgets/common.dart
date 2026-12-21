import 'dart:async';

import 'package:flutter/material.dart';

import '../core/api/api_exception.dart';
import '../core/l10n/l10n.dart';
import '../core/theme.dart';
import '../core/utils/status_labels.dart';

/// Tactile press-feedback wrapper (`scale(0.98)` on press down).
/// Honors [MediaQueryData.disableAnimations] so reduced-motion users get
/// immediate visual response without travel.
class DsPressable extends StatefulWidget {
  const DsPressable({
    super.key,
    required this.child,
    this.onTap,
    this.borderRadius,
  });

  final Widget child;
  final VoidCallback? onTap;
  final BorderRadius? borderRadius;

  @override
  State<DsPressable> createState() => _DsPressableState();
}

class _DsPressableState extends State<DsPressable> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final DsTokens ds = context.ds;
    final bool reduceMotion = MediaQuery.of(context).disableAnimations;

    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onTapDown: widget.onTap == null
          ? null
          : (_) => setState(() => _pressed = true),
      onTapUp: widget.onTap == null
          ? null
          : (_) => setState(() => _pressed = false),
      onTapCancel: widget.onTap == null
          ? null
          : () => setState(() => _pressed = false),
      child: AnimatedScale(
        scale: !reduceMotion && _pressed ? 0.98 : 1.0,
        duration: reduceMotion ? Duration.zero : ds.durationFast,
        curve: ds.curveStandard,
        child: widget.child,
      ),
    );
  }
}

/// Subtle entrance reveal (`translateY(8px -> 0)` + fade) for screen blocks.
/// Falls back to static immediate render when reduced motion is active.
class DsEntrance extends StatefulWidget {
  const DsEntrance({
    super.key,
    required this.child,
    this.delay = Duration.zero,
  });

  final Widget child;
  final Duration delay;

  @override
  State<DsEntrance> createState() => _DsEntranceState();
}

class _DsEntranceState extends State<DsEntrance>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _opacity;
  late final Animation<Offset> _offset;
  bool _started = false;
  Timer? _delayTimer;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: DsTokens.light.durationModerate,
    );
    _opacity = CurvedAnimation(
      parent: _controller,
      curve: DsTokens.light.curveEnter,
    );
    _offset = Tween<Offset>(
      begin: const Offset(0, 0.04),
      end: Offset.zero,
    ).animate(_opacity);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    final bool reduceMotion = MediaQuery.of(context).disableAnimations;
    if (reduceMotion) {
      _controller.value = 1.0;
      return;
    }
    if (widget.delay == Duration.zero) {
      _controller.forward();
    } else {
      _delayTimer = Timer(widget.delay, () {
        if (mounted) _controller.forward();
      });
    }
  }

  @override
  void dispose() {
    _delayTimer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.of(context).disableAnimations) return widget.child;
    return FadeTransition(
      opacity: _opacity,
      child: SlideTransition(position: _offset, child: widget.child),
    );
  }
}

class StatusBadge extends StatelessWidget {
  const StatusBadge({super.key, required this.status, this.large = false});

  final String status;
  final bool large;

  @override
  Widget build(BuildContext context) {
    final DsTokens ds = context.ds;
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final StatusInfo info = statusInfoFor(status);
    final Color fg = isDark
        ? Color.lerp(info.color, Colors.white, 0.52)!
        : info.color;

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: large ? 12 : 9,
        vertical: large ? 7 : 4,
      ),
      decoration: BoxDecoration(
        color: info.color.withValues(alpha: isDark ? 0.18 : 0.10),
        borderRadius: BorderRadius.circular(ds.radiusFull),
        border: Border.all(
          color: info.color.withValues(alpha: isDark ? 0.42 : 0.25),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(statusIconFor(status), size: large ? 16 : 13.5, color: fg),
          SizedBox(width: large ? 6 : 5),
          Flexible(
            child: L10nConsumer(
              builder: (BuildContext context, AppStrings l10n) {
                return Text(
                  l10n.statusLabel(status),
                  style: TextStyle(
                    color: fg,
                    fontSize: large ? 14 : 12,
                    fontWeight: FontWeight.w700,
                    height: 1.2,
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class PriorityBadge extends StatelessWidget {
  const PriorityBadge({super.key, required this.priority});

  final String priority;

  @override
  Widget build(BuildContext context) {
    final DsTokens ds = context.ds;
    final (Color fg, Color bg) = switch (priority) {
      'Urgent' => (ds.danger, ds.dangerSoft),
      'High' => (ds.warning, ds.warningSoft),
      _ => (ds.textSecondary, ds.surfaceSunken),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(ds.radiusFull),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(priorityIconFor(priority), size: 13.5, color: fg),
          const SizedBox(width: 4),
          Flexible(
            child: L10nConsumer(
              builder: (BuildContext context, AppStrings l10n) {
                return Text(
                  l10n.priorityBadgeText(priority),
                  style: TextStyle(
                    color: fg,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    height: 1.2,
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.action,
  });

  final IconData icon;
  final String title;
  final String message;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final DsTokens ds = context.ds;
    final ThemeData theme = Theme.of(context);

    return Center(
      child: Padding(
        padding: EdgeInsets.all(ds.space8),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 340),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Container(
                width: 68,
                height: 68,
                decoration: BoxDecoration(
                  color: ds.accentSoft,
                  borderRadius: BorderRadius.circular(ds.radiusXl),
                  border: Border.all(color: ds.accentBorder),
                ),
                child: Icon(icon, size: 30, color: ds.accentText),
              ),
              SizedBox(height: ds.space5),
              Text(
                title,
                textAlign: TextAlign.center,
                style: theme.textTheme.titleLarge,
              ),
              SizedBox(height: ds.space2),
              Text(
                message,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: ds.textSecondary,
                ),
              ),
              if (action != null) ...<Widget>[
                SizedBox(height: ds.space6),
                action!,
              ],
            ],
          ),
        ),
      ),
    );
  }
}

String messageForError(Object error, {String? fallback, AppStrings l10n = AppStrings.en}) {
  if (error is ApiException) {
    if (error.message == l10n.reportNotFoundMsg) return error.message;
    return l10n.apiMessage(error, fallback: fallback);
  }
  return fallback ?? l10n.somethingWrongTryAgain;
}

class ApiErrorView extends StatelessWidget {
  const ApiErrorView({
    super.key,
    required this.error,
    this.onRetry,
    this.title,
    this.compact = false,
  });

  final Object error;
  final VoidCallback? onRetry;
  final String? title;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final DsTokens ds = context.ds;
    final bool offline =
        error is ApiException && (error as ApiException).isConnectionFailure;

    return L10nConsumer(
      builder: (BuildContext context, AppStrings l10n) {
        final String heading =
            title ?? (offline ? l10n.offlineTitle : l10n.somethingWrongTitle);
        final String message = messageForError(
          error,
          l10n: l10n,
        );

        if (compact) {
          return InlineMessage(
            message: message,
            icon: offline
                ? Icons.wifi_off_rounded
                : Icons.error_outline_rounded,
            tone: InlineTone.error,
            actionLabel: onRetry == null ? null : l10n.retry,
            onAction: onRetry,
          );
        }

        return Center(
          child: Padding(
            padding: EdgeInsets.all(ds.space8),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 340),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Container(
                    width: 64,
                    height: 64,
                    decoration: BoxDecoration(
                      color: offline ? ds.warningSoft : ds.dangerSoft,
                      borderRadius: BorderRadius.circular(ds.radiusXl),
                    ),
                    child: Icon(
                      offline
                          ? Icons.wifi_off_rounded
                          : Icons.error_outline_rounded,
                      size: 30,
                      color: offline ? ds.warning : ds.danger,
                    ),
                  ),
                  SizedBox(height: ds.space4),
                  Text(
                    heading,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  SizedBox(height: ds.space2),
                  Text(
                    message,
                    textAlign: TextAlign.center,
                    style: Theme.of(
                      context,
                    ).textTheme.bodyMedium?.copyWith(color: ds.textSecondary),
                  ),
                  if (onRetry != null) ...<Widget>[
                    SizedBox(height: ds.space5),
                    OutlinedButton.icon(
                      onPressed: onRetry,
                      icon: const Icon(Icons.refresh_rounded),
                      label: Text(l10n.tryAgain),
                    ),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

enum InlineTone { info, error, success, warning }

class InlineMessage extends StatelessWidget {
  const InlineMessage({
    super.key,
    required this.message,
    required this.icon,
    this.tone = InlineTone.info,
    this.actionLabel,
    this.onAction,
  });

  final String message;
  final IconData icon;
  final InlineTone tone;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final DsTokens ds = context.ds;
    final (Color fg, Color bg) = switch (tone) {
      InlineTone.info => (ds.accentText, ds.accentSoft),
      InlineTone.error => (ds.danger, ds.dangerSoft),
      InlineTone.success => (ds.success, ds.successSoft),
      InlineTone.warning => (ds.warning, ds.warningSoft),
    };

    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(ds.radiusMd),
        border: Border.all(color: fg.withValues(alpha: 0.25)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.only(top: 1),
            child: Icon(icon, size: 19, color: fg),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: ds.textPrimary,
                height: 1.45,
              ),
            ),
          ),
          if (actionLabel != null && onAction != null)
            TextButton(
              onPressed: onAction,
              style: TextButton.styleFrom(
                foregroundColor: fg,
                minimumSize: const Size(48, 40),
                padding: const EdgeInsets.symmetric(horizontal: 10),
              ),
              child: Text(actionLabel!),
            ),
        ],
      ),
    );
  }
}

class SectionCard extends StatelessWidget {
  const SectionCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(18),
    this.title,
    this.trailing,
    this.step,
    this.headingKey,
  });

  final int? step;
  final GlobalKey? headingKey;
  final Widget child;
  final EdgeInsetsGeometry padding;
  final String? title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final DsTokens ds = context.ds;
    return Card(
      child: Padding(
        padding: padding,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            if (title != null) ...<Widget>[
              Row(
                key: headingKey,
                children: <Widget>[
                  if (step != null) ...[
                    CircleAvatar(
                      radius: 14,
                      backgroundColor: ds.accentSoft,
                      foregroundColor: ds.accentText,
                      child: Text(
                        '$step',
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 14,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                  ],
                  Expanded(
                    child: Text(
                      title!,
                      style: Theme.of(
                        context,
                      ).textTheme.titleSmall?.copyWith(color: ds.textPrimary),
                    ),
                  ),
                  ?trailing,
                ],
              ),
              SizedBox(height: ds.space3),
            ],
            child,
          ],
        ),
      ),
    );
  }
}

class SkeletonBox extends StatelessWidget {
  const SkeletonBox({super.key, this.width, this.height = 14, this.radius = 6});

  final double? width;
  final double height;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final DsTokens ds = context.ds;
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: ds.surfaceRaised,
        borderRadius: BorderRadius.circular(radius),
      ),
    );
  }
}

class LoadingListSkeleton extends StatelessWidget {
  const LoadingListSkeleton({super.key, this.count = 4});

  final int count;

  @override
  Widget build(BuildContext context) {
    final DsTokens ds = context.ds;
    return ListView.separated(
      padding: EdgeInsets.all(ds.space4),
      physics: const AlwaysScrollableScrollPhysics(),
      itemCount: count,
      separatorBuilder: (_, _) => SizedBox(height: ds.space3),
      itemBuilder: (BuildContext context, int index) {
        return Card(
          child: Padding(
            padding: EdgeInsets.all(ds.space4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: const <Widget>[
                    SkeletonBox(width: 112, height: 22, radius: 999),
                    Spacer(),
                    SkeletonBox(width: 84, height: 22, radius: 999),
                  ],
                ),
                const SizedBox(height: 14),
                const SkeletonBox(width: double.infinity, height: 17),
                const SizedBox(height: 8),
                const SkeletonBox(width: 210, height: 13),
                const SizedBox(height: 14),
                const SkeletonBox(width: 160, height: 12),
              ],
            ),
          ),
        );
      },
    );
  }
}

class LabeledField extends StatelessWidget {
  const LabeledField({super.key, required this.label, required this.child});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final DsTokens ds = context.ds;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          label,
          style: Theme.of(
            context,
          ).textTheme.labelMedium?.copyWith(color: ds.textPrimary),
        ),
        const SizedBox(height: 8),
        child,
      ],
    );
  }
}
