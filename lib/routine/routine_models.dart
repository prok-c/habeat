import '../core/dates.dart';
import '../data/doc_store.dart';

const maxActivityLength = 40;

/// Something done on one or more weekdays. It is stored once, so Monday's gym
/// and Friday's gym are the same activity.
class Activity {
  const Activity({
    required this.id,
    required this.name,
    this.remindMinute,
    this.remindOn = const {},
  });

  Activity.fromDoc(Doc doc)
    : id = doc.id,
      name = doc.fields['name'] as String? ?? '',
      remindMinute = minuteOf(doc.fields['remindAt']),
      remindOn = {
        for (final MapEntry(:key, :value)
            in (doc.fields['remindOn'] as Map? ?? const {}).entries)
          int.parse(key as String): minuteOf(value),
      };

  final String id;
  final String name;

  /// When to be reminded on the days it is planned, in minutes after midnight.
  /// Null for no reminder.
  final int? remindMinute;

  /// By weekday, those with a time of their own, or with none.
  final Map<int, int?> remindOn;

  int? remindMinuteOn(int weekday) =>
      remindOn.containsKey(weekday) ? remindOn[weekday] : remindMinute;
}

/// The weekly plan from [start] until a later routine replaces it.
class Routine {
  const Routine({required this.start, required this.days});

  Routine.fromDoc(Doc doc)
    : start = doc.id,
      days = {
        for (final MapEntry(:key, :value)
            in (doc.fields['days'] as Map? ?? const {}).entries)
          int.parse(key as String): (value as List).cast<String>(),
      };

  static const none = Routine(start: '', days: {});

  /// Date key of the first day this plan applies to.
  final String start;

  /// Activity ids by weekday, where Monday is 1.
  final Map<int, List<String>> days;

  List<String> on(int weekday) => days[weekday] ?? const [];

  bool get isEmpty => days.values.every((ids) => ids.isEmpty);
}

/// The plan in force on [day]. Older plans are kept, so past weeks are judged
/// against the routine of that time.
Routine routineOn(Iterable<Routine> routines, DateTime day) {
  final key = dateKey(day);
  var found = Routine.none;
  for (final routine in routines) {
    if (routine.start.compareTo(key) <= 0 &&
        routine.start.compareTo(found.start) >= 0) {
      found = routine;
    }
  }
  return found;
}
