const _months = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', //
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];

/// "Today", "Yesterday" or e.g. "31 Dec 2025", for local times.
String dayLabel(DateTime time, DateTime now) {
  final day = DateTime(time.year, time.month, time.day);
  if (day == DateTime(now.year, now.month, now.day)) return 'Today';
  if (day == DateTime(now.year, now.month, now.day - 1)) return 'Yesterday';
  return '${time.day} ${_months[time.month - 1]} ${time.year}';
}

/// 24-hour "HH:mm".
String timeLabel(DateTime time) =>
    '${time.hour.toString().padLeft(2, '0')}:'
    '${time.minute.toString().padLeft(2, '0')}';
