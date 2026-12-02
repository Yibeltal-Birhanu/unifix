import 'package:flutter_test/flutter_test.dart';
import 'package:unifix_mobile/core/utils/status_labels.dart';

void main() {
  group('status presentation', () {
    const List<String> apiStatuses = <String>[
      'Submitted',
      'UnderReview',
      'Assigned',
      'InProgress',
      'OnHold',
      'PendingVerification',
      'Resolved',
      'Rejected',
      'Reopened',
      'Withdrawn',
    ];

    test('every API status has a label, colour and student explanation', () {
      for (final String status in apiStatuses) {
        expect(statusLabels.containsKey(status), isTrue,
            reason: 'Missing presentation for $status');
        final StatusInfo info = statusLabels[status]!;
        expect(info.label.trim(), isNotEmpty, reason: 'Empty label for $status');
        expect(info.explanation.trim(), isNotEmpty,
            reason: 'Empty explanation for $status');
      }
    });

    test('the map contains no status outside the documented vocabulary', () {
      expect(statusLabels.keys.toSet(), apiStatuses.toSet());
    });

    test('unknown statuses never leak the raw value', () {
      final StatusInfo info = statusInfoFor('SomeFutureStatus');
      expect(info.label, isNot(contains('SomeFutureStatus')));
      expect(info.explanation, isNotEmpty);
    });

    test('priority wording avoids raw enum presentation', () {
      expect(priorityDescription('Normal'), 'Normal · usually fixed in 3 days');
      expect(priorityDescription('Urgent'), 'Urgent · usually fixed in 4 hours');
      expect(priorityInfoFor('Unknown').label, 'Normal');
    });
  });
}
