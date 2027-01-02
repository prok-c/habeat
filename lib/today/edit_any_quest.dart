import 'package:material_ui/material_ui.dart';

import '../game/progress.dart';
import '../routine/edit_quest.dart';
import '../routine/routine_models.dart';
import '../tasks/task_form.dart';
import '../tasks/task_models.dart';
import 'how_often.dart';

/// Edits a weekly quest or a task, and can make one into the other.
class EditAnyQuest extends StatefulWidget {
  const EditAnyQuest.weekly(Activity this.activity, {super.key}) : task = null;
  const EditAnyQuest.once(Task this.task, {super.key}) : activity = null;

  final Activity? activity;
  final Task? task;

  @override
  State<EditAnyQuest> createState() => _EditAnyQuestState();
}

class _EditAnyQuestState extends State<EditAnyQuest> {
  /// Both forms use it, so that switching keeps what was typed.
  late final _name = TextEditingController(
    text: widget.activity?.name ?? widget.task?.name,
  );
  late final _wasOnce = widget.task != null;
  late var _isOnce = _wasOnce;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final header = HowOften(
      isOnce: _isOnce,
      onChanged: (isOnce) => setState(() => _isOnce = isOnce),
      detail: _isOnce == _wasOnce
          ? null
          : _isOnce
          ? 'It leaves your week. Past days and XP stay.'
          : 'Weekly quests earn $xpPerActivity XP each time.',
    );
    return _isOnce
        ? TaskForm(
            existing: widget.task,
            weekly: widget.activity,
            name: _name,
            header: header,
          )
        : EditQuest(
            activity: widget.activity,
            task: widget.task,
            name: _name,
            header: header,
          );
  }
}
