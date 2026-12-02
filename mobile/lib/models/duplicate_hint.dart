/// Non-blocking warning from `GET /reports/duplicate-hint`.
class DuplicateHint {
  const DuplicateHint({
    required this.hasOpenReport,
    required this.openCount,
    this.latestReferenceNumber,
    this.latestSubmittedAt,
  });

  final bool hasOpenReport;
  final int openCount;
  final String? latestReferenceNumber;
  final DateTime? latestSubmittedAt;

  factory DuplicateHint.fromJson(Map<String, dynamic> json) => DuplicateHint(
        hasOpenReport: json['hasOpenReport'] as bool? ?? false,
        openCount: json['openCount'] as int? ?? 0,
        latestReferenceNumber: json['latestReferenceNumber'] as String?,
        latestSubmittedAt: json['latestSubmittedAt'] == null
            ? null
            : DateTime.tryParse(json['latestSubmittedAt'] as String),
      );
}
