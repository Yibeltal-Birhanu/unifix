import 'package:flutter_test/flutter_test.dart';
import 'package:unifix_mobile/core/storage/report_draft.dart';
import 'package:unifix_mobile/models/duplicate_hint.dart';

void main() {
  group('ReportDraft', () {
    test('keeps the idempotency key and photo paths across a restart', () {
      const ReportDraft original = ReportDraft(
        idempotencyKey: 'key-1234',
        token: 'UF-B204-X7K92',
        title: 'Projector is broken',
        description: 'The ceiling projector does not power on.',
        categoryId: 'cat-1',
        buildingId: 'bld-1',
        locationId: 'loc-1',
        priority: 'High',
        priorityTouched: true,
        photos: <String>['/tmp/photo.jpg'],
      );

      final ReportDraft restored = ReportDraft.fromJson(original.toJson());
      expect(restored.idempotencyKey, 'key-1234');
      expect(restored.token, 'UF-B204-X7K92');
      expect(restored.title, original.title);
      expect(restored.photos, <String>['/tmp/photo.jpg']);
      expect(restored.priorityTouched, isTrue);
    });

    test('malformed JSON does not crash the form', () {
      final ReportDraft restored = ReportDraft.fromJson(<String, dynamic>{
        'idempotencyKey': null,
        'photos': <dynamic>['/tmp/a.jpg', 7],
      });
      expect(restored.idempotencyKey, '');
      expect(restored.photos, <String>['/tmp/a.jpg', '7']);
    });
  });

  test('DuplicateHint parses the API warning', () {
    final DuplicateHint hint = DuplicateHint.fromJson(<String, dynamic>{
      'hasOpenReport': true,
      'openCount': 2,
      'latestReferenceNumber': 'WSU-2026-000124',
      'latestSubmittedAt': '2026-11-28T09:14:03Z',
    });
    expect(hint.hasOpenReport, isTrue);
    expect(hint.openCount, 2);
    expect(hint.latestReferenceNumber, 'WSU-2026-000124');
    expect(hint.latestSubmittedAt?.year, 2026);
  });
}
