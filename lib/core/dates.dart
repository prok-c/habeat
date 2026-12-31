/// Calendar dates are kept as `2027-01-04` keys in the phone's local time, so
/// an entry never moves to another day when the person travels.
library;

const monthNames = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];

const weekdayNames = [
  'Monday',
  'Tuesday',
  'Wednesday',
  'Thursday',
  'Friday',
  'Saturday',
  'Sunday',
];

DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

/// Adds calendar days. Adding a [Duration] would drift when clocks change.
DateTime addDays(DateTime d, int days) =>
    DateTime(d.year, d.month, d.day + days);

/// Whole calendar days from [from] to [to], also when clocks change between.
int daysBetween(DateTime from, DateTime to) => DateTime.utc(
  to.year,
  to.month,
  to.day,
).difference(DateTime.utc(from.year, from.month, from.day)).inDays;

String dateKey(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-'
    '${d.month.toString().padLeft(2, '0')}-'
    '${d.day.toString().padLeft(2, '0')}';

int daysInMonth(int year, int month) => DateTime(year, month + 1, 0).day;

/// Times of day are kept as `09:00`, and used as minutes after midnight.
String timeKey(int minute) =>
    '${(minute ~/ 60).toString().padLeft(2, '0')}:'
    '${(minute % 60).toString().padLeft(2, '0')}';

/// Null for anything that isn't a time.
int? minuteOf(Object? time) {
  final parts = RegExp(r'^([01]\d|2[0-3]):([0-5]\d)$').firstMatch('$time');
  return parts == null
      ? null
      : int.parse(parts[1]!) * 60 + int.parse(parts[2]!);
}

String longDate(DateTime d) => '${d.day} ${monthNames[d.month - 1]} ${d.year}';
