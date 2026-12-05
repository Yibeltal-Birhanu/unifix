import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:unifix_mobile/core/api/api_client.dart';
import 'package:unifix_mobile/core/api/token_store.dart';
import 'package:unifix_mobile/core/theme.dart';
import 'package:unifix_mobile/core/utils/status_labels.dart';
import 'package:unifix_mobile/features/alerts/alerts_screen.dart';
import 'package:unifix_mobile/features/auth/login_screen.dart';
import 'package:unifix_mobile/features/home/home_screen.dart';
import 'package:unifix_mobile/features/profile/profile_screen.dart';
import 'package:unifix_mobile/features/reports/reports_screen.dart';
import 'package:unifix_mobile/features/splash/splash_screen.dart';
import 'package:unifix_mobile/models/notification.dart';
import 'package:unifix_mobile/models/report.dart';
import 'package:unifix_mobile/models/user.dart';
import 'package:unifix_mobile/providers/auth_providers.dart';
import 'package:unifix_mobile/providers/inbox_providers.dart';
import 'package:unifix_mobile/providers/report_providers.dart';
import 'package:unifix_mobile/widgets/common.dart';
import 'package:unifix_mobile/widgets/report_tile.dart';

class _FakeAuthController extends AuthController {
  _FakeAuthController(AuthState initial)
      : super(ApiClient(tokenStore: TokenStore())) {
    state = initial;
  }

  @override
  Future<void> init() async {}
}

class _FakeInboxNotifier extends InboxNotifier {
  _FakeInboxNotifier(this._initial);

  final InboxState _initial;

  @override
  Future<InboxState> build() async => _initial;
}

final User _studentUser = User(
  id: 'student-1',
  fullName: 'Abebe Kebede',
  email: 'abebe@wsu.edu.et',
  roles: const <String>['Student'],
  university: const University(name: 'Wolaita Sodo University', code: 'WSU'),
);

final List<ReportSummary> _sampleReports = <ReportSummary>[
  ReportSummary(
    id: 'rep-1',
    referenceNumber: 'WSU-2026-000101',
    title: 'Projector lamp flickers in lecture hall',
    status: 'InProgress',
    priority: 'High',
    submittedAt: DateTime(2026, 12, 4, 10, 30),
    dueAt: DateTime(2026, 12, 6, 10, 30),
    isOverdue: true,
    location: const ReportLocation(name: 'Room 204', building: 'Block B'),
    categoryName: 'IT & AV',
  ),
  ReportSummary(
    id: 'rep-2',
    referenceNumber: 'WSU-2026-000102',
    title: 'Broken door handle in study room',
    status: 'Resolved',
    priority: 'Normal',
    submittedAt: DateTime(2026, 12, 2, 14, 0),
    dueAt: DateTime(2026, 12, 5, 14, 0),
    isOverdue: false,
    location: const ReportLocation(name: 'Room 102', building: 'Library'),
    categoryName: 'Carpentry',
    hasFeedback: false,
  ),
];

void main() {
  group('DsTokens and shared components', () {
    test('light and dark themes expose distinct DsTokens extensions', () {
      final ThemeData light = buildAppTheme();
      final ThemeData dark = buildDarkAppTheme();

      final DsTokens? lightTokens = light.extension<DsTokens>();
      final DsTokens? darkTokens = dark.extension<DsTokens>();

      expect(lightTokens, isNotNull);
      expect(darkTokens, isNotNull);
      expect(lightTokens!.surfacePage, isNot(darkTokens!.surfacePage));
      expect(lightTokens.textPrimary, isNot(darkTokens.textPrimary));
      expect(lightTokens.actionPrimary, const Color(0xFF0F766E));
      expect(
        lightTokens.lerp(darkTokens, 0.5).surfacePage,
        Color.lerp(lightTokens.surfacePage, darkTokens.surfacePage, 0.5),
      );
    });

    testWidgets('StatusBadge and PriorityBadge render icon and text',
        (WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: buildAppTheme(),
          home: const Scaffold(
            body: Column(
              children: <Widget>[
                StatusBadge(status: 'InProgress', large: true),
                PriorityBadge(priority: 'Urgent'),
              ],
            ),
          ),
        ),
      );

      expect(find.text('In progress'), findsOneWidget);
      expect(find.text('Urgent priority'), findsOneWidget);
      expect(find.byIcon(statusIconFor('InProgress')), findsOneWidget);
      expect(find.byIcon(priorityIconFor('Urgent')), findsOneWidget);
    });

    testWidgets('ReportTile renders cleanly on narrow 320px viewport',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(
            size: Size(320, 640),
            disableAnimations: true,
          ),
          child: MaterialApp(
            theme: buildAppTheme(),
            home: Scaffold(
              body: Padding(
                padding: const EdgeInsets.all(16),
                child: ReportTile(report: _sampleReports.first, onTap: () {}),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('WSU-2026-000101'), findsOneWidget);
      expect(
        find.text('Projector lamp flickers in lecture hall'),
        findsOneWidget,
      );
      expect(find.textContaining('Overdue since'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('Student screens UI', () {
    testWidgets(
        'HomeScreen renders hero, asymmetric bento, and recent reports at 390x844',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        ProviderScope(
          overrides: <Override>[
            authControllerProvider.overrideWith(
              (Ref ref) => _FakeAuthController(
                AuthState(
                  status: AuthStatus.authenticated,
                  user: _studentUser,
                ),
              ),
            ),
            homeSummaryProvider.overrideWith(
              (Ref ref) async => HomeSummary(
                total: 6,
                open: 2,
                resolved: 4,
                recent: _sampleReports,
              ),
            ),
            feedbackPendingProvider.overrideWith(
              (Ref ref) async => <ReportSummary>[_sampleReports[1]],
            ),
            unreadBadgeProvider.overrideWith((Ref ref) async => 3),
          ],
          child: MediaQuery(
            data: const MediaQueryData(
              size: Size(390, 844),
              disableAnimations: true,
            ),
            child: MaterialApp(
              theme: buildAppTheme(),
              darkTheme: buildDarkAppTheme(),
              home: const HomeScreen(),
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('Scan room QR code'), findsOneWidget);
      expect(find.text('Report without QR code'), findsOneWidget);
      expect(find.text('Is your problem solved?'), findsOneWidget);
      expect(find.text('Open reports'), findsOneWidget);
      expect(find.text('Resolved'), findsWidgets);
      expect(find.text('Total'), findsOneWidget);
      expect(
        find.text('Projector lamp flickers in lecture hall'),
        findsOneWidget,
      );
      expect(find.text('3'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('ReportsScreen segmented filter updates filter state',
        (WidgetTester tester) async {
      late ProviderContainer container;
      await tester.pumpWidget(
        ProviderScope(
          overrides: <Override>[
            reportsProvider.overrideWith(
              (Ref ref) async => ReportPage(
                items: _sampleReports,
                total: _sampleReports.length,
                nextCursor: null,
              ),
            ),
          ],
          child: Consumer(
            builder: (BuildContext context, WidgetRef ref, Widget? child) {
              container = ProviderScope.containerOf(context);
              return MaterialApp(
                theme: buildDarkAppTheme(),
                home: const ReportsScreen(),
              );
            },
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('All'), findsOneWidget);
      expect(find.text('Open'), findsOneWidget);
      expect(find.text('Resolved'), findsWidgets);
      expect(find.text('2 reports'), findsOneWidget);

      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      expect(container.read(reportFilterProvider), ReportFilter.open);
    });

    testWidgets('AlertsScreen renders unread banner and notification card',
        (WidgetTester tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: <Override>[
            inboxProvider.overrideWith(
              () => _FakeInboxNotifier(
                InboxState(
                  unread: 1,
                  items: <AppNotification>[
                    AppNotification(
                      id: 'n-1',
                      type: 'ReportAssigned',
                      title: 'Technician assigned',
                      body: 'Your report in Block B Room 204 has been assigned.',
                      reportId: 'rep-1',
                      reportReference: 'WSU-2026-000101',
                      isRead: false,
                      createdAt:
                          DateTime.now().subtract(const Duration(minutes: 10)),
                    ),
                  ],
                ),
              ),
            ),
          ],
          child: MaterialApp(
            theme: buildAppTheme(),
            home: const AlertsScreen(),
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('1 unread alert'), findsOneWidget);
      expect(find.text('Technician assigned'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('ProfileScreen switches themeModeProvider across Auto/Light/Dark',
        (WidgetTester tester) async {
      late ProviderContainer container;
      await tester.pumpWidget(
        ProviderScope(
          overrides: <Override>[
            authControllerProvider.overrideWith(
              (Ref ref) => _FakeAuthController(
                AuthState(
                  status: AuthStatus.authenticated,
                  user: _studentUser,
                ),
              ),
            ),
          ],
          child: Consumer(
            builder: (BuildContext context, WidgetRef ref, Widget? child) {
              container = ProviderScope.containerOf(context);
              return MaterialApp(
                theme: buildAppTheme(),
                darkTheme: buildDarkAppTheme(),
                themeMode: ref.watch(themeModeProvider),
                home: const ProfileScreen(),
              );
            },
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('Abebe Kebede'), findsOneWidget);
      expect(find.text('Appearance'), findsOneWidget);

      await tester.tap(find.text('Dark'));
      await tester.pumpAndSettle();
      expect(container.read(themeModeProvider), ThemeMode.dark);

      await tester.tap(find.text('Light'));
      await tester.pumpAndSettle();
      expect(container.read(themeModeProvider), ThemeMode.light);
    });

    testWidgets('LoginScreen and SplashScreen render cleanly',
        (WidgetTester tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: <Override>[
            authControllerProvider.overrideWith(
              (Ref ref) => _FakeAuthController(
                const AuthState(status: AuthStatus.unauthenticated),
              ),
            ),
          ],
          child: MaterialApp(
            theme: buildAppTheme(),
            home: const LoginScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Sign in to UniFix'), findsOneWidget);
      expect(find.text('Sign in'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(
        MaterialApp(
          theme: buildAppTheme(),
          home: const SplashScreen(),
        ),
      );
      await tester.pump();
      expect(find.text('UniFix'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
