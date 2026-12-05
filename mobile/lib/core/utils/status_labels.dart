import 'package:flutter/material.dart';

/// Single source of truth for status presentation (docs/screens.md §6.5).
///
/// Never render a raw API enum. Every label/colour/icon/explanation lives here
/// and is covered by `test/status_labels_test.dart`.
class StatusInfo {
  const StatusInfo({
    required this.label,
    required this.color,
    required this.backgroundColor,
    required this.borderColor,
    required this.icon,
    required this.explanation,
  });

  final String label;
  final Color color;
  final Color backgroundColor;
  final Color borderColor;
  final IconData icon;
  final String explanation;
}

const Map<String, StatusInfo> statusLabels = <String, StatusInfo>{
  'Submitted': StatusInfo(
    label: 'Submitted',
    color: Color(0xFF475569),
    backgroundColor: Color(0xFFF1F5F9),
    borderColor: Color(0xFFCBD5E1),
    icon: Icons.mark_email_read_outlined,
    explanation: 'Waiting for the maintenance office to review it.',
  ),
  'UnderReview': StatusInfo(
    label: 'Being reviewed',
    color: Color(0xFF1D4ED8),
    backgroundColor: Color(0xFFEFF6FF),
    borderColor: Color(0xFFBFDBFE),
    icon: Icons.manage_search_rounded,
    explanation: 'The office is deciding who should fix it.',
  ),
  'Assigned': StatusInfo(
    label: 'Assigned',
    color: Color(0xFF4338CA),
    backgroundColor: Color(0xFFEEF2FF),
    borderColor: Color(0xFFC7D2FE),
    icon: Icons.engineering_outlined,
    explanation: 'A technician has been given the job.',
  ),
  'InProgress': StatusInfo(
    label: 'In progress',
    color: Color(0xFFB45309),
    backgroundColor: Color(0xFFFFFBEB),
    borderColor: Color(0xFFFDE68A),
    icon: Icons.build_circle_outlined,
    explanation: 'Someone is working on it.',
  ),
  'OnHold': StatusInfo(
    label: 'On hold',
    color: Color(0xFFC2410C),
    backgroundColor: Color(0xFFFFF7ED),
    borderColor: Color(0xFFFED7AA),
    icon: Icons.pause_circle_outline_rounded,
    explanation: 'Waiting for parts or access. The reason is shown below.',
  ),
  'PendingVerification': StatusInfo(
    label: 'Awaiting check',
    color: Color(0xFF6D28D9),
    backgroundColor: Color(0xFFF5F3FF),
    borderColor: Color(0xFFDDD6FE),
    icon: Icons.fact_check_outlined,
    explanation: 'The technician finished; a supervisor is checking the work.',
  ),
  'Resolved': StatusInfo(
    label: 'Resolved',
    color: Color(0xFF15803D),
    backgroundColor: Color(0xFFF0FDF4),
    borderColor: Color(0xFFBBF7D0),
    icon: Icons.check_circle_outline_rounded,
    explanation: 'Fixed and verified. Tell us how it went.',
  ),
  'Rejected': StatusInfo(
    label: 'Not accepted',
    color: Color(0xFFB91C1C),
    backgroundColor: Color(0xFFFEF2F2),
    borderColor: Color(0xFFFECACA),
    icon: Icons.cancel_outlined,
    explanation: 'This report was not accepted. The reason is shown below.',
  ),
  'Reopened': StatusInfo(
    label: 'Reopened',
    color: Color(0xFFC2410C),
    backgroundColor: Color(0xFFFFF7ED),
    borderColor: Color(0xFFFED7AA),
    icon: Icons.replay_rounded,
    explanation: 'Reopened because the problem came back.',
  ),
  'Withdrawn': StatusInfo(
    label: 'Withdrawn',
    color: Color(0xFF475569),
    backgroundColor: Color(0xFFF1F5F9),
    borderColor: Color(0xFFCBD5E1),
    icon: Icons.remove_circle_outline_rounded,
    explanation: 'You cancelled this report.',
  ),
};

const StatusInfo unknownStatus = StatusInfo(
  label: 'In progress',
  color: Color(0xFF475569),
  backgroundColor: Color(0xFFF1F5F9),
  borderColor: Color(0xFFCBD5E1),
  icon: Icons.sync_rounded,
  explanation: 'The maintenance office is handling this report.',
);

StatusInfo statusInfoFor(String? rawStatus) {
  if (rawStatus == null) return unknownStatus;
  return statusLabels[rawStatus] ?? unknownStatus;
}

String statusLabelFor(String? rawStatus) => statusInfoFor(rawStatus).label;

/// Icon paired with each status so color is never the sole indicator.
IconData statusIconFor(String? rawStatus) => switch (rawStatus) {
  'Submitted' => Icons.mark_email_unread_outlined,
  'UnderReview' => Icons.manage_search_rounded,
  'Assigned' => Icons.engineering_outlined,
  'InProgress' => Icons.handyman_outlined,
  'OnHold' => Icons.pause_circle_outline_rounded,
  'PendingVerification' => Icons.fact_check_outlined,
  'Resolved' => Icons.check_circle_outline_rounded,
  'Rejected' => Icons.cancel_outlined,
  'Reopened' => Icons.replay_rounded,
  'Withdrawn' => Icons.remove_circle_outline_rounded,
  _ => Icons.sync_rounded,
};

/// Icon paired with each priority level so urgency is never conveyed by color alone.
IconData priorityIconFor(String? rawPriority) => switch (rawPriority) {
  'Urgent' => Icons.bolt_rounded,
  'High' => Icons.keyboard_double_arrow_up_rounded,
  'Low' => Icons.keyboard_arrow_down_rounded,
  _ => Icons.drag_handle_rounded,
};

/// One short, action-oriented sentence for the technician's next move.
///
/// The list and the detail screen both use this so a task always tells the
/// technician what to do next instead of only showing a colour.
String technicianNextStepFor(String? rawStatus) => switch (rawStatus) {
  'Assigned' => 'Accept the task to start work.',
  'InProgress' =>
    'Finish the job, add a completion photo, then send it for approval.',
  'OnHold' => 'Resume when the part or access is ready.',
  'PendingVerification' => 'Waiting for the admin to check your fix.',
  'Resolved' => 'The fix was approved. Nothing else to do.',
  'Reopened' => 'The problem came back. Contact the office before restarting.',
  'Rejected' => 'This task was rejected. The office will decide the next step.',
  _ => 'Open the task to see what happens next.',
};

/// Statuses that mean the report is still being worked on.
const List<String> openStatuses = <String>[
  'Submitted',
  'UnderReview',
  'Assigned',
  'InProgress',
  'OnHold',
  'PendingVerification',
  'Reopened',
];

bool isOpenStatus(String status) => openStatuses.contains(status);
bool isResolvedStatus(String status) => status == 'Resolved';

/// Mirror of the server's reporter-reopen rule (EnsureActorMayMove): a
/// reporter may only reopen from `Resolved`, and only within 14 days of the
/// resolve. The server stays authoritative: this only decides whether the
/// button is offered, so the user is never sent into a guaranteed 403.
const Duration reopenWindow = Duration(days: 14);

bool canReporterReopen({
  required String status,
  required DateTime? resolvedAt,
  DateTime? now,
}) {
  if (status != 'Resolved') return false;
  if (resolvedAt == null) return false;
  final DateTime at = now ?? DateTime.now();
  return at.difference(resolvedAt) <= reopenWindow;
}

/// Days left in the reopen window, floored at 0.
int reopenDaysLeft({required DateTime? resolvedAt, DateTime? now}) {
  if (resolvedAt == null) return 0;
  final DateTime at = now ?? DateTime.now();
  final int left =
      reopenWindow.inDays - at.difference(resolvedAt).inDays;
  return left < 0 ? 0 : left;
}

class PriorityInfo {
  const PriorityInfo({required this.label, required this.slaText});

  final String label;
  final String slaText;
}

const Map<String, PriorityInfo> priorityLabels = <String, PriorityInfo>{
  'Low': PriorityInfo(label: 'Low', slaText: 'usually fixed in 7 days'),
  'Normal': PriorityInfo(label: 'Normal', slaText: 'usually fixed in 3 days'),
  'High': PriorityInfo(label: 'High', slaText: 'usually fixed in 1 day'),
  'Urgent': PriorityInfo(label: 'Urgent', slaText: 'usually fixed in 4 hours'),
};

const List<String> priorityOrder = <String>['Low', 'Normal', 'High', 'Urgent'];

PriorityInfo priorityInfoFor(String? rawPriority) {
  if (rawPriority == null) return priorityLabels['Normal']!;
  return priorityLabels[rawPriority] ?? priorityLabels['Normal']!;
}

String priorityDescription(String? rawPriority) {
  final PriorityInfo info = priorityInfoFor(rawPriority);
  return '${info.label} · ${info.slaText}';
}
