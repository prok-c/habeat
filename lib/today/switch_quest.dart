import 'dart:ui';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/dates.dart';
import '../core/today.dart';
import '../data/doc_store.dart';
import '../routine/routine_models.dart';
import '../routine/routine_repository.dart';
import '../tasks/task_models.dart';
import '../tasks/task_repository.dart';

Routine _plan(ProviderContainer container) => routineOn(
  container.read(routinesProvider).value ?? const [],
  container.read(todayProvider),
);

/// Takes a quest off the week from today on, and returns how to undo that.
VoidCallback takeOffWeek(ProviderContainer container, String activityId) {
  final repository = container.read(routineRepositoryProvider);
  final before = _plan(container);
  repository.planOn(
    before,
    container.read(todayProvider),
    const {},
    activityId,
  );
  return () => repository.putBack(
    _plan(container),
    container.read(todayProvider),
    before,
    activityId,
  );
}

/// Makes a weekly quest into a task, and returns how to undo that. When it is
/// ticked today, so is the task.
VoidCallback makeOnce(
  ProviderContainer container,
  Activity activity,
  TaskPlan plan,
) {
  final repository = container.read(routineRepositoryProvider);
  final tasks = container.read(taskRepositoryProvider);
  final today = container.read(todayProvider);
  final isDone =
      container
          .read(doneProvider)
          .value?[dateKey(today)]
          ?.contains(activity.id) ??
      false;
  final task = Task(
    id: newId(),
    name: plan.name,
    level: plan.level,
    day: dateKey(plan.day),
    remindMinute: plan.remindMinute,
    position: DateTime.now().millisecondsSinceEpoch,
    doneOn: isDone ? dateKey(today) : null,
  );
  tasks.putBack(task);
  if (isDone) repository.setDone(today, activity.id, false);
  final plannedBack = takeOffWeek(container, activity.id);
  return () {
    plannedBack();
    if (isDone) repository.setDone(today, activity.id, true);
    tasks.delete(task.id);
  };
}

/// Makes a task into a weekly quest, and returns how to undo that. One that is
/// done stays ticked on its day. A quest used before with the same name goes
/// on, with its streak.
Future<VoidCallback> makeWeekly(
  ProviderContainer container,
  Task task, {
  required String name,
  required Set<int> weekdays,
  int? remindMinute,
}) async {
  final repository = container.read(routineRepositoryProvider);
  final tasks = container.read(taskRepositoryProvider);
  final today = container.read(todayProvider);
  final known = (container.read(activitiesProvider).value ?? const {}).values
      .where((a) => a.name.toLowerCase() == name.toLowerCase())
      .firstOrNull;
  final String id;
  if (known == null) {
    id = await repository.createActivity(name, remindMinute: remindMinute);
  } else {
    id = known.id;
    await repository.remind(known, remindMinute);
  }
  await repository.planOn(_plan(container), today, weekdays, id);
  final doneOn = DateTime.tryParse(task.doneOn ?? '');
  final wasTicked =
      container.read(doneProvider).value?[task.doneOn]?.contains(id) ?? false;
  if (doneOn != null) await repository.setDone(doneOn, id, true);
  await tasks.delete(task.id);
  return () {
    tasks.putBack(task);
    if (doneOn != null && !wasTicked) repository.setDone(doneOn, id, false);
    takeOffWeek(container, id);
  };
}
