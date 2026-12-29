import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/today.dart';
import '../logs/log_repository.dart';
import '../routine/routine_repository.dart';
import 'progress.dart';

/// Null until every record it depends on has loaded.
final progressProvider = Provider<Progress?>((ref) {
  final routines = ref.watch(routinesProvider).value;
  final done = ref.watch(doneProvider).value;
  final logs = ref.watch(logsProvider).value;
  final deletedDays = ref.watch(deletedDaysProvider).value;
  final days = [
    for (final log in logs ?? const []) ref.watch(daysProvider(log.id)).value,
  ];
  if (routines == null ||
      done == null ||
      logs == null ||
      deletedDays == null ||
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
    today: ref.watch(todayProvider),
  );
});
