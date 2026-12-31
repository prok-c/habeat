import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/pixel.dart';
import '../core/theme.dart';
import '../sound/sound_effects.dart';
import '../today/tick_tile.dart';
import 'task_form.dart';
import 'task_models.dart';
import 'task_repository.dart';

/// A task among the quests of [day].
class TaskTile extends ConsumerWidget {
  const TaskTile(this.task, {super.key, required this.day});

  final Task task;
  final DateTime day;

  @override
  Widget build(BuildContext context, WidgetRef ref) => TickTile(
    name: task.name,
    detail: 'Once, ${task.level.label.toLowerCase()}',
    daysOverdue: task.daysOverdue(day),
    xp: task.level.xp,
    done: task.isDone,
    onChanged: (done) {
      ref
          .read(soundsProvider)
          .play(done ? SoundEffect.tick : SoundEffect.untick);
      ref.read(taskRepositoryProvider).setDoneOn(task.id, done ? day : null);
    },
    // Deleting a done one would take its XP away.
    action: task.isDone
        ? null
        : IconButton(
            tooltip: 'Change ${task.name}',
            onPressed: () => showDialog<void>(
              context: context,
              builder: (_) => TaskForm(existing: task),
            ),
            icon: const PixelIcon('edit', color: AppColors.quietText),
          ),
  );
}
