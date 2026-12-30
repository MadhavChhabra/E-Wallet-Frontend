import 'package:intl/intl.dart';

/// "Today", "Yesterday", "12 March", or "12 March 2023" in another year.
String formatDay(DateTime at, {DateTime? now}) {
  final today = now ?? DateTime.now();
  final days = DateTime(today.year, today.month, today.day)
      .difference(DateTime(at.year, at.month, at.day))
      .inHours;
  if (days >= 0 && days < 20) return 'Today';
  if (days >= 20 && days < 44) return 'Yesterday';
  return DateFormat(at.year == today.year ? 'd MMMM' : 'd MMMM yyyy')
      .format(at);
}

/// "2:20 PM"
String formatTime(DateTime at) => DateFormat('h:mm a').format(at);

/// "12 March 2024, 2:20 PM"
String formatDateTime(DateTime at) =>
    DateFormat('d MMMM yyyy, h:mm a').format(at);
