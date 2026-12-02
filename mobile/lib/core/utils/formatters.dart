import 'package:intl/intl.dart';

final DateFormat _dateFormat = DateFormat('d MMM yyyy');
final DateFormat _dateTimeFormat = DateFormat('d MMM yyyy, HH:mm');
final DateFormat _timeFormat = DateFormat('HH:mm');

String formatDate(DateTime? value) {
  if (value == null) return '—';
  return _dateFormat.format(value);
}

String formatDateTime(DateTime? value) {
  if (value == null) return '—';
  return _dateTimeFormat.format(value);
}

String formatTime(DateTime? value) {
  if (value == null) return '';
  return _timeFormat.format(value);
}

String greetingForHour(int hour) {
  if (hour < 12) return 'Good morning';
  if (hour < 17) return 'Good afternoon';
  return 'Good evening';
}

String dueLabel(DateTime? dueAt, {required bool isOverdue}) {
  if (dueAt == null) return 'No due date';
  if (isOverdue) return 'Overdue since ${formatDate(dueAt)}';
  return 'Due ${formatDate(dueAt)}';
}
