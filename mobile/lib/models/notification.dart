/// One row of the signed-in user's notification inbox.
class AppNotification {
  const AppNotification({
    required this.id,
    required this.type,
    required this.title,
    required this.body,
    required this.reportId,
    required this.reportReference,
    required this.isRead,
    required this.createdAt,
  });

  final String id;
  final String type;
  final String title;
  final String body;

  /// Empty when the notification is not tied to a report.
  final String reportId;
  final String? reportReference;
  final bool isRead;
  final DateTime createdAt;

  /// Tapping opens the report detail when one is attached.
  bool get opensReport => reportId.isNotEmpty;

  factory AppNotification.fromJson(Map<String, dynamic> json) {
    final Object? reference = json['reportReference'];
    final Object? read = json['isRead'];
    return AppNotification(
      id: json['id']?.toString() ?? '',
      type: json['type']?.toString() ?? 'StatusChanged',
      title: json['title']?.toString() ?? 'Update',
      body: json['body']?.toString() ?? '',
      reportId: json['reportId']?.toString() ?? '',
      reportReference: reference is String ? reference : null,
      isRead: read is bool ? read : false,
      createdAt: DateTime.tryParse(json['createdAt']?.toString() ?? '')
              ?.toLocal() ??
          DateTime.now(),
    );
  }
}

class NotificationPage {
  const NotificationPage({
    required this.items,
    required this.nextCursor,
    required this.total,
  });

  final List<AppNotification> items;
  final String? nextCursor;
  final int total;

  factory NotificationPage.fromJson(Map<String, dynamic> json) {
    final Object? raw = json['items'];
    final List<AppNotification> items = raw is List
        ? raw
            .whereType<Map<String, dynamic>>()
            .map(AppNotification.fromJson)
            .toList(growable: false)
        : const <AppNotification>[];
    final Object? cursor = json['nextCursor'];
    return NotificationPage(
      items: items,
      nextCursor: cursor is String && cursor.isNotEmpty ? cursor : null,
      total: (json['total'] as num?)?.toInt() ?? items.length,
    );
  }
}
