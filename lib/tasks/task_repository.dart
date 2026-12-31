import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/dates.dart';
import '../data/doc_store.dart';
import '../data/providers.dart';
import 'task_models.dart';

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

  Future<void> create(String name, TaskLevel level, DateTime day) =>
      _store.merge('tasks/${newId()}', {
        'name': name,
        'level': level.name,
        'day': dateKey(day),
        'position': DateTime.now().millisecondsSinceEpoch,
      });

  Future<void> change(String id, String name, TaskLevel level) =>
      _store.merge('tasks/$id', {'name': name, 'level': level.name});

  /// Null opens it again.
  Future<void> setDoneOn(String id, DateTime? day) =>
      _store.merge('tasks/$id', {'doneOn': day == null ? null : dateKey(day)});

  Future<void> delete(String id) => _store.delete('tasks/$id');
}

final taskRepositoryProvider = Provider(
  (ref) => TaskRepository(ref.watch(docStoreProvider)),
);

final tasksProvider = StreamProvider(
  (ref) => ref.watch(taskRepositoryProvider).watchTasks(),
);
