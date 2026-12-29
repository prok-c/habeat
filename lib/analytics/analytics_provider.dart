import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/today.dart';
import '../focus/focus_models.dart';
import '../focus/focus_repository.dart';
import '../logs/log_repository.dart';
import '../routine/routine_models.dart';
import '../routine/routine_repository.dart';
import 'analytics.dart';

/// Everything the graphs are drawn from.
class Records {
  const Records({
    required this.today,
    required this.routines,
    required this.done,
    required this.activities,
    required this.series,
    required this.sessions,
  });

  final DateTime today;
  final List<Routine> routines;
  final Map<String, Set<String>> done;
  final Map<String, Activity> activities;
  final List<ScoreSeries> series;
  final List<FocusSession> sessions;

  List<QuestDay> quests(Span span) =>
      questDays(routines: routines, done: done, span: span, today: today);

  /// The day the first routine began.
  DateTime? get firstRoutine =>
      _earliest(routines.map((routine) => DateTime.parse(routine.start)));

  DateTime? get firstSession =>
      _earliest(sessions.map((session) => DateTime.parse(session.date)));

  DateTime? get first => _earliest(
    [
      firstRoutine,
      firstSession,
      ...series.map((series) => series.first),
    ].nonNulls,
  );
}

DateTime? _earliest(Iterable<DateTime> days) =>
    days.isEmpty ? null : days.reduce((a, b) => b.isBefore(a) ? b : a);

/// Null until every record has loaded.
final recordsProvider = Provider<Records?>((ref) {
  final routines = ref.watch(routinesProvider).value;
  final done = ref.watch(doneProvider).value;
  final activities = ref.watch(activitiesProvider).value;
  final logs = ref.watch(logsProvider).value;
  final sessions = ref.watch(focusSessionsProvider).value;
  final days = {
    for (final log in logs ?? const [])
      log.id as String: ref.watch(daysProvider(log.id)).value,
  };
  if (routines == null ||
      done == null ||
      activities == null ||
      logs == null ||
      sessions == null ||
      days.containsValue(null)) {
    return null;
  }
  return Records(
    today: ref.watch(todayProvider),
    routines: routines,
    done: done,
    activities: activities,
    series: scoreSeries(logs, {
      for (final MapEntry(:key, :value) in days.entries) key: value!,
    }),
    sessions: sessions,
  );
});
