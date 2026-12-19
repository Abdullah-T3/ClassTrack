/// Small text formatters shared by the screens. Pure Dart, no packages.
library;

const List<String> _weekdays = [
  'Mon',
  'Tue',
  'Wed',
  'Thu',
  'Fri',
  'Sat',
  'Sun',
];
const List<String> _months = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', //
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];
const List<String> _monthsLong = [
  'January', 'February', 'March', 'April', 'May', 'June', //
  'July', 'August', 'September', 'October', 'November', 'December',
];

String _two(int n) => n.toString().padLeft(2, '0');

/// 107 -> "1:47". Used by the countdown ring.
String formatCountdown(int totalSeconds) {
  final safe = totalSeconds < 0 ? 0 : totalSeconds;
  return '${safe ~/ 60}:${_two(safe % 60)}';
}

/// 12.4 -> "12 m", 1530 -> "1.5 km".
String formatDistance(double? meters) {
  if (meters == null) return '–';
  if (meters >= 1000) return '${(meters / 1000).toStringAsFixed(1)} km';
  return '${meters.round()} m';
}

/// 6.2 -> "±6 m".
String formatAccuracy(double? meters) {
  if (meters == null) return '–';
  return '±${meters.round()} m';
}

/// "10:02 AM".
int _hour12(DateTime t) => t.hour % 12 == 0 ? 12 : t.hour % 12;

String _period(DateTime t) => t.hour < 12 ? 'AM' : 'PM';

String formatTime(DateTime t) =>
    '${_hour12(t)}:${_two(t.minute)} ${_period(t)}';

/// "10:02:41 AM", used on the live dashboard where seconds matter.
String formatTimeWithSeconds(DateTime t) =>
    '${_hour12(t)}:${_two(t.minute)}:${_two(t.second)} ${_period(t)}';

/// "Mon 14 Dec".
String formatDate(DateTime t) =>
    '${_weekdays[t.weekday - 1]} ${t.day} ${_months[t.month - 1]}';

/// "Mon 14 Dec · 10:02".
String formatDateTime(DateTime t) => '${formatDate(t)} · ${formatTime(t)}';

/// "December 2026", used as a group header in the history list.
String formatMonthYear(DateTime t) => '${_monthsLong[t.month - 1]} ${t.year}';

/// "32 students" / "1 student".
String plural(int count, String singular, [String? pluralForm]) {
  final word = count == 1 ? singular : (pluralForm ?? '${singular}s');
  return '$count $word';
}

/// The first letters of the first and last word of [name], for avatars.
String initialsOf(String name) {
  final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty);
  if (parts.isEmpty) return '?';
  final first = parts.first[0];
  final last = parts.length > 1 ? parts.last[0] : '';
  return (first + last).toUpperCase();
}
