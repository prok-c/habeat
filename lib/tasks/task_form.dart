import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/pixel.dart';
import '../core/theme.dart';
import '../core/today.dart';
import '../reminders/remind_me.dart';
import 'task_models.dart';
import 'task_repository.dart';

/// Makes a task, or changes or deletes [existing].
class TaskForm extends ConsumerStatefulWidget {
  const TaskForm({super.key, this.existing, this.name, this.header});

  final Task? existing;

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
  late var _remindMinute = widget.existing?.remindMinute;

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
    } else {
      tasks.create(plan);
    }
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final existing = widget.existing;
    return AlertDialog(
      title: Text(existing == null ? 'Add a quest' : 'Change task'),
      scrollable: true,
      content: Form(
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
                autofocus: existing == null,
                maxLength: maxTaskLength,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(labelText: 'Task'),
                validator: (value) =>
                    (value ?? '').trim().isEmpty ? 'Enter a task' : null,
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
              const SizedBox(height: 8),
              RemindMe(
                minute: _remindMinute,
                onMinute: (minute) => setState(() => _remindMinute = minute),
                day: _day,
                onDay: (day) => setState(() => _day = day),
              ),
            ],
          ),
        ),
      ),
      actionsAlignment: existing == null
          ? MainAxisAlignment.end
          : MainAxisAlignment.spaceBetween,
      actions: [
        if (existing != null)
          TextButton(
            style: TextButton.styleFrom(foregroundColor: AppColors.danger),
            onPressed: () {
              ref.read(taskRepositoryProvider).delete(existing.id);
              Navigator.pop(context);
            },
            child: const Text('Delete'),
          ),
        Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 8,
          children: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: _save,
              child: Text(existing == null ? 'Add' : 'Save'),
            ),
          ],
        ),
      ],
    );
  }
}
