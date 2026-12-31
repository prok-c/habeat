import 'package:material_ui/material_ui.dart';

import '../core/pixel.dart';
import '../routine/add_activity.dart';
import '../tasks/task_form.dart';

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
    final header = Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        spacing: 8,
        children: [
          for (final isOnce in const [false, true])
            Expanded(
              child: PickButton(
                isOnce ? 'Just once' : 'Every week',
                selected: isOnce == _isOnce,
                onTap: () => setState(() => _isOnce = isOnce),
              ),
            ),
        ],
      ),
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
