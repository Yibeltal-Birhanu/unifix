import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:unifix_mobile/features/splash/splash_screen.dart';

void main() {
  testWidgets('The loader keeps moving after the logo settles', (tester) async {
    var ready = 0;
    await tester.pumpWidget(
      MaterialApp(home: SplashScreen(onReady: () => ready++)),
    );
    await tester.pump(const Duration(milliseconds: 1100));
    expect(ready, 1);
    expect(find.bySemanticsLabel('Loading UniFix'), findsOneWidget);
    expect(tester.hasRunningAnimations, isTrue);
    await tester.pump(const Duration(seconds: 2));
    expect(ready, 1);
    await tester.pumpWidget(const SizedBox.shrink());
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('Reduced motion uses a static loader and completes immediately', (
    tester,
  ) async {
    var ready = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(disableAnimations: true),
          child: SplashScreen(onReady: () => ready++),
        ),
      ),
    );
    expect(ready, 1);
    expect(tester.hasRunningAnimations, isFalse);
  });
}
