import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:unifix_mobile/core/api/api_client.dart';
import 'package:unifix_mobile/core/api/token_store.dart';
import 'package:unifix_mobile/core/router.dart';
import 'package:unifix_mobile/core/theme.dart';
import 'package:unifix_mobile/features/reports/report_detail_screen.dart';
import 'package:unifix_mobile/features/technician/tasks_screen.dart';
import 'package:unifix_mobile/models/report.dart';
import 'package:unifix_mobile/models/technician.dart';
import 'package:unifix_mobile/models/user.dart';
import 'package:unifix_mobile/providers/auth_providers.dart';
import 'package:unifix_mobile/providers/report_providers.dart';

User _user(List<String> roles) => User(
      id: 'user-1',
      fullName: 'Test User',
      email: 'test@example.edu',
      roles: roles,
      university: const University(name: 'Test University', code: 'TU'),
    );

AuthState _auth(List<String> roles) =>
    AuthState(status: AuthStatus.authenticated, user: _user(roles));

class _FakeAuthController extends AuthController {
  _FakeAuthController(AuthState initial)
      : super(ApiClient(tokenStore: TokenStore())) {
    state = initial;
  }

  @override
  Future<void> init() async {}
}

void main() {
  group('role-aware home routing', () {
    test('technicians land on My Tasks', () {
      expect(homeLocationFor(_auth(const <String>['Technician'])), '/tasks');
    });

    test('students land on Home', () {
      expect(homeLocationFor(_auth(const <String>['Student'])), '/home');
    });

    test('teachers and community workers land on Home', () {
      expect(homeLocationFor(_auth(const <String>['Teacher'])), '/home');
      expect(homeLocationFor(_auth(const <String>['CommunityWorker'])), '/home');
    });

    test('a technician who also reports still lands on My Tasks', () {
      expect(
        homeLocationFor(_auth(const <String>['Technician', 'Teacher'])),
        '/tasks',
      );
    });

    test('admins are directed to the web-only notice', () {
      expect(homeLocationFor(_auth(const <String>['Admin'])), '/unsupported');
    });
  });

  group('assignment list parsing', () {
    test('keeps report and assignment ids distinct', () {
      final AssignmentPage page = AssignmentPage.fromJson(<String, dynamic>{
        'items': <dynamic>[
          <String, dynamic>{
            'assignmentId': 'assignment-1',
            'reportId': 'report-1',
            'referenceNumber': 'WSU-2026-000001',
            'title': 'Broken projector',
            'status': 'InProgress',
            'priority': 'High',
            'dueAt': '2026-11-30T09:00:00Z',
            'isOverdue': true,
            'locationName': 'Room 204',
            'buildingName': 'Block B',
            'categoryName': 'IT and Equipment',
            'assignedAt': '2026-11-25T10:00:00Z',
            'acceptedAt': null,
            'rowVersion': '123',
          },
        ],
        'nextCursor': null,
        'total': 1,
      });

      expect(page.items.single.assignmentId, 'assignment-1');
      expect(page.items.single.reportId, 'report-1');
      expect(page.items.single.locationDisplay, 'Block B · Room 204');
      expect(page.items.single.isOverdue, isTrue);
    });
  });

  group('work update parsing', () {
    test('shows hold reasons with the author name', () {
      final WorkUpdateItem item = WorkUpdateItem.fromJson(<String, dynamic>{
        'id': 'update-1',
        'type': 'Hold',
        'description': 'Waiting for a replacement part.',
        'statusFrom': 'InProgress',
        'statusTo': 'OnHold',
        'minutesSpent': null,
        'createdAt': '2026-11-29T08:00:00Z',
        'author': <String, dynamic>{'id': 'tech-1', 'fullName': 'Yohannes'},
      });

      expect(item.authorName, 'Yohannes');
      expect(item.statusTo, 'OnHold');
      expect(item.description, contains('replacement part'));
    });
  });

  group('technician feedback and student verification visibility', () {
    test('AssignmentPage parses feedback status and rating when present', () {
      final AssignmentPage page = AssignmentPage.fromJson(<String, dynamic>{
        'items': <dynamic>[
          <String, dynamic>{
            'assignmentId': 'assignment-2',
            'reportId': 'report-2',
            'referenceNumber': 'WSU-2026-000003',
            'title': 'Ceiling lights fixed',
            'status': 'Resolved',
            'priority': 'Normal',
            'dueAt': '2026-11-30T09:00:00Z',
            'isOverdue': false,
            'locationName': 'Room 101',
            'buildingName': 'Block A',
            'categoryName': 'Electrical',
            'assignedAt': '2026-11-25T10:00:00Z',
            'acceptedAt': '2026-11-25T11:00:00Z',
            'rowVersion': '456',
            'hasFeedback': true,
            'feedbackRating': 5,
          },
        ],
        'nextCursor': null,
        'total': 1,
      });

      expect(page.items.single.hasFeedback, isTrue);
      expect(page.items.single.feedbackRating, 5);
    });

    testWidgets('AssignmentTile shows verified rating and awaiting state',
        (WidgetTester tester) async {
      final AssignmentItem verifiedTask = AssignmentItem(
        assignmentId: 'a-1',
        reportId: 'r-1',
        referenceNumber: 'WSU-2026-000010',
        title: 'Fixed AC unit',
        status: 'Resolved',
        priority: 'Normal',
        dueAt: null,
        isOverdue: false,
        locationName: 'Room 101',
        buildingName: 'Block A',
        categoryName: 'HVAC',
        assignedAt: DateTime(2026, 12, 1),
        acceptedAt: DateTime(2026, 12, 1),
        rowVersion: '1',
        hasFeedback: true,
        feedbackRating: 4,
      );
      final AssignmentItem awaitingTask = AssignmentItem(
        assignmentId: 'a-2',
        reportId: 'r-2',
        referenceNumber: 'WSU-2026-000011',
        title: 'Replaced faucet',
        status: 'Resolved',
        priority: 'Normal',
        dueAt: null,
        isOverdue: false,
        locationName: 'Room 102',
        buildingName: 'Block A',
        categoryName: 'Plumbing',
        assignedAt: DateTime(2026, 12, 1),
        acceptedAt: DateTime(2026, 12, 1),
        rowVersion: '2',
        hasFeedback: false,
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: buildAppTheme(),
          home: Scaffold(
            body: Column(
              children: <Widget>[
                AssignmentTile(task: verifiedTask, onTap: () {}),
                AssignmentTile(task: awaitingTask, onTap: () {}),
              ],
            ),
          ),
        ),
      );

      expect(find.text('Student verified · 4/5'), findsOneWidget);
      expect(find.text('Awaiting student verification'), findsOneWidget);
    });

    testWidgets(
        'Technician ReportDetailScreen displays student verification and rating',
        (WidgetTester tester) async {
      final ReportDetail detail = ReportDetail(
        id: 'rep-1',
        referenceNumber: 'WSU-2026-000703',
        title: 'Two ceiling lights not working',
        status: 'Resolved',
        priority: 'Normal',
        submittedAt: DateTime(2026, 12, 1, 9, 0),
        dueAt: DateTime(2026, 12, 4, 9, 0),
        isOverdue: false,
        location: const ReportLocation(name: 'Room 101', building: 'Block A'),
        categoryName: 'Electrical',
        description: 'Flickering lights near whiteboard',
        media: const <ReportMedia>[],
        timeline: const <ReportTimelineEntry>[],
        rowVersion: '999',
        resolvedAt: DateTime(2026, 12, 2, 10, 0),
        feedback: ReportFeedback(
          rating: 5,
          comment: 'Lights were fixed the next morning. Very fast.',
          createdAt: DateTime(2026, 12, 2, 12, 0),
        ),
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: <Override>[
            authControllerProvider.overrideWith(
              (Ref ref) => _FakeAuthController(_auth(const <String>['Technician'])),
            ),
            reportDetailProvider('rep-1').overrideWith((Ref ref) async => detail),
            workUpdatesProvider('rep-1').overrideWith(
              (Ref ref) async => const <WorkUpdateItem>[],
            ),
          ],
          child: MediaQuery(
            data: const MediaQueryData(
              size: Size(430, 1200),
              disableAnimations: true,
            ),
            child: MaterialApp(
              theme: buildAppTheme(),
              home: const ReportDetailScreen(reportId: 'rep-1'),
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Student verification'),
        300,
        scrollable: find.byType(Scrollable).first,
      );

      expect(find.text('Student verification'), findsOneWidget);
      expect(find.text('Verified by student'), findsOneWidget);
      expect(find.text('5/5'), findsOneWidget);
      expect(
        find.text('“Lights were fixed the next morning. Very fast.”'),
        findsOneWidget,
      );
    });
  });
}
