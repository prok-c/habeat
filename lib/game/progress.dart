import '../core/dates.dart';
import '../routine/routine_models.dart';

const xpPerActivity = 10;
const xpPerLoggedDay = 5;

/// A spare log is earned each time the fire has burned this many more days.
const daysPerSpareLog = 7;

/// Animals that join the camp, by the length of the best fire.
const visitors = {'fox': 7, 'owl': 30, 'stag': 100};

class Streak {
  const Streak({this.current = 0, this.best = 0});

  final int current;
  final int best;

  Streak get extended =>
      Streak(current: current + 1, best: current < best ? best : current + 1);
  Streak get broken => Streak(best: best);
}

/// The score, worked out from the records each time and never stored, so it
/// can't disagree with them.
class Progress {
  const Progress({
    required this.xp,
    this.fire = const Streak(),
    this.fedToday = false,
    this.spareLogs = 0,
    this.habits = const {},
  });

  final int xp;

  /// Days in a row with at least half of the routine done.
  final Streak fire;

  /// Whether today already counts towards [fire], or had nothing planned.
  final bool fedToday;
  final int spareLogs;

  /// Streaks by activity id, counting only the days it was planned.
  final Map<String, Streak> habits;

  /// Going from level n to the next takes n × 100 XP.
  int get level {
    var level = 1;
    while (xpAtLevel(level + 1) <= xp) {
      level++;
    }
    return level;
  }

  int get xpInLevel => xp - xpAtLevel(level);
  int get xpForNextLevel => level * 100;

  static int xpAtLevel(int level) => level * (level - 1) * 50;

  Iterable<String> get arrivedVisitors => visitors.entries
      .where((visitor) => fire.best >= visitor.value)
      .map((visitor) => visitor.key);
}

Progress computeProgress({
  required List<Routine> routines,
  required Map<String, Set<String>> done,
  required int loggedDays,
  required DateTime today,
  int focusXp = 0,
}) {
  final ticks = done.values.fold(0, (sum, ids) => sum + ids.length);
  final xp = ticks * xpPerActivity + loggedDays * xpPerLoggedDay + focusXp;
  final sorted = [...routines]..sort((a, b) => a.start.compareTo(b.start));
  if (sorted.isEmpty) return Progress(xp: xp);

  var fire = const Streak();
  var spareLogs = 0;
  var fedToday = false;
  final habits = <String, Streak>{};
  var next = 0;
  var routine = sorted.first;
  for (
    var day = DateTime.parse(sorted.first.start);
    !day.isAfter(today);
    day = addDays(day, 1)
  ) {
    final key = dateKey(day);
    while (next < sorted.length && sorted[next].start.compareTo(key) <= 0) {
      routine = sorted[next++];
    }
    final isToday = day == today;
    final planned = routine.on(day.weekday);
    final finished = done[key] ?? const <String>{};

    for (final id in planned) {
      final streak = habits[id] ?? const Streak();
      if (finished.contains(id)) {
        habits[id] = streak.extended;
      } else {
        // Today isn't missed until it is over.
        habits[id] = isToday ? streak : streak.broken;
      }
    }

    // Days with nothing planned neither feed the fire nor put it out.
    if (planned.isEmpty) {
      if (isToday) fedToday = true;
      continue;
    }
    if (planned.where(finished.contains).length * 2 >= planned.length) {
      fire = fire.extended;
      if (fire.current % daysPerSpareLog == 0) spareLogs++;
      if (isToday) fedToday = true;
    } else if (!isToday && fire.current > 0) {
      if (spareLogs > 0) {
        spareLogs--;
      } else {
        fire = fire.broken;
      }
    }
  }
  return Progress(
    xp: xp,
    fire: fire,
    fedToday: fedToday,
    spareLogs: spareLogs,
    habits: habits,
  );
}
