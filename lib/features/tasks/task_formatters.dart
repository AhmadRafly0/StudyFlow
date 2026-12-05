import 'package:intl/intl.dart';

String formatTaskDeadline(DateTime deadline, {DateTime? now}) {
  final current = now ?? DateTime.now();
  final date = DateTime(deadline.year, deadline.month, deadline.day);
  final today = DateTime(current.year, current.month, current.day);
  final tomorrow = today.add(const Duration(days: 1));
  final time = DateFormat('HH.mm').format(deadline);

  if (date == today) return 'Hari ini, $time';
  if (date == tomorrow) return 'Besok, $time';

  return '${formatTaskDate(deadline)}, $time';
}

String formatTaskDate(DateTime date) {
  return '${date.day} ${_indonesianMonths[date.month - 1]} ${date.year}';
}

String taskPriorityLabel(String priority) {
  switch (priority) {
    case 'low':
      return 'Rendah';
    case 'high':
      return 'Tinggi';
    case 'medium':
    default:
      return 'Sedang';
  }
}

const _indonesianMonths = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'Mei',
  'Jun',
  'Jul',
  'Agu',
  'Sep',
  'Okt',
  'Nov',
  'Des',
];
