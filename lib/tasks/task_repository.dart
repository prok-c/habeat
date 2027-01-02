import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/dates.dart';
import '../data/doc_store.dart';
import '../data/providers.dart';
import 'task_models.dart';

/// What a person can choose about a task.
typedef TaskPlan = ({
  String name,
  TaskLevel level,
  DateTime day,
  int? remindMinute,
});

class TaskRepository {
  const TaskRepository(this._store);

  final DocStore _store;

  /// Every task, also those done long ago, the oldest first.
  Stream<List<Task>> watchTasks() => _store
      .watch('tasks')
      .map(
        (docs) =>
            docs.map(Task.fromDoc).toList()
              ..sort((a, b) => a.position.compareTo(b.position)),
      );

  Future<void> create(TaskPlan plan) => _store.merge('tasks/${newId()}', {
    ..._fields(plan),
    'position': DateTime.now().millisecondsSinceEpoch,
  });

  Future<void> change(String id, TaskPlan plan) =>
      _store.merge('tasks/$id', _fields(plan));

  Fields _fields(TaskPlan plan) => {
    'name': plan.name,
    'level': plan.level.name,
    'day': dateKey(plan.day),
    'remindAt': plan.remindMinute == null ? null : timeKey(plan.remindMinute!),
  };

  /// Null opens it again.
  Future<void> setDoneOn(String id, DateTime? day) =>
      _store.merge('tasks/$id', {'doneOn': day == null ? null : dateKey(day)});

  Future<void> delete(String id) => _store.delete('tasks/$id');

  /// Brings back a deleted task as it was.
  Future<void> putBack(Task task) => _store.merge('tasks/${task.id}', {
    'name': task.name,
    'level': task.level.name,
    'day': task.day,
    'remindAt': task.remindMinute == null ? null : timeKey(task.remindMinute!),
    'position': task.position,
    'doneOn': task.doneOn,
  });
}

final taskRepositoryProvider = Provider(
  (ref) => TaskRepository(ref.watch(docStoreProvider)),
);

final tasksProvider = StreamProvider(
  (ref) => ref.watch(taskRepositoryProvider).watchTasks(),
);
