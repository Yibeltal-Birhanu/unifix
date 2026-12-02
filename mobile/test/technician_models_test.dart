import 'package:flutter_test/flutter_test.dart';
import 'package:unifix_mobile/core/router.dart';
import 'package:unifix_mobile/models/technician.dart';
import 'package:unifix_mobile/models/user.dart';
import 'package:unifix_mobile/providers/auth_providers.dart';

User _user(List<String> roles) => User(
      id: 'user-1',
      fullName: 'Test User',
      email: 'test@example.edu',
      roles: roles,
      university: const University(name: 'Test University', code: 'TU'),
    );

AuthState _auth(List<String> roles) =>
    AuthState(status: AuthStatus.authenticated, user: _user(roles));

void main() {
  group('role-aware home routing', () {
    test('technicians land on My Tasks', () {
      expect(homeLocationFor(_auth(const <String>['Technician'])), '/tasks');
    });

    test('students land on Home', () {
      expect(homeLocationFor(_auth(const <String>['Student'])), '/home');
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
}
