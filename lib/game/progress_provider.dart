import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/today.dart';
import '../focus/focus_repository.dart';
import '../logs/log_repository.dart';
import '../routine/routine_repository.dart';
import 'progress.dart';

/// Null until every record it depends on has loaded, also after a change to
/// other records, so one person's streak never seems to grow into another's.
final progressProvider = Provider<Progress?>((ref) {
  final routines = _loaded(ref.watch(routinesProvider));
  final done = _loaded(ref.watch(doneProvider));
  final logs = _loaded(ref.watch(logsProvider));
  final deletedDays = _loaded(ref.watch(deletedDaysProvider));
  final sessions = _loaded(ref.watch(focusSessionsProvider));
  final days = [
    for (final log in logs ?? const [])
      _loaded(ref.watch(daysProvider(log.id))),
  ];
  if (routines == null ||
      done == null ||
      logs == null ||
      deletedDays == null ||
      sessions == null ||
      days.contains(null)) {
    return null;
  }
  return computeProgress(
    routines: routines,
    done: done,
    loggedDays: days.fold(
      deletedDays,
      (sum, entries) =>
          sum + entries!.values.where((entry) => !entry.isEmpty).length,
    ),
    focusXp: sessions.fold(0, (sum, session) => sum + session.xp),
    today: ref.watch(todayProvider),
  );
});

T? _loaded<T>(AsyncValue<T> records) =>
    records.isLoading ? null : records.value;
