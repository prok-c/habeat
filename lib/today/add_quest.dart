import 'package:material_ui/material_ui.dart';

import '../routine/add_activity.dart';
import '../tasks/task_form.dart';
import 'how_often.dart';

/// Adds something to do, either to the weekly routine or as a task.
class AddQuest extends StatefulWidget {
  const AddQuest({super.key, required this.weekday});

  final int weekday;

  @override
  State<AddQuest> createState() => _AddQuestState();
}

class _AddQuestState extends State<AddQuest> {
  /// Both windows use it, so that switching keeps what was typed.
  final _name = TextEditingController();
  var _isOnce = false;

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
    );
    return _isOnce
        ? TaskForm(name: _name, header: header)
        : AddActivity.onDays(
            weekday: widget.weekday,
            name: _name,
            header: header,
          );
  }
}
