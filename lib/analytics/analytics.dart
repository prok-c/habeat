/// The sums behind the graphs. Like the score, they are worked out from the
/// records each time and never stored.
library;

import '../core/dates.dart';
import '../focus/focus_models.dart';
import '../logs/log_models.dart';
import '../routine/routine_models.dart';

/// The first and last day of a stretch of time.
class Span {
  const Span(this.start, this.end);

  final DateTime start;
  final DateTime end;

  bool contains(DateTime day) => !day.isBefore(start) && !day.isAfter(end);

  Iterable<DateTime> get days sync* {
    for (var day = start; !day.isAfter(end); day = addDays(day, 1)) {
      yield day;
    }
  }
}

DateTime weekStart(DateTime day) => addDays(day, 1 - day.weekday);

enum PeriodKind { week, month, year }

/// A calendar week, month or year.
class Period {
  Period(this.kind, DateTime day)
    : start = switch (kind) {
        PeriodKind.week => weekStart(day),
        PeriodKind.month => DateTime(day.year, day.month),
        PeriodKind.year => DateTime(day.year),
      };

  final PeriodKind kind;
  final DateTime start;

  DateTime get end => addDays(next.start, -1);
  Span get span => Span(start, end);

  Period get next => Period(kind, switch (kind) {
    PeriodKind.week => addDays(start, 7),
    PeriodKind.month => DateTime(start.year, start.month + 1),
    PeriodKind.year => DateTime(start.year + 1),
  });

  Period get previous => Period(kind, addDays(start, -1));

  /// The part of the period before this one to compare with. While this
  /// period is running, that is only as many days as have gone by.
  Span comparison(DateTime today) {
    final before = previous;
    if (!isRunning(today) || today == end) return before.span;
    final sameDay = switch (kind) {
      PeriodKind.week => addDays(today, -7),
      PeriodKind.month => DateTime(
        before.start.year,
        before.start.month,
        today.day,
      ),
      PeriodKind.year => DateTime(before.start.year, today.month, today.day),
    };
    return Span(
      before.start,
      sameDay.isAfter(before.end) ? before.end : sameDay,
    );
  }

  bool isRunning(DateTime today) => span.contains(today);

  String get name => switch (kind) {
    PeriodKind.week =>
      start.month == end.month
          ? '${start.day} to ${shortDate(end)}'
          : '${shortDate(start)} to ${shortDate(end)}',
    PeriodKind.month => '${monthNames[start.month - 1]} ${start.year}',
    PeriodKind.year => '${start.year}',
  };

  /// What [comparison] covers, in words.
  String comparisonName(DateTime today) {
    final before = switch (kind) {
      PeriodKind.week => 'the week before',
      PeriodKind.month => monthNames[previous.start.month - 1],
      PeriodKind.year => '${previous.start.year}',
    };
    return isRunning(today) && today != end
        ? 'the same days in $before'
        : before;
  }
}

String shortDate(DateTime d) =>
    '${d.day} ${monthNames[d.month - 1].substring(0, 3)}';

/// How far back a detail page looks.
enum Reach {
  month('Month', 5),
  quarter('3 months', 13),
  year('Year', 12);

  const Reach(this.label, this.count);

  final String label;

  /// How many buckets it shows: weeks, or months for [year].
  final int count;

  String get bucketName => this == year ? 'month' : 'week';

  /// Weeks, or calendar months for [year], with the one holding [today] last.
  /// Empty ones from before the [first] record are left out, down to five.
  List<Span> buckets(DateTime today, DateTime? first) {
    final all = [
      for (var back = count - 1; back >= 0; back--)
        if (this == year)
          Period(
            PeriodKind.month,
            DateTime(today.year, today.month - back),
          ).span
        else
          Period(PeriodKind.week, addDays(today, -7 * back)).span,
    ];
    while (all.length > 5 && (first == null || all.first.end.isBefore(first))) {
      all.removeAt(0);
    }
    return all;
  }
}

/// How many planned quests were done, out of those that had their chance.
class Tally {
  const Tally(this.done, this.total);

  final int done;
  final int total;

  /// From 0 to 100, or null when nothing was planned.
  double? get percent => total == 0 ? null : done * 100 / total;

  Tally operator +(Tally other) =>
      Tally(done + other.done, total + other.total);
}

/// One day's planned quests.
class QuestDay {
  const QuestDay(this.date, this.planned, this.done, {this.isOver = true});

  final DateTime date;
  final List<String> planned;

  /// The planned quests that were done.
  final Set<String> done;

  /// False for today, whose open quests aren't missed yet.
  final bool isOver;

  Tally tally([String? id]) {
    final finished = id == null ? done.length : (done.contains(id) ? 1 : 0);
    final asked = id == null ? planned.length : (planned.contains(id) ? 1 : 0);
    return Tally(finished, isOver ? asked : finished);
  }
}

List<QuestDay> questDays({
  required List<Routine> routines,
  required Map<String, Set<String>> done,
  required Span span,
  required DateTime today,
}) => [
  for (final day in span.days)
    if (!day.isAfter(today))
      () {
        final planned = routineOn(routines, day).on(day.weekday);
        return QuestDay(
          day,
          planned,
          planned.toSet().intersection(done[dateKey(day)] ?? const {}),
          isOver: day != today,
        );
      }(),
];

Tally tallyOf(Iterable<QuestDay> days, [String? id]) =>
    days.fold(const Tally(0, 0), (sum, day) => sum + day.tally(id));

/// A log's scores over the years. Each year has a log of its own, so logs with
/// the same title are read as one.
class ScoreSeries {
  const ScoreSeries(this.title, this.years, this.scores);

  final String title;
  final Set<int> years;

  /// By date key.
  final Map<String, int> scores;

  int? on(DateTime day) => scores[dateKey(day)];

  List<int> within(Span span) => [for (final day in span.days) ?on(day)];

  DateTime? get first => scores.isEmpty
      ? null
      : DateTime.parse(
          scores.keys.reduce((a, b) => a.compareTo(b) <= 0 ? a : b),
        );

  /// The average of the scores in the week up to [day].
  double? weekAverage(DateTime day) =>
      average(within(Span(addDays(day, -6), day)));
}

String _seriesKey(String title) => title.trim().toLowerCase();

List<ScoreSeries> scoreSeries(
  List<Log> logs,
  Map<String, Map<String, DayEntry>> entries,
) {
  final found = <String, ScoreSeries>{};
  // Newest first, so a series goes by its latest title.
  for (final log in [...logs]..sort((a, b) => b.year.compareTo(a.year))) {
    final series = found.putIfAbsent(
      _seriesKey(log.title),
      () => ScoreSeries(log.title.trim(), {}, {}),
    );
    series.years.add(log.year);
    for (final MapEntry(:key, :value)
        in (entries[log.id] ?? const <String, DayEntry>{}).entries) {
      if (value.score case final score?) {
        series.scores.putIfAbsent(key, () => score);
      }
    }
  }
  // Back in the order of the logs page.
  return [
    for (final key in {for (final log in logs) _seriesKey(log.title)})
      found[key]!,
  ];
}

double? average(Iterable<num> values) => values.isEmpty
    ? null
    : values.fold<double>(0, (sum, value) => sum + value) / values.length;

/// The lowest, highest and average score of a week or month.
class Swing {
  const Swing(this.span, this.scores);

  final Span span;
  final List<int> scores;

  int get low => scores.reduce((a, b) => a < b ? a : b);
  int get high => scores.reduce((a, b) => a > b ? a : b);
  int get width => high - low;
  double get mean => average(scores)!;
}

/// The widest and steadiest of [swings]. Null while there is too little to
/// compare: it takes two that are over, with three scores each.
({Swing widest, Swing steadiest})? compareSwings(
  Iterable<Swing> swings,
  DateTime today,
) {
  final ready = [
    for (final swing in swings)
      if (swing.scores.length >= 3 && swing.span.end.isBefore(today)) swing,
  ];
  if (ready.length < 2) return null;
  // The latest wins a tie.
  final widest = ready.reduce((a, b) => b.width >= a.width ? b : a);
  final steadiest = ready.reduce((a, b) => b.width <= a.width ? b : a);
  return widest.width == steadiest.width
      ? null
      : (widest: widest, steadiest: steadiest);
}

/// Where the clear highest and lowest of [values] are. Null when they are the
/// same once shown with [decimals], or fewer than two are known.
({int highest, int lowest})? extremes(List<double?> values, int decimals) {
  final known = [
    for (var i = 0; i < values.length; i++)
      if (values[i] != null) i,
  ];
  if (known.length < 2) return null;
  final highest = known.reduce((a, b) => values[b]! > values[a]! ? b : a);
  final lowest = known.reduce((a, b) => values[b]! < values[a]! ? b : a);
  return values[highest]!.toStringAsFixed(decimals) ==
          values[lowest]!.toStringAsFixed(decimals)
      ? null
      : (highest: highest, lowest: lowest);
}

/// How a score compares between the days a quest was done and the days it was
/// planned but skipped.
class QuestLink {
  const QuestLink(this.id, this.done, this.skipped);

  /// Fewer days than this on either side say too little.
  static const daysNeeded = 10;

  final String id;
  final List<int> done;
  final List<int> skipped;

  bool get isReady => done.length >= daysNeeded && skipped.length >= daysNeeded;

  double get difference => average(done)! - average(skipped)!;
}

/// Every planned quest, those that go with higher scores first and those still
/// lacking days last.
List<QuestLink> questLinks(List<QuestDay> days, ScoreSeries series) {
  final done = <String, List<int>>{};
  final skipped = <String, List<int>>{};
  for (final day in days) {
    for (final id in day.planned.toSet()) {
      done[id] ??= [];
      skipped[id] ??= [];
      final score = series.on(day.date);
      if (score == null) continue;
      if (day.done.contains(id)) {
        done[id]!.add(score);
      } else if (day.isOver) {
        skipped[id]!.add(score);
      }
    }
  }
  final links = [
    for (final id in done.keys) QuestLink(id, done[id]!, skipped[id]!),
  ];
  return [
    ...links.where((link) => link.isReady).toList()
      ..sort((a, b) => b.difference.compareTo(a.difference)),
    ...links.where((link) => !link.isReady),
  ];
}

/// The scores of days with none, some and all of the planned quests done.
({List<int> none, List<int> some, List<int> all}) scoresByQuestsDone(
  List<QuestDay> days,
  ScoreSeries series,
) {
  final found = (none: <int>[], some: <int>[], all: <int>[]);
  for (final day in days) {
    final score = series.on(day.date);
    if (score == null || day.planned.isEmpty) continue;
    if (day.done.length == day.planned.toSet().length) {
      found.all.add(score);
    } else if (day.isOver) {
      (day.done.isEmpty ? found.none : found.some).add(score);
    }
  }
  return found;
}

/// Whether the fire was fed on a night. Null when nothing was planned.
bool? isLit(QuestDay day) =>
    day.planned.isEmpty ? null : day.done.length * 2 >= day.planned.length;

/// The most lit nights in a row. Nights with nothing planned don't break it.
int longestFire(Iterable<QuestDay> days) {
  var run = 0;
  var longest = 0;
  for (final lit in days.map(isLit).nonNulls) {
    run = lit ? run + 1 : 0;
    if (run > longest) longest = run;
  }
  return longest;
}

/// The day with the highest score. The one with more quests done wins a tie,
/// and then the later one.
QuestDay? bestDay(Iterable<QuestDay> days, ScoreSeries series) {
  QuestDay? best;
  for (final day in days) {
    final score = series.on(day.date);
    if (score == null) continue;
    final record = best == null ? 0 : series.on(best.date)!;
    if (score > record ||
        score == record && day.done.length >= best!.done.length) {
      best = day;
    }
  }
  return best;
}

int focusMinutes(Iterable<FocusSession> sessions, Span span) => sessions
    .where((session) => span.contains(DateTime.parse(session.date)))
    .fold(0, (sum, session) => sum + session.minutes);

/// From ten hours up, the minutes no longer matter.
String duration(int minutes) => minutes < 60
    ? '$minutes min'
    : minutes >= 600 || minutes % 60 == 0
    ? '${(minutes / 60).round()} h'
    : '${minutes ~/ 60} h ${minutes % 60} min';

/// Such as "Up 7 points on June", or null when there is nothing to compare.
String? change(
  num? now,
  num? before,
  String beforeName,
  String Function(num) amount,
) {
  if (now == null || before == null) return null;
  final size = amount((now - before).abs());
  if (size == amount(0)) return 'Same as $beforeName';
  return '${now > before ? 'Up' : 'Down'} $size on $beforeName';
}
