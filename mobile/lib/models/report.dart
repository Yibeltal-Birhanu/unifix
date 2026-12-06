class ReportLocation {
  const ReportLocation({
    required this.name,
    required this.building,
    this.id,
    this.code,
  });

  final String? id;
  final String name;
  final String building;
  final String? code;

  String get display => building.isEmpty ? name : '$building · $name';

  factory ReportLocation.fromJson(Map<String, dynamic> json) {
    final Object? rawBuilding = json['building'];
    String building = '';
    if (rawBuilding is Map<String, dynamic>) {
      building = rawBuilding['name'] as String? ?? '';
    } else if (rawBuilding is String) {
      building = rawBuilding;
    }
    return ReportLocation(
      id: json['id'] as String?,
      name: json['name'] as String? ?? 'Unknown location',
      building: building,
      code: json['code'] as String?,
    );
  }
}

class ReportSummary {
  const ReportSummary({
    required this.id,
    required this.referenceNumber,
    required this.title,
    required this.status,
    required this.priority,
    required this.submittedAt,
    required this.dueAt,
    required this.isOverdue,
    required this.location,
    required this.categoryName,
    this.hasFeedback = false,
    this.feedbackRating,
  });

  final String id;
  final String referenceNumber;
  final String title;
  final String status;
  final String priority;
  final DateTime? submittedAt;
  final DateTime? dueAt;
  final bool isOverdue;
  final ReportLocation location;
  final String categoryName;

  /// True once the reporter has answered "Is the problem solved?".
  final bool hasFeedback;
  final int? feedbackRating;

  factory ReportSummary.fromJson(Map<String, dynamic> json) {
    return ReportSummary(
      id: json['id'] as String? ?? '',
      referenceNumber: json['referenceNumber'] as String? ?? '',
      title: json['title'] as String? ?? 'Report',
      status: json['status'] as String? ?? 'Submitted',
      priority: json['priority'] as String? ?? 'Normal',
      submittedAt: DateTime.tryParse(json['submittedAt'] as String? ?? '')?.toLocal(),
      dueAt: DateTime.tryParse(json['dueAt'] as String? ?? '')?.toLocal(),
      isOverdue: json['isOverdue'] as bool? ?? false,
      location: ReportLocation.fromJson(
        (json['location'] as Map<String, dynamic>?) ?? const <String, dynamic>{},
      ),
      categoryName: ((json['category'] as Map<String, dynamic>?) ?? const <String, dynamic>{})[
              'name'] as String? ??
          'General',
      hasFeedback: json['hasFeedback'] as bool? ?? false,
      feedbackRating: (json['feedbackRating'] as num?)?.toInt(),
    );
  }
}

class ReportMedia {
  const ReportMedia({
    required this.id,
    required this.url,
    required this.kind,
    this.contentType,
    this.uploadedByMe = false,
  });

  final String id;
  final String url;
  final String kind;
  final String? contentType;

  /// True only for photos the signed-in user uploaded. The submit endpoint
  /// accepts completion evidence from the current technician, never a
  /// colleague's photo from an earlier visit.
  final bool uploadedByMe;

  factory ReportMedia.fromJson(Map<String, dynamic> json) {
    return ReportMedia(
      id: json['id'] as String? ?? '',
      url: json['url'] as String? ?? '',
      kind: json['kind'] as String? ?? 'Problem',
      contentType: json['contentType'] as String?,
      uploadedByMe: json['uploadedByMe'] as bool? ?? false,
    );
  }
}

class ReportTimelineEntry {
  const ReportTimelineEntry({
    required this.at,
    required this.oldStatus,
    required this.newStatus,
    required this.by,
    required this.note,
  });

  final DateTime? at;
  final String? oldStatus;
  final String newStatus;
  final String by;
  final String? note;

  factory ReportTimelineEntry.fromJson(Map<String, dynamic> json) {
    return ReportTimelineEntry(
      at: DateTime.tryParse(json['at'] as String? ?? '')?.toLocal(),
      oldStatus: json['oldStatus'] as String?,
      newStatus: json['newStatus'] as String? ?? 'Submitted',
      by: json['by'] as String? ?? 'UniFix',
      note: json['note'] as String?,
    );
  }
}

class ReportFeedback {
  const ReportFeedback({
    required this.rating,
    required this.createdAt,
    this.comment,
  });

  final int rating;
  final String? comment;
  final DateTime? createdAt;

  factory ReportFeedback.fromJson(Map<String, dynamic> json) {
    return ReportFeedback(
      rating: (json['rating'] as num?)?.toInt() ?? 0,
      comment: json['comment'] as String?,
      createdAt: DateTime.tryParse(json['createdAt'] as String? ?? '')?.toLocal(),
    );
  }
}

class ReportDetail extends ReportSummary {
  const ReportDetail({
    required super.id,
    required super.referenceNumber,
    required super.title,
    required super.status,
    required super.priority,
    required super.submittedAt,
    required super.dueAt,
    required super.isOverdue,
    required super.location,
    required super.categoryName,
    required this.description,
    required this.media,
    required this.timeline,
    required this.rowVersion,
    this.resolvedAt,
    this.feedback,
  });

  final String description;
  final List<ReportMedia> media;
  final List<ReportTimelineEntry> timeline;
  final String rowVersion;
  final DateTime? resolvedAt;
  final ReportFeedback? feedback;

  factory ReportDetail.fromJson(Map<String, dynamic> json) {
    final ReportSummary summary = ReportSummary.fromJson(json);
    return ReportDetail(
      id: summary.id,
      referenceNumber: summary.referenceNumber,
      title: summary.title,
      status: summary.status,
      priority: summary.priority,
      submittedAt: summary.submittedAt,
      dueAt: summary.dueAt,
      isOverdue: summary.isOverdue,
      location: summary.location,
      categoryName: summary.categoryName,
      description: json['description'] as String? ?? '',
      rowVersion: json['rowVersion']?.toString() ?? '',
      resolvedAt: DateTime.tryParse(json['resolvedAt'] as String? ?? '')?.toLocal(),
      media: (json['media'] as List<dynamic>? ?? const <dynamic>[])
          .whereType<Map<String, dynamic>>()
          .map(ReportMedia.fromJson)
          .toList(growable: false),
      timeline: (json['timeline'] as List<dynamic>? ?? const <dynamic>[])
          .whereType<Map<String, dynamic>>()
          .map(ReportTimelineEntry.fromJson)
          .toList(growable: false),
      feedback: json['feedback'] is Map<String, dynamic>
          ? ReportFeedback.fromJson(json['feedback'] as Map<String, dynamic>)
          : null,
    );
  }
}

class ReportPage {
  const ReportPage({
    required this.items,
    required this.nextCursor,
    required this.total,
  });

  final List<ReportSummary> items;
  final String? nextCursor;
  final int total;

  factory ReportPage.fromJson(Map<String, dynamic> json) {
    final List<ReportSummary> items =
        (json['items'] as List<dynamic>? ?? const <dynamic>[])
            .whereType<Map<String, dynamic>>()
            .map(ReportSummary.fromJson)
            .toList(growable: false);
    return ReportPage(
      items: items,
      nextCursor: json['nextCursor'] as String?,
      total: (json['total'] as num?)?.toInt() ?? items.length,
    );
  }
}

class CreatedReport {
  const CreatedReport({
    required this.id,
    required this.referenceNumber,
    required this.status,
    required this.priority,
  });

  final String id;
  final String referenceNumber;
  final String status;
  final String priority;

  factory CreatedReport.fromJson(Map<String, dynamic> json) {
    return CreatedReport(
      id: json['id'] as String? ?? '',
      referenceNumber: json['referenceNumber'] as String? ?? '',
      status: json['status'] as String? ?? 'Submitted',
      priority: json['priority'] as String? ?? 'Normal',
    );
  }
}
