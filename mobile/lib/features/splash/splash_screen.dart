import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/l10n/l10n.dart';
import '../../widgets/unifix_mark.dart';

class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key, this.onReady});
  final VoidCallback? onReady;

  @override
  Widget build(BuildContext context) {
    final reduced = MediaQuery.disableAnimationsOf(context);
    final size = MediaQuery.sizeOf(context);
    final theme = Theme.of(context).textTheme;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: const Color(0xFF071F35),
        body: DecoratedBox(
          decoration: const BoxDecoration(
            gradient: RadialGradient(
              center: Alignment(0, -0.2),
              radius: 0.94,
              colors: [Color(0xFF105A69), Color(0xFF0A354C), Color(0xFF071F35)],
            ),
          ),
          child: SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: L10nConsumer(
                  builder: (context, l) => Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      TweenAnimationBuilder<double>(
                        tween: Tween(begin: 0, end: 1),
                        duration: reduced
                            ? Duration.zero
                            : const Duration(milliseconds: 1050),
                        onEnd: () =>
                            WidgetsBinding.instance.addPostFrameCallback((_) {
                              if (context.mounted) onReady?.call();
                            }),
                        builder: (_, phase, _) => UniFixMark(
                          size: (size.shortestSide * 0.61).clamp(144, 248),
                          phase: reduced ? 1 : phase,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        l.appName,
                        style: theme.displaySmall?.copyWith(
                          color: Colors.white,
                          fontSize: 46,
                          letterSpacing: -1.8,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        l.appTagline,
                        textAlign: TextAlign.center,
                        style: theme.bodyLarge?.copyWith(
                          color: const Color(0xFFB4E4E3),
                        ),
                      ),
                      const SizedBox(height: 38),
                      Semantics(
                        label: l.loadingApp,
                        liveRegion: true,
                        child: const _LoadingWave(),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Keeps pulsing while session restoration is in progress without delaying
/// navigation or implying that the network request is a fixed percentage done.
class _LoadingWave extends StatefulWidget {
  const _LoadingWave();

  @override
  State<_LoadingWave> createState() => _LoadingWaveState();
}

class _LoadingWaveState extends State<_LoadingWave>
    with SingleTickerProviderStateMixin {
  late final _wave = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1050),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _wave.stop();
    } else if (!_wave.isAnimating) {
      _wave.repeat();
    }
  }

  @override
  void dispose() {
    _wave.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: AnimatedBuilder(
      animation: _wave,
      builder: (context, _) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [for (var i = 0; i < 5; i++) _dot(i)],
      ),
    ),
  );

  Widget _dot(int index) {
    final pulse = _wave.isAnimating
        ? math
              .pow(
                math.max(
                  0,
                  math.sin((_wave.value - index * .11) * 2 * math.pi),
                ),
                2,
              )
              .toDouble()
        : 0.5;
    final color = Color.lerp(
      const Color(0xFF468696),
      const Color(0xFF86FFDE),
      pulse,
    )!;
    return Transform.translate(
      offset: Offset(0, -8 * pulse),
      child: Transform.scale(
        scale: 1 + pulse * .32,
        child: Container(
          width: 8,
          height: 8,
          margin: const EdgeInsets.symmetric(horizontal: 5),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: color,
            boxShadow: [
              BoxShadow(
                color: color.withValues(alpha: pulse * .55),
                blurRadius: 10,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
