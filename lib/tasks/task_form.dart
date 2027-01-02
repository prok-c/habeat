import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/pixel.dart';
import '../core/today.dart';
import '../reminders/remind_me.dart';
import '../routine/routine_models.dart';
import '../today/quest_menu.dart';
import '../today/switch_quest.dart';
import 'task_models.dart';
import 'task_repository.dart';

/// Makes a task in a window, or in a sheet changes [existing] or makes the
/// [weekly] quest into a task.
class TaskForm extends ConsumerStatefulWidget {
  const TaskForm({
    super.key,
    this.existing,
    this.weekly,
    this.name,
    this.header,
  });

  final Task? existing;
  final Activity? weekly;

  /// Holds the text when it has to outlive this window.
  final TextEditingController? name;

  /// Goes above the fields.
  final Widget? header;

  @override
  ConsumerState<TaskForm> createState() => _TaskFormState();
}

class _TaskFormState extends ConsumerState<TaskForm> {
  final _form = GlobalKey<FormState>();
  late final _name =
      widget.name ?? TextEditingController(text: widget.existing?.name);
  late var _level = widget.existing?.level ?? TaskLevel.medium;
  late DateTime _day =
      DateTime.tryParse(widget.existing?.day ?? '') ?? ref.read(todayProvider);
  late var _remindMinute =
      widget.existing?.remindMinute ??
      widget.weekly?.remindMinuteOn(_day.weekday);

  @override
  void dispose() {
    if (widget.name == null) _name.dispose();
    super.dispose();
  }

  void _save() {
    if (!_form.currentState!.validate()) return;
    final tasks = ref.read(taskRepositoryProvider);
    final plan = (
      name: _name.text.trim(),
      level: _level,
      day: _day,
      remindMinute: _remindMinute,
    );
    if (widget.existing case final task?) {
      tasks.change(task.id, plan);
    } else if (widget.weekly case final activity?) {
      offerUndo(
        ScaffoldMessenger.of(context),
        '${plan.name} is now just once',
        makeOnce(
          ProviderScope.containerOf(context, listen: false),
          activity,
          plan,
        ),
      );
    } else {
      tasks.create(plan);
    }
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final existing = widget.existing;
    final isNew = existing == null && widget.weekly == null;
    final fields = Form(
      key: _form,
      child: SizedBox(
        // As wide as the window for a weekly quest, to switch without a jump.
        width: double.maxFinite,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ?widget.header,
            TextFormField(
              controller: _name,
              autofocus: isNew,
              maxLength: maxTaskLength,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(labelText: isNew ? 'Task' : 'Name'),
              validator: (value) =>
                  (value ?? '').trim().isEmpty ? 'Enter a name' : null,
              onFieldSubmitted: (_) => _save(),
            ),
            const SizedBox(height: 12),
            Row(
              spacing: 8,
              children: [
                for (final level in TaskLevel.values)
                  Expanded(
                    child: PickButton(
                      level.label,
                      detail: '+${level.xp} XP',
                      selected: level == _level,
                      onTap: () => setState(() => _level = level),
                    ),
                  ),
              ],
            ),
            // There is nothing left to remind of once it is done.
            if (!(existing?.isDone ?? false)) ...[
              const SizedBox(height: 8),
              RemindMe(
                minute: _remindMinute,
                onMinute: (minute) => setState(() => _remindMinute = minute),
                day: _day,
                onDay: (day) => setState(() => _day = day),
              ),
            ],
          ],
        ),
      ),
    );
    if (!isNew) return EditSheet(onSave: _save, child: fields);
    return AlertDialog(
      title: const Text('Add a quest'),
      scrollable: true,
      content: fields,
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(onPressed: _save, child: const Text('Add')),
      ],
    );
  }
}
