import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:unifix_mobile/core/api/api_client.dart';
import 'package:unifix_mobile/core/api/token_store.dart';
import 'package:unifix_mobile/core/l10n/app_strings.dart';
import 'package:unifix_mobile/core/theme.dart';
import 'package:unifix_mobile/features/auth/register_screen.dart';
import 'package:unifix_mobile/providers/auth_providers.dart';

Widget _wrap(Widget child) {
  return ProviderScope(
    overrides: <Override>[
      authControllerProvider.overrideWith(
        (_) => _FakeAuthController(
          const AuthState(status: AuthStatus.unauthenticated),
        ),
      ),
    ],
    child: MediaQuery(
      data: const MediaQueryData(size: Size(390, 844), disableAnimations: true),
      child: MaterialApp(theme: buildAppTheme(), home: child),
    ),
  );
}

class _FakeAuthController extends AuthController {
  _FakeAuthController(AuthState initial)
    : super(ApiClient(tokenStore: TokenStore())) {
    state = initial;
  }

  @override
  Future<void> init() async {}
}

void main() {
  testWidgets('RegisterScreen offers only the three member roles', (
    WidgetTester tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(_wrap(const RegisterScreen()));
    await tester.pumpAndSettle();

    expect(find.text(AppStrings.en.signUpTitle), findsOneWidget);
    expect(find.widgetWithText(ChoiceChip, 'Student'), findsOneWidget);
    expect(find.widgetWithText(ChoiceChip, 'Teacher'), findsOneWidget);
    expect(find.widgetWithText(ChoiceChip, 'Community member'), findsOneWidget);
    // Staff roles are never offered to self-service sign-up.
    expect(find.text('Technician'), findsNothing);
    expect(find.text('Admin'), findsNothing);
    expect(find.widgetWithText(FilledButton, 'Request account'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Community sign-up asks for the join code, not a university ID', (
    WidgetTester tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(_wrap(const RegisterScreen()));
    await tester.pumpAndSettle();

    expect(find.text('University ID'), findsOneWidget);
    expect(find.text('Join code'), findsNothing);

    await tester.tap(find.widgetWithText(ChoiceChip, 'Community member'));
    await tester.pumpAndSettle();

    expect(find.text('Join code'), findsOneWidget);
    expect(find.text('University ID'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('A student must present a UGR- university ID', (
    WidgetTester tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 1600));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(_wrap(const RegisterScreen()));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Full name').first,
      'Probe Student',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Email').first,
      'probe@wsu.edu.et',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'University code').first,
      'WSU',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'University ID').first,
      'TEA-WSU-0007',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Password').first,
      'Passw0rd!',
    );

    final FilledButton submit = tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, 'Request account'),
    );
    await tester.ensureVisible(find.byWidget(submit));
    await tester.tap(find.byWidget(submit));
    await tester.pumpAndSettle();

    expect(find.text(AppStrings.en.studentIdFormat), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
