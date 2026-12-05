import 'package:flutter_test/flutter_test.dart';
import 'package:unifix_mobile/models/notification.dart';

void main() {
  group('AppNotification', () {
    test('parses a report-linked inbox row', () {
      final AppNotification item = AppNotification.fromJson(<String, dynamic>{
        'id': '1001',
        'type': 'ReportResolved',
        'title': 'Your report was resolved',
        'body': 'WSU-2026-000003: Projector does not turn on',
        'reportId': 'abc-123',
        'reportReference': 'WSU-2026-000003',
        'isRead': false,
        'createdAt': '2026-12-05T09:30:00Z',
      });

      expect(item.opensReport, isTrue);
      expect(item.isRead, isFalse);
      expect(item.reportReference, 'WSU-2026-000003');
      expect(item.createdAt.isUtc, isFalse); // converted to local time
    });

    test('a row without a report does not navigate', () {
      final AppNotification item = AppNotification.fromJson(<String, dynamic>{
        'id': '1002',
        'type': 'StatusChanged',
        'title': 'Update',
        'body': 'Something changed',
        'isRead': true,
        'createdAt': '2026-12-05T09:30:00Z',
      });

      expect(item.opensReport, isFalse);
      expect(item.reportId, isEmpty);
      expect(item.isRead, isTrue);
    });

    test('missing fields fall back instead of throwing', () {
      final AppNotification item =
          AppNotification.fromJson(<String, dynamic>{});

      expect(item.id, isEmpty);
      expect(item.type, 'StatusChanged');
      expect(item.title, 'Update');
      expect(item.isRead, isFalse);
      expect(item.opensReport, isFalse);
    });
  });

  group('NotificationPage', () {
    test('keeps the cursor for the next page', () {
      final NotificationPage page =
          NotificationPage.fromJson(<String, dynamic>{
        'items': <dynamic>[
          <String, dynamic>{
            'id': '1',
            'type': 'ReportAssigned',
            'title': 'New task',
            'body': 'b',
            'isRead': false,
            'createdAt': '2026-12-05T09:30:00Z',
          },
        ],
        'nextCursor': 'abc',
        'total': 42,
      });

      expect(page.items, hasLength(1));
      expect(page.nextCursor, 'abc');
      expect(page.total, 42);
    });

    test('a malformed response yields an empty page', () {
      final NotificationPage page =
          NotificationPage.fromJson(<String, dynamic>{'items': 'nope'});

      expect(page.items, isEmpty);
      expect(page.nextCursor, isNull);
      expect(page.total, 0);
    });
  });
}
