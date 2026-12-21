import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:unifix_mobile/core/api/api_client.dart';
import 'package:unifix_mobile/core/api/token_store.dart';
import 'package:unifix_mobile/core/l10n/l10n.dart';
import 'package:unifix_mobile/core/router.dart';
import 'package:unifix_mobile/core/theme.dart';
import 'package:unifix_mobile/features/reports/report_form_screen.dart';
import 'package:unifix_mobile/features/splash/splash_screen.dart';
import 'package:unifix_mobile/models/facility.dart';
import 'package:unifix_mobile/models/technician.dart';
import 'package:unifix_mobile/models/user.dart';
import 'package:unifix_mobile/providers/auth_providers.dart';
import 'package:unifix_mobile/providers/inbox_providers.dart';
import 'package:unifix_mobile/providers/report_providers.dart';

class _Catalog extends ApiClient {
  _Catalog() : super(tokenStore: TokenStore());

  @override
  Future<List<Category>> categories() async => const [
    Category(id: '1', name: 'Plumbing', defaultPriority: 'Normal'),
  ];
  @override
  Future<List<Building>> buildings() async => const [
    Building(id: 'b', name: 'Library', code: 'LIB'),
  ];
}

class _Auth extends AuthController {
  _Auth(String role, String id) : super(_Catalog()) {
    state = AuthState(
      status: AuthStatus.authenticated,
      user: User(
        id: id,
        fullName: 'Abebe Kebede',
        email: 'abebe@example.com',
        roles: [role],
        university: const University(
          name: 'Wolaita Sodo University',
          code: 'WSU',
        ),
      ),
    );
  }
}

Future<void> _open(
  WidgetTester tester, {
  bool tech = false,
  String id = '1',
  bool reduced = false,
}) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pumpAndSettle();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        authControllerProvider.overrideWith(
          (_) => _Auth(tech ? 'Technician' : 'Student', id),
        ),
        apiClientProvider.overrideWith((_) => _Catalog()),
        homeSummaryProvider.overrideWith(
          (_) async =>
              const HomeSummary(total: 7, open: 2, resolved: 5, recent: []),
        ),
        feedbackPendingProvider.overrideWith((_) async => []),
        unreadBadgeProvider.overrideWith((_) async => 2),
        assignmentsProvider.overrideWith(
          (_, tab) async => AssignmentPage(
            total: 2,
            nextCursor: null,
            items: [
              AssignmentItem.fromJson({
                'reportId': 'r1',
                'title': 'Leaking sink',
                'status': 'Assigned',
                'priority': 'Urgent',
                'referenceNumber': 'WSU-101',
                'locationName': 'Room 204',
                'buildingName': 'Block B',
                'categoryName': 'Plumbing',
                'isOverdue': true,
                'dueAt': '2026-12-19',
              }),
              AssignmentItem.fromJson({
                'reportId': 'r2',
                'title': 'Broken window',
                'status': 'InProgress',
              }),
            ],
          ),
        ),
      ],
      child: Consumer(
        builder: (context, ref, _) => MaterialApp.router(
          theme: tech ? buildDarkAppTheme() : buildAppTheme(),
          routerConfig: ref.watch(routerProvider),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: reduced),
            child: child!,
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle(
    const Duration(milliseconds: 100),
    EnginePhase.sendSemanticsUpdate,
    const Duration(seconds: 5),
  );
}

Future<void> _tap(WidgetTester tester, String label) async {
  final button = find.text(label).last;
  await tester.ensureVisible(button);
  await tester.pumpAndSettle();
  await tester.tap(button);
  await tester.pumpAndSettle();
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));
  testWidgets('Wolaytta member and technician tours fit a small phone', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({appLanguageStorageKey: 'wal'});
    const wal = AppStrings.wal;
    await _open(tester);
    expect(find.text(wal.scanGuide), findsOneWidget);
    await _tap(tester, wal.nextGuide);
    expect(find.text(wal.manualGuide), findsOneWidget);
    await _tap(tester, wal.skipGuide);
    await _tap(tester, wal.navProfile);
    expect(find.text(wal.roleStudent), findsWidgets);
    expect(find.text('Student'), findsNothing);
    await _open(tester, tech: true);
    expect(find.text(wal.jobsGuide), findsOneWidget);
    await _tap(tester, wal.nextGuide);
    expect(find.text(wal.workGuide), findsOneWidget);
    await _tap(tester, wal.skipGuide);
    expect(
      find.widgetWithText(ChoiceChip, wal.statusLabel('InProgress')),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'Member tour points to controls, skips once per account and replays from profile',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await _open(tester);
      expect(find.byType(SplashScreen), findsNothing);
      expect(find.text(AppStrings.en.scanGuide), findsOneWidget);
      expect(find.byIcon(Icons.arrow_upward_rounded), findsOneWidget);
      await _tap(tester, 'Next');
      expect(find.text(AppStrings.en.manualGuide), findsOneWidget);
      await tester.ensureVisible(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      expect(find.text(AppStrings.en.scanGuide), findsOneWidget);
      await _tap(tester, 'Skip');
      await _open(tester, reduced: true);
      expect(find.text('Skip'), findsNothing);
      await _tap(tester, 'Profile');
      await _tap(tester, 'Replay app tour');
      for (int i = 0; i < 4; i++) {
        await _tap(tester, 'Next');
      }
      await _tap(tester, 'Done');
      await _open(tester, id: '2');
      expect(find.text(AppStrings.en.scanGuide), findsOneWidget);
    },
  );

  testWidgets(
    'Technician has an independent tour and can filter active jobs on a small screen',
    (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await _open(tester);
      await _tap(tester, 'Skip');
      await _open(tester, tech: true);
      expect(find.text(AppStrings.en.jobsGuide), findsOneWidget);
      await _tap(tester, 'Next');
      expect(find.text(AppStrings.en.workGuide), findsOneWidget);
      await _tap(tester, 'Next');
      await _tap(tester, 'Next');
      await _tap(tester, 'Done');
      await _open(tester, tech: true);
      expect(find.text('Skip'), findsNothing);
      await tester.tap(find.widgetWithText(ChoiceChip, 'In progress'));
      await tester.pumpAndSettle();
      expect(find.text('Leaking sink'), findsNothing);
      expect(find.text('Broken window'), findsOneWidget);
    },
  );

  testWidgets(
    'Report help scrolls to the actual form controls without submitting',
    (tester) async {
      tester.view.physicalSize = const Size(360, 720);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [apiClientProvider.overrideWith((_) => _Catalog())],
          child: MaterialApp(
            theme: buildAppTheme(),
            home: const ReportFormScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('How to report'));
      await tester.pumpAndSettle();
      for (int i = 0; i < 4; i++) {
        expect(find.byIcon(Icons.arrow_upward_rounded), findsOneWidget);
        await _tap(tester, 'Next');
      }
      expect(find.text(AppStrings.en.submitGuide), findsOneWidget);
      await _tap(tester, 'Done');
      expect(find.byType(ReportFormScreen), findsOneWidget);
      await _tap(tester, AppStrings.en.submitReport);
      expect(find.text(AppStrings.en.chooseRoom), findsOneWidget);
      expect(
        find.text(AppStrings.en.locationLabel).hitTestable(),
        findsOneWidget,
      );
    },
  );
}
