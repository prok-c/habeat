import 'dart:math';

import '../core/dates.dart';
import '../data/doc_store.dart';

const maxTaskLength = 40;

/// How much work a task is, and so what it earns. The names are stored.
enum TaskLevel {
  easy('Easy', 5),
  medium('Medium', 10),
  hard('Hard', 20);

  const TaskLevel(this.label, this.xp);

  final String label;
  final int xp;
}

/// Something to do once, outside the weekly routine. It earns XP and leaves
/// the fire alone.
class Task {
  const Task({
    required this.id,
    required this.name,
    this.level = TaskLevel.medium,
    required this.day,
    this.remindMinute,
    this.position = 0,
    this.doneOn,
  });

  Task.fromDoc(Doc doc)
    : id = doc.id,
      name = doc.fields['name'] as String? ?? '',
      level =
          TaskLevel.values.asNameMap()[doc.fields['level']] ?? TaskLevel.medium,
      day = doc.fields['day'] as String? ?? '',
      remindMinute = minuteOf(doc.fields['remindAt']),
      position = doc.fields['position'] as int? ?? 0,
      doneOn = doc.fields['doneOn'] as String?;

  final String id;
  final String name;
  final TaskLevel level;

  /// Date key of the day it was meant for.
  final String day;

  /// When to be reminded on [day], in minutes after midnight, or null.
  final int? remindMinute;
  final int position;

  /// Date key of the day it was done, or null while it is still open.
  final String? doneOn;

  bool get isDone => doneOn != null;

  /// How many days it has been waiting since the day it was meant for.
  int daysOverdue(DateTime today) {
    final planned = DateTime.tryParse(day);
    if (isDone || planned == null) return 0;
    return max(0, daysBetween(planned, today));
  }
}

/// The tasks to show on a day: those done on it, and [withOpen] every one that
/// is still open.
List<Task> tasksOn(
  Iterable<Task> tasks,
  DateTime day, {
  required bool withOpen,
}) {
  final key = dateKey(day);
  return [
    for (final task in tasks)
      if (task.isDone ? task.doneOn == key : withOpen) task,
  ];
}
