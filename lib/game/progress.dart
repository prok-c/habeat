import 'package:collection/collection.dart';

import '../core/dates.dart';
import '../routine/routine_models.dart';
import '../tasks/task_models.dart';

const xpPerActivity = 10;
const xpPerLoggedDay = 5;

/// A spare log is earned each time the fire has burned this many more days.
const daysPerSpareLog = 7;

/// What brings animals to the camp. To add one, such as notes written, name it
/// here and give [computeProgress] the days it grew on.
enum Feat {
  /// The length of the best fire.
  streak('days'),

  /// All quests and tasks ever done.
  quests('quests');

  const Feat(this.unit);

  final String unit;
}

/// How much of a [feat] it takes.
class Milestone {
  const Milestone(this.feat, this.goal);

  final Feat feat;
  final int goal;

  String get label => '$goal ${feat.unit}';
}

/// Animals that join the camp, roughly in the order in which they arrive.
const visitors = {
  'rabbit': Milestone(Feat.streak, 3),
  'cat': Milestone(Feat.quests, 10),
  'fox': Milestone(Feat.streak, 7),
  'hedgehog': Milestone(Feat.streak, 14),
  'owl': Milestone(Feat.streak, 30),
  'squirrel': Milestone(Feat.quests, 100),
  'stag': Milestone(Feat.streak, 100),
  'elephant': Milestone(Feat.quests, 500),
};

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
    this.feats = const {},
  });

  final int xp;

  /// Days in a row with at least half of the routine done.
  final Streak fire;

  /// Whether today already counts towards [fire], or had nothing planned.
  final bool fedToday;
  final int spareLogs;

  /// Streaks by activity id, counting only the days it was planned.
  final Map<String, Streak> habits;

  /// For each feat the date keys on which it grew, oldest first. One day can be
  /// in there more than once: the tenth is the day it reached 10.
  final Map<Feat, List<String>> feats;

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

  /// How much of [feat] there is so far.
  int amountOf(Feat feat) => feats[feat]?.length ?? 0;

  /// The animals that have come, the latest one last.
  List<String> get arrivedVisitors {
    final arrivals = [
      for (final MapEntry(key: name, value: milestone) in visitors.entries)
        if (feats[milestone.feat] case final days?
            when days.length >= milestone.goal)
          (day: days[milestone.goal - 1], name: name),
    ];
    // Sorting alone could swap those that came on the same day.
    mergeSort(arrivals, compare: (a, b) => a.day.compareTo(b.day));
    return [for (final arrival in arrivals) arrival.name];
  }
}

Progress computeProgress({
  required List<Routine> routines,
  required Map<String, Set<String>> done,
  required int loggedDays,
  required DateTime today,
  int focusXp = 0,
  List<Task> tasks = const [],
}) {
  final ticks = done.values.fold(0, (sum, ids) => sum + ids.length);
  final doneTasks = tasks.where((task) => task.isDone);
  final xp =
      ticks * xpPerActivity +
      loggedDays * xpPerLoggedDay +
      doneTasks.fold<int>(0, (sum, task) => sum + task.level.xp) +
      focusXp;
  final sorted = [...routines]..sort((a, b) => a.start.compareTo(b.start));
  final questDays = [
    for (final MapEntry(key: day, value: ids) in done.entries)
      for (var i = 0; i < ids.length; i++) day,
    for (final task in doneTasks) task.doneOn!,
  ]..sort();
  if (sorted.isEmpty) {
    return Progress(xp: xp, feats: {Feat.quests: questDays});
  }

  var fire = const Streak();
  final longerDays = <String>[];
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
      final best = fire.best;
      fire = fire.extended;
      if (fire.best > best) longerDays.add(key);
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
    feats: {Feat.streak: longerDays, Feat.quests: questDays},
  );
}

/// How the fire looks on one day.
typedef FireOn = ({int streak, bool isFed});

/// The fire from [today] on if nothing more gets done, until it is out. For
/// showing it while the app is closed.
List<FireOn> fireAhead(
  Progress progress,
  Iterable<Routine> routines,
  DateTime today,
) {
  var streak = progress.fire.current;
  var spareLogs = progress.spareLogs;
  var isFed = progress.fedToday;
  final days = [(streak: streak, isFed: isFed)];
  // Without a routine it would never go out.
  while (streak > 0 && days.length < 366) {
    if (!isFed) spareLogs > 0 ? spareLogs-- : streak = 0;
    final day = addDays(today, days.length);
    isFed = routineOn(routines, day).on(day.weekday).isEmpty;
    days.add((streak: streak, isFed: isFed));
  }
  return days;
}
