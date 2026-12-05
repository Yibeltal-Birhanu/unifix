import 'package:flutter/material.dart';

/// Single source of truth for status presentation (docs/screens.md §6.5).
///
/// Never render a raw API enum. Every label/colour/explanation lives here and
/// is covered by `test/status_labels_test.dart`.
class StatusInfo {
  const StatusInfo({
    required this.label,
    required this.color,
    required this.explanation,
  });

  final String label;
  final Color color;
  final String explanation;
}

const Map<String, StatusInfo> statusLabels = <String, StatusInfo>{
  'Submitted': StatusInfo(
    label: 'Submitted',
    color: Color(0xFF64748B),
    explanation: 'Waiting for the maintenance office to review it.',
  ),
  'UnderReview': StatusInfo(
    label: 'Being reviewed',
    color: Color(0xFF2563EB),
    explanation: 'The office is deciding who should fix it.',
  ),
  'Assigned': StatusInfo(
    label: 'Assigned',
    color: Color(0xFF4F46E5),
    explanation: 'A technician has been given the job.',
  ),
  'InProgress': StatusInfo(
    label: 'In progress',
    color: Color(0xFFD97706),
    explanation: 'Someone is working on it.',
  ),
  'OnHold': StatusInfo(
    label: 'On hold',
    color: Color(0xFFEA580C),
    explanation: 'Waiting for parts or access. The reason is shown below.',
  ),
  'PendingVerification': StatusInfo(
    label: 'Awaiting check',
    color: Color(0xFF7C3AED),
    explanation: 'The technician finished; a supervisor is checking the work.',
  ),
  'Resolved': StatusInfo(
    label: 'Resolved',
    color: Color(0xFF16A34A),
    explanation: 'Fixed and verified. Tell us how it went.',
  ),
  'Rejected': StatusInfo(
    label: 'Not accepted',
    color: Color(0xFFDC2626),
    explanation: 'This report was not accepted. The reason is shown below.',
  ),
  'Reopened': StatusInfo(
    label: 'Reopened',
    color: Color(0xFFC2410C),
    explanation: 'Reopened because the problem came back.',
  ),
  'Withdrawn': StatusInfo(
    label: 'Withdrawn',
    color: Color(0xFF94A3B8),
    explanation: 'You cancelled this report.',
  ),
};

const StatusInfo unknownStatus = StatusInfo(
  label: 'In progress',
  color: Color(0xFF64748B),
  explanation: 'The maintenance office is handling this report.',
);

StatusInfo statusInfoFor(String? rawStatus) {
  if (rawStatus == null) return unknownStatus;
  return statusLabels[rawStatus] ?? unknownStatus;
}

String statusLabelFor(String? rawStatus) => statusInfoFor(rawStatus).label;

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
/// resolve. The server stays authoritative — this only decides whether the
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
