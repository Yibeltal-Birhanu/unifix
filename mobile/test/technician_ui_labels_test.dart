import 'package:flutter_test/flutter_test.dart';
import 'package:unifix_mobile/core/utils/formatters.dart';
import 'package:unifix_mobile/core/utils/status_labels.dart';
import 'package:unifix_mobile/models/report.dart';

void main() {
  group('completion evidence ownership', () {
    test('a photo uploaded by the signed-in technician is usable evidence', () {
      final ReportMedia media = ReportMedia.fromJson(<String, dynamic>{
        'id': 'media-1',
        'url': '/media/1',
        'kind': 'Completion',
        'contentType': 'image/jpeg',
        'uploadedByMe': true,
      });

      expect(media.uploadedByMe, isTrue);
      expect(media.kind, 'Completion');
    });

    test('a colleague\'s photo is never treated as this technician\'s evidence', () {
      final ReportMedia foreign = ReportMedia.fromJson(<String, dynamic>{
        'id': 'media-2',
        'url': '/media/2',
        'kind': 'Completion',
      });

      expect(foreign.uploadedByMe, isFalse);
    });
  });

  group('technician next step', () {
    const List<String> actionable = <String>[
      'Assigned',
      'InProgress',
      'OnHold',
      'PendingVerification',
      'Resolved',
      'Rejected',
      'Reopened',
    ];

    test('every actionable status tells the technician what to do next', () {
      for (final String status in actionable) {
        expect(technicianNextStepFor(status).trim(), isNotEmpty,
            reason: 'Missing next step for $status');
      }
    });

    test('unknown statuses fall back to a safe instruction', () {
      expect(technicianNextStepFor('SomethingNew'), isNotEmpty);
    });
  });

  group('deadline badges', () {
    test('overdue tasks keep the deadline visible', () {
      final DateTime due = DateTime(2026, 12, 2);
      expect(dueBadgeLabel(due, isOverdue: true), contains('Overdue'));
    });

    test('a missing deadline says so instead of throwing', () {
      expect(dueBadgeLabel(null, isOverdue: false), 'No due date');
    });
  });
}
