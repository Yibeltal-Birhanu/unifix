import 'package:flutter_test/flutter_test.dart';
import 'package:unifix_mobile/core/utils/status_labels.dart';

void main() {
  group('canReporterReopen', () {
    final DateTime resolvedAt = DateTime(2026, 12, 1, 10);

    test('offers reopen on a fresh Resolved report', () {
      expect(
        canReporterReopen(
          status: 'Resolved',
          resolvedAt: resolvedAt,
          now: resolvedAt.add(const Duration(days: 3)),
        ),
        isTrue,
      );
    });

    test('never offers reopen for any other status', () {
      for (final String status in <String>[
        'Submitted',
        'UnderReview',
        'Assigned',
        'InProgress',
        'OnHold',
        'PendingVerification',
        'Reopened',
        'Rejected',
        'Withdrawn',
      ]) {
        expect(
          canReporterReopen(status: status, resolvedAt: resolvedAt),
          isFalse,
          reason: status,
        );
      }
    });

    test('refuses once the 14-day window has passed', () {
      expect(
        canReporterReopen(
          status: 'Resolved',
          resolvedAt: resolvedAt,
          now: resolvedAt.add(const Duration(days: 14, seconds: 1)),
        ),
        isFalse,
      );
    });

    test('accepts the last moment inside the window', () {
      expect(
        canReporterReopen(
          status: 'Resolved',
          resolvedAt: resolvedAt,
          now: resolvedAt.add(const Duration(days: 14)),
        ),
        isTrue,
      );
    });

    test('refuses when the resolve timestamp is missing', () {
      expect(
        canReporterReopen(status: 'Resolved', resolvedAt: null),
        isFalse,
      );
    });
  });

  group('reopenDaysLeft', () {
    final DateTime resolvedAt = DateTime(2026, 12, 1, 10);

    test('counts down across the window', () {
      expect(
        reopenDaysLeft(
          resolvedAt: resolvedAt,
          now: resolvedAt.add(const Duration(days: 1)),
        ),
        13,
      );
    });

    test('never goes negative', () {
      expect(
        reopenDaysLeft(
          resolvedAt: resolvedAt,
          now: resolvedAt.add(const Duration(days: 40)),
        ),
        0,
      );
    });

    test('is zero without a resolve timestamp', () {
      expect(reopenDaysLeft(resolvedAt: null), 0);
    });
  });
}
