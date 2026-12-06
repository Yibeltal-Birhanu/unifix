/// A task as the technician sees it. The report id is always the navigation key;
/// [assignmentId] can be empty for seeded reports without an explicit row.
class AssignmentItem {
  const AssignmentItem({
    required this.assignmentId,
    required this.reportId,
    required this.referenceNumber,
    required this.title,
    required this.status,
    required this.priority,
    required this.dueAt,
    required this.isOverdue,
    required this.locationName,
    required this.buildingName,
    required this.categoryName,
    required this.assignedAt,
    required this.acceptedAt,
    required this.rowVersion,
    this.hasFeedback = false,
    this.feedbackRating,
  });

  final String assignmentId;
  final String reportId;
  final String referenceNumber;
  final String title;
  final String status;
  final String priority;
  final DateTime? dueAt;
  final bool isOverdue;
  final String locationName;
  final String buildingName;
  final String categoryName;
  final DateTime? assignedAt;
  final DateTime? acceptedAt;
  final String rowVersion;
  final bool hasFeedback;
  final int? feedbackRating;

  String get locationDisplay =>
      buildingName.isEmpty ? locationName : '$buildingName · $locationName';

  factory AssignmentItem.fromJson(Map<String, dynamic> json) {
    return AssignmentItem(
      assignmentId: json['assignmentId']?.toString() ?? '',
      reportId: json['reportId']?.toString() ?? '',
      referenceNumber: json['referenceNumber'] as String? ?? '',
      title: json['title'] as String? ?? 'Task',
      status: json['status'] as String? ?? 'Assigned',
      priority: json['priority'] as String? ?? 'Normal',
      dueAt: DateTime.tryParse(json['dueAt'] as String? ?? '')?.toLocal(),
      isOverdue: json['isOverdue'] as bool? ?? false,
      locationName: json['locationName'] as String? ?? 'Unknown location',
      buildingName: json['buildingName'] as String? ?? '',
      categoryName: json['categoryName'] as String? ?? 'General',
      assignedAt: DateTime.tryParse(json['assignedAt'] as String? ?? '')?.toLocal(),
      acceptedAt: DateTime.tryParse(json['acceptedAt'] as String? ?? '')?.toLocal(),
      rowVersion: json['rowVersion']?.toString() ?? '',
      hasFeedback: json['hasFeedback'] as bool? ?? false,
      feedbackRating: (json['feedbackRating'] as num?)?.toInt(),
    );
  }
}

class AssignmentPage {
  const AssignmentPage({
    required this.items,
    required this.nextCursor,
    required this.total,
  });

  final List<AssignmentItem> items;
  final String? nextCursor;
  final int total;

  factory AssignmentPage.fromJson(Map<String, dynamic> json) {
    final List<AssignmentItem> items =
        (json['items'] as List<dynamic>? ?? const <dynamic>[])
            .whereType<Map<String, dynamic>>()
            .map(AssignmentItem.fromJson)
            .toList(growable: false);
    return AssignmentPage(
      items: items,
      nextCursor: json['nextCursor'] as String?,
      total: (json['total'] as num?)?.toInt() ?? items.length,
    );
  }
}

/// Internal technician work log entry. Students never receive these records.
class WorkUpdateItem {
  const WorkUpdateItem({
    required this.id,
    required this.type,
    required this.description,
    required this.statusFrom,
    required this.statusTo,
    required this.minutesSpent,
    required this.createdAt,
    required this.authorName,
  });

  final String id;
  final String type;
  final String description;
  final String? statusFrom;
  final String? statusTo;
  final int? minutesSpent;
  final DateTime createdAt;
  final String authorName;

  factory WorkUpdateItem.fromJson(Map<String, dynamic> json) {
    return WorkUpdateItem(
      id: json['id']?.toString() ?? '',
      type: json['type'] as String? ?? 'Note',
      description: json['description'] as String? ?? '',
      statusFrom: json['statusFrom'] as String?,
      statusTo: json['statusTo'] as String?,
      minutesSpent: (json['minutesSpent'] as num?)?.toInt(),
      createdAt: DateTime.tryParse(json['createdAt'] as String? ?? '')?.toLocal() ??
          DateTime.now(),
      authorName:
          ((json['author'] as Map<String, dynamic>?) ?? const <String, dynamic>{})[
                  'fullName'] as String? ??
              'Technician',
    );
  }
}

class MediaUpload {
  const MediaUpload({required this.id, required this.kind, required this.url});

  final String id;
  final String kind;
  final String url;

  factory MediaUpload.fromJson(Map<String, dynamic> json) {
    return MediaUpload(
      id: json['id']?.toString() ?? '',
      kind: json['kind'] as String? ?? 'Completion',
      url: json['url'] as String? ?? '',
    );
  }
}
