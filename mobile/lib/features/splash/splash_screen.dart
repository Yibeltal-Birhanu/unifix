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
                      if (!reduced)
                        const SizedBox(
                          width: 90,
                          child: LinearProgressIndicator(
                            minHeight: 3,
                            borderRadius: BorderRadius.all(Radius.circular(3)),
                            backgroundColor: Color(0x302AD9BF),
                            color: Color(0xFF65F2D1),
                          ),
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
