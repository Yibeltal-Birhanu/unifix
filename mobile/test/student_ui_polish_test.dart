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

User _sampleStudent() => const User(
  id: 'stu-1',
  fullName: 'Abebe Bikila',
  email: 'abebe@wsu.edu.et',
  roles: <String>['Student'],
  university: University(
    id: 'u-1',
    name: 'Wolaita Sodo University',
    code: 'WSU',
  ),
);

List<ReportSummary> _sampleReports() => <ReportSummary>[
  ReportSummary(
    id: 'r-1',
    referenceNumber: 'WSU-2026-000123',
    title: 'Projector does not power on in lecture hall',
    status: 'InProgress',
    priority: 'High',
    submittedAt: DateTime(2026, 12, 1, 9, 30),
    dueAt: DateTime(2026, 12, 2, 9, 30),
    isOverdue: true,
    location: const ReportLocation(name: 'Room 204', building: 'Block B'),
    categoryName: 'Electrical',
  ),
  ReportSummary(
    id: 'r-2',
    referenceNumber: 'WSU-2026-000124',
    title: 'Broken door handle in study room',
    status: 'Resolved',
    priority: 'Normal',
    submittedAt: DateTime(2026, 11, 28, 14, 0),
    dueAt: DateTime(2026, 12, 1, 14, 0),
    isOverdue: false,
    location: const ReportLocation(name: 'Room 102', building: 'Library'),
    categoryName: 'Carpentry',
    hasFeedback: false,
  ),
];

Widget _wrapScreen({
  required Widget child,
  required List<Override> overrides,
  Size size = const Size(390, 844),
  bool dark = false,
}) {
  return ProviderScope(
    overrides: overrides,
    child: MediaQuery(
      data: MediaQueryData(size: size, disableAnimations: true),
      child: MaterialApp(
        theme: dark ? buildDarkAppTheme() : buildAppTheme(),
        home: child,
      ),
    ),
  );
}

void main() {
  group('design tokens and shared components', () {
    test(
      'buildAppTheme and buildDarkAppTheme register DsTokens ThemeExtension',
      () {
        final ThemeData light = buildAppTheme();
        final ThemeData dark = buildDarkAppTheme();
        final DsTokens? lightTokens = light.extension<DsTokens>();
        final DsTokens? darkTokens = dark.extension<DsTokens>();

        expect(lightTokens, isNotNull);
        expect(darkTokens, isNotNull);
        expect(lightTokens!.actionPrimary, AppColors.primary);
        expect(
          lightTokens.copyWith(surfacePage: Colors.white).surfacePage,
          Colors.white,
        );
        expect(
          lightTokens.lerp(darkTokens, 0.5).surfacePage,
          Color.lerp(lightTokens.surfacePage, darkTokens!.surfacePage, 0.5),
        );
      },
    );

    testWidgets('StatusBadge and PriorityBadge render icon and text', (
      WidgetTester tester,
    ) async {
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

    testWidgets('ReportTile renders cleanly on narrow 320px width', (
      WidgetTester tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(320, 640));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final ReportSummary report = _sampleReports().first;
      await tester.pumpWidget(
        _wrapScreen(
          size: const Size(320, 640),
          overrides: const <Override>[],
          child: Scaffold(
            body: Padding(
              padding: const EdgeInsets.all(16),
              child: ReportTile(report: report, onTap: () {}),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('WSU-2026-000123'), findsOneWidget);
      expect(
        find.text('Projector does not power on in lecture hall'),
        findsOneWidget,
      );
      expect(find.textContaining('Overdue since'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('student screens render without overflow or errors', () {
    late List<Override> baseOverrides;

    setUp(() {
      final User student = _sampleStudent();
      final List<ReportSummary> reports = _sampleReports();
      baseOverrides = <Override>[
        authControllerProvider.overrideWith(
          (_) => _FakeAuthController(
            AuthState(status: AuthStatus.authenticated, user: student),
          ),
        ),
        homeSummaryProvider.overrideWith(
          (_) async =>
              HomeSummary(total: 4, open: 2, resolved: 2, recent: reports),
        ),
        feedbackPendingProvider.overrideWith(
          (_) async => <ReportSummary>[reports[1]],
        ),
        unreadBadgeProvider.overrideWith((_) async => 3),
        reportsProvider.overrideWith(
          (_) async => ReportPage(
            items: reports,
            nextCursor: null,
            total: reports.length,
          ),
        ),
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
                  reportId: 'r-1',
                  reportReference: 'WSU-2026-000123',
                  isRead: false,
                  createdAt: DateTime.now().subtract(
                    const Duration(minutes: 12),
                  ),
                ),
              ],
            ),
          ),
        ),
      ];
    });

    testWidgets(
      'HomeScreen renders greeting, hero scan, asymmetric stats, and activity',
      (WidgetTester tester) async {
        await tester.binding.setSurfaceSize(const Size(390, 844));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        await tester.pumpWidget(
          _wrapScreen(overrides: baseOverrides, child: const HomeScreen()),
        );
        await tester.pumpAndSettle();

        expect(find.textContaining('Abebe'), findsOneWidget);
        expect(find.text('Scan room QR code'), findsOneWidget);
        expect(find.text('Report without QR code'), findsOneWidget);
        expect(find.text('Is your problem solved?'), findsOneWidget);
        expect(find.text('Open reports'), findsOneWidget);
        expect(find.text('Recent activity'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('ReportsScreen renders segmented filters and report cards', (
      WidgetTester tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        _wrapScreen(overrides: baseOverrides, child: const ReportsScreen()),
      );
      await tester.pumpAndSettle();

      expect(find.text('My reports'), findsOneWidget);
      expect(find.text('All'), findsOneWidget);
      expect(find.text('Open'), findsOneWidget);
      expect(find.text('Resolved'), findsWidgets);
      expect(find.text('2 reports'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'AlertsScreen renders unread banner and notification row in dark mode',
      (WidgetTester tester) async {
        await tester.binding.setSurfaceSize(const Size(390, 844));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        await tester.pumpWidget(
          _wrapScreen(
            overrides: baseOverrides,
            dark: true,
            child: const AlertsScreen(),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('1 unread alert'), findsOneWidget);
        expect(find.text('Technician assigned'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'ProfileScreen renders identity card, appearance, and sign out',
      (WidgetTester tester) async {
        await tester.binding.setSurfaceSize(const Size(390, 844));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        await tester.pumpWidget(
          _wrapScreen(overrides: baseOverrides, child: const ProfileScreen()),
        );
        await tester.pumpAndSettle();

        expect(find.text('Abebe Bikila'), findsOneWidget);
        expect(find.text('Appearance'), findsOneWidget);
        expect(find.text('Wolaita Sodo University'), findsOneWidget);
        await tester.scrollUntilVisible(find.text('Sign out'), 300);
        expect(find.text('Sign out'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('LoginScreen renders cleanly', (WidgetTester tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        _wrapScreen(
          overrides: <Override>[
            authControllerProvider.overrideWith(
              (_) => _FakeAuthController(
                const AuthState(status: AuthStatus.unauthenticated),
              ),
            ),
          ],
          child: const LoginScreen(),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Sign in to UniFix'), findsOneWidget);
      expect(find.widgetWithText(FilledButton, 'Sign in'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('SplashScreen renders cleanly', (WidgetTester tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        _wrapScreen(overrides: const <Override>[], child: const SplashScreen()),
      );
      await tester.pump();
      expect(find.text('UniFix'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
