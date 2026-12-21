import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:unifix_mobile/core/api/api_client.dart';
import 'package:unifix_mobile/core/api/api_exception.dart';
import 'package:unifix_mobile/core/api/token_store.dart';
import 'package:unifix_mobile/core/storage/dashboard_cache.dart';
import 'package:unifix_mobile/core/theme.dart';
import 'package:unifix_mobile/features/reports/reports_screen.dart';
import 'package:unifix_mobile/models/report.dart';
import 'package:unifix_mobile/models/technician.dart';
import 'package:unifix_mobile/models/user.dart';
import 'package:unifix_mobile/providers/auth_providers.dart';
import 'package:unifix_mobile/providers/report_providers.dart';

User _user({String id = '1', String campus = 'WSU', String role = 'Student'}) =>
    User(
      id: id,
      fullName: 'Test',
      email: 'test@example.com',
      roles: [role],
      university: University(name: 'Test University', code: campus),
    );

class _Auth extends AuthController {
  _Auth(super.api, User user) {
    state = AuthState(status: AuthStatus.authenticated, user: user);
  }
}

class _Api extends ApiClient {
  _Api(TokenStore tokens) : super(tokenStore: tokens);
  Completer<ReportPage> response = Completer();
  @override
  Future<ReportPage> reports({
    int limit = 25,
    String? cursor,
    List<String> statuses = const [],
  }) => response.future;
  @override
  Future<AssignmentPage> assignments({
    required String status,
    int limit = 25,
    String? cursor,
  }) async => AssignmentPage.fromJson({
    'total': 1,
    'items': [
      {
        'reportId': 'job',
        'title': status,
        'rowVersion': 'internal',
        'hasFeedback': true,
        'feedbackRating': 4,
      },
    ],
  });
}

ReportPage _page(String title) => ReportPage.fromJson({
  'total': 1,
  'items': [
    {
      'id': 'r',
      'title': title,
      'referenceNumber': 'WSU-12',
      'status': 'Submitted',
      'location': {'name': '101', 'building': 'Library'},
    },
  ],
});

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const storage = FlutterSecureStorage();
  late TokenStore tokens;
  late DashboardCache cache;
  late _Api api;
  final user = _user();

  setUp(() {
    FlutterSecureStorage.setMockInitialValues({});
    tokens = TokenStore(storage: storage);
    cache = tokens.dashboardCache;
    api = _Api(tokens);
  });

  test(
    'Only the original account, campus, role and slot can read a saved page',
    () async {
      await cache.writer(user, CacheSlot.home)({'total': 3});
      final restarted = DashboardCache(storage);
      expect((await restarted.read(user, CacheSlot.home))?.body['total'], 3);
      for (final other in [
        _user(id: '2'),
        _user(campus: 'DU'),
        _user(role: 'Technician'),
      ]) {
        expect(await restarted.read(other, CacheSlot.home), isNull);
      }
      expect(await restarted.read(user, CacheSlot.openReports), isNull);
    },
  );

  test('Expired and damaged entries are ignored', () async {
    await cache.writer(user, CacheSlot.tasks)({'items': []});
    final entry = (await storage.readAll()).entries.single;
    final parsed = jsonDecode(entry.value) as Map<String, dynamic>;
    parsed['savedAt'] = DateTime.now()
        .subtract(const Duration(hours: 25))
        .toIso8601String();
    await storage.write(key: entry.key, value: jsonEncode(parsed));
    expect(await cache.read(user, CacheSlot.tasks), isNull);
    await storage.write(key: entry.key, value: 'invalid');
    expect(await cache.read(user, CacheSlot.tasks), isNull);
  });

  test('Session cleanup also prevents late writes', () async {
    final lateWrite = cache.writer(user, CacheSlot.home);
    unawaited(lateWrite({'total': 2}));
    await tokens.clear();
    await lateWrite({'total': 3});
    expect(await storage.readAll(), isEmpty);
  });

  test(
    'Active tasks and history persist separately without work revision data',
    () async {
      final tech = _user(role: 'Technician');
      final container = ProviderContainer(
        overrides: [
          authControllerProvider.overrideWith((_) => _Auth(api, tech)),
          apiClientProvider.overrideWith((_) => api),
          tokenStoreProvider.overrideWithValue(tokens),
        ],
      );
      addTearDown(container.dispose);
      for (final tab in TechnicianTaskTab.values) {
        await container.read(assignmentsProvider(tab).future);
      }
      for (final tab in TechnicianTaskTab.values) {
        final saved = await cache.read(tech, tab.cacheSlot);
        expect(saved, isNotNull);
        expect(jsonEncode(saved!.body), isNot(contains('rowVersion')));
        final job = AssignmentPage.fromJson(saved.body).items.single;
        expect(job.title, tab.apiStatus);
        expect(job.feedbackRating, 4);
      }
    },
  );

  test(
    'Home totals and recent summaries survive reopening the cache',
    () async {
      final container = ProviderContainer(
        overrides: [
          authControllerProvider.overrideWith((_) => _Auth(api, user)),
          apiClientProvider.overrideWith((_) => api),
          tokenStoreProvider.overrideWithValue(tokens),
        ],
      );
      addTearDown(container.dispose);
      api.response.complete(_page('Broken light'));
      await container.read(homeSummaryProvider.future);
      await cache.read(user, CacheSlot.home);
      final saved = await DashboardCache(storage).read(user, CacheSlot.home);
      final summary = HomeSummary.fromCache(saved!.body);
      expect(summary.total, 1);
      expect(summary.open, 1);
      expect(summary.recent.single.title, 'Broken light');
      expect(summary.recent.single.location.building, 'Library');
    },
  );

  testWidgets(
    'Saved reports show while updating and offline, then live data replaces them',
    (tester) async {
      // Keep pending network and storage futures on the widget test clock.
      final tokens = TokenStore(storage: storage);
      final api = _Api(tokens);
      Future<void> open() async {
        await tester.pumpWidget(
          ProviderScope(
            key: UniqueKey(),
            overrides: [
              authControllerProvider.overrideWith((_) => _Auth(api, user)),
              apiClientProvider.overrideWith((_) => api),
              tokenStoreProvider.overrideWithValue(tokens),
            ],
            child: MaterialApp(
              theme: buildAppTheme(),
              home: const ReportsScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();
      }

      api.response.complete(_page('First report'));
      await open();
      expect(find.text('First report'), findsOneWidget);
      api.response = Completer();
      await open();
      expect(find.text('First report'), findsOneWidget);
      expect(find.textContaining('Updating'), findsOneWidget);
      api.response.completeError(
        ApiException(message: 'Offline', isNetwork: true),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('Offline'), findsOneWidget);
      expect(find.text('First report'), findsOneWidget);
      api.response = Completer()..complete(_page('Latest report'));
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
      expect(find.text('Latest report'), findsOneWidget);
      expect(find.text('First report'), findsNothing);
      api.response = Completer();
      await open();
      api.response.completeError(
        ApiException(message: 'Denied', statusCode: 403),
      );
      await tester.pumpAndSettle();
      expect(find.text('Latest report'), findsNothing);
      expect(find.text('Denied'), findsOneWidget);
    },
  );
}
