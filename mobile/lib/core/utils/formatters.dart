import 'package:intl/intl.dart';

import '../l10n/l10n.dart';

final DateFormat _dateFormat = DateFormat('d MMM yyyy');
final DateFormat _dateTimeFormat = DateFormat('d MMM yyyy, HH:mm');
final DateFormat _numericDate = DateFormat('dd/MM/yyyy');
final DateFormat _timeFormat = DateFormat('HH:mm');

String formatDate(DateTime? value, {AppStrings l10n = AppStrings.en}) {
  if (value == null) return '-';
  return (l10n.language == AppLanguage.wal ? _numericDate : _dateFormat).format(
    value,
  );
}

String formatDateTime(DateTime? value, {AppStrings l10n = AppStrings.en}) {
  if (value == null) return '-';
  if (l10n.language == AppLanguage.wal) {
    return '${_numericDate.format(value)}, ${formatTime(value)}';
  }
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

String dueLabel(
  DateTime? dueAt, {
  required bool isOverdue,
  AppStrings l10n = AppStrings.en,
}) {
  if (dueAt == null) return l10n.noDueDate;
  if (isOverdue) return l10n.dueSince(formatDate(dueAt, l10n: l10n));
  return l10n.dueOn(formatDate(dueAt, l10n: l10n));
}

/// Compact deadline text for a task card. "Today" and "Tomorrow" are easier to
/// scan than a repeated full date.
String dueBadgeLabel(
  DateTime? dueAt, {
  required bool isOverdue,
  AppStrings l10n = AppStrings.en,
}) {
  if (dueAt == null) return l10n.noDueDate;
  if (isOverdue) return l10n.overdueBadge(formatDate(dueAt, l10n: l10n));
  final DateTime now = DateTime.now();
  final DateTime today = DateTime(now.year, now.month, now.day);
  final DateTime dueDay = DateTime(dueAt.year, dueAt.month, dueAt.day);
  if (dueDay == today) return l10n.dueToday;
  if (dueDay == today.add(const Duration(days: 1))) return l10n.dueTomorrow;
  return l10n.dueOn(formatDate(dueAt, l10n: l10n));
}
