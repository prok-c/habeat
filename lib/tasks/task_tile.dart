import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../reminders/remind_me.dart';
import '../sound/sound_effects.dart';
import '../today/edit_any_quest.dart';
import '../today/quest_menu.dart';
import '../today/tick_tile.dart';
import 'task_models.dart';
import 'task_repository.dart';

/// A task among the quests of [day].
class TaskTile extends ConsumerWidget {
  const TaskTile(this.task, {super.key, required this.day});

  final Task task;
  final DateTime day;

  /// The day while it is ahead, and the time until the day is over.
  Iterable<String> _when(BuildContext context) sync* {
    final planned = DateTime.tryParse(task.day);
    if (task.isDone || planned == null || planned.isBefore(day)) return;
    if (planned.isAfter(day)) {
      final name = dayName(planned, day);
      yield name == 'Tomorrow' ? 'tomorrow' : name;
    }
    if (task.remindMinute case final minute?) yield clock(context, minute);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) => TickTile(
    name: task.name,
    detail: [
      'Once',
      task.level.label.toLowerCase(),
      ..._when(context),
    ].join(', '),
    daysOverdue: task.daysOverdue(day),
    xp: task.level.xp,
    done: task.isDone,
    onChanged: (done) {
      ref
          .read(soundsProvider)
          .play(done ? SoundEffect.tick : SoundEffect.untick);
      ref.read(taskRepositoryProvider).setDoneOn(task.id, done ? day : null);
    },
    action: QuestMenu(
      name: task.name,
      editDetail: task.isDone
          ? 'Name, how often, XP'
          : 'Name, how often, XP, reminder',
      deleteDetail: task.isDone
          ? 'Takes back its ${task.level.xp} XP'
          : 'You can undo it',
      editor: (_) => EditAnyQuest.once(task),
      onDelete: () {
        final tasks = ref.read(taskRepositoryProvider)..delete(task.id);
        return () => tasks.putBack(task);
      },
    ),
  );
}
