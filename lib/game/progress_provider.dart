import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/dates.dart';
import '../core/today.dart';
import '../focus/focus_repository.dart';
import '../logs/log_repository.dart';
import '../routine/routine_repository.dart';
import '../tasks/task_repository.dart';
import 'progress.dart';

/// Null until every record it depends on has loaded, also after a change to
/// other records, so one person's streak never seems to grow into another's.
final progressProvider = Provider<Progress?>(_progress);

/// Who came to camp today, because of what was done today.
final newVisitorsProvider = Provider<Set<String>>((ref) {
  final now = ref.watch(progressProvider);
  final before = _progress(ref, withToday: false);
  if (now == null || before == null) return const {};
  return now.arrivedVisitors.toSet().difference(before.arrivedVisitors.toSet());
});

Progress? _progress(Ref ref, {bool withToday = true}) {
  final routines = _loaded(ref.watch(routinesProvider));
  final done = _loaded(ref.watch(doneProvider));
  final tasks = _loaded(ref.watch(tasksProvider));
  final logs = _loaded(ref.watch(logsProvider));
  final deletedDays = _loaded(ref.watch(deletedDaysProvider));
  final sessions = _loaded(ref.watch(focusSessionsProvider));
  final days = [
    for (final log in logs ?? const [])
      _loaded(ref.watch(daysProvider(log.id))),
  ];
  if (routines == null ||
      done == null ||
      tasks == null ||
      logs == null ||
      deletedDays == null ||
      sessions == null ||
      days.contains(null)) {
    return null;
  }
  final today = ref.watch(todayProvider);
  final todayKey = dateKey(today);
  return computeProgress(
    routines: routines,
    done: withToday ? done : ({...done}..remove(todayKey)),
    tasks: [
      for (final task in tasks)
        if (withToday || task.doneOn != todayKey) task,
    ],
    loggedDays: days.fold(
      deletedDays,
      (sum, entries) =>
          sum + entries!.values.where((entry) => !entry.isEmpty).length,
    ),
    focusXp: sessions.fold(0, (sum, session) => sum + session.xp),
    today: today,
  );
}

T? _loaded<T>(AsyncValue<T> records) =>
    records.isLoading ? null : records.value;
