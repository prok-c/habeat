import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/dates.dart';
import '../core/pixel.dart';
import '../core/theme.dart';
import '../core/today.dart';
import '../reminders/remind_me.dart';
import '../tasks/task_models.dart';
import '../today/quest_menu.dart';
import '../today/switch_quest.dart';
import 'routine_models.dart';
import 'routine_repository.dart';

/// Changes the name, the days and the reminder of a weekly quest, or picks them
/// to make a [task] into one.
class EditQuest extends ConsumerStatefulWidget {
  const EditQuest({
    super.key,
    this.activity,
    this.task,
    required this.name,
    required this.header,
  }) : assert((activity == null) != (task == null));

  final Activity? activity;
  final Task? task;

  /// Holds the text when it has to outlive this form.
  final TextEditingController name;

  /// Goes above the fields.
  final Widget header;

  @override
  ConsumerState<EditQuest> createState() => _EditQuestState();
}

class _EditQuestState extends ConsumerState<EditQuest> {
  late final _weekday = ref.read(todayProvider).weekday;
  late final Set<int> _before = {
    for (var day = 1; day <= 7; day++)
      if (_routine.on(day).contains(widget.activity?.id)) day,
  };
  late final _weekdays = {
    if (widget.activity == null) _weekday else ..._before,
  };
  late final _oldMinute = widget.task == null
      ? widget.activity?.remindMinuteOn(_weekday)
      : widget.task?.remindMinute;
  late var _minute = _oldMinute;

  /// Whether its days have different times, so that one can't be changed for
  /// all without asking.
  late final _hasManyTimes =
      _before
          .map((day) => widget.activity?.remindMinuteOn(day))
          .toSet()
          .length >
      1;
  var _onlyHere = true;
  String? _error;

  Routine get _routine => routineOn(
    ref.read(routinesProvider).value ?? [],
    ref.read(todayProvider),
  );

  bool get _isNewTime => _minute != _oldMinute;

  String? _problemWith(String name) {
    if (name.isEmpty) return 'Enter a name';
    final activities = ref.read(activitiesProvider).value ?? const {};
    final planned = {for (var day = 1; day <= 7; day++) ..._routine.on(day)}
      ..remove(widget.activity?.id);
    return planned.any(
          (id) => activities[id]?.name.toLowerCase() == name.toLowerCase(),
        )
        ? 'You already have this quest'
        : null;
  }

  void _save() {
    final name = widget.name.text.trim();
    final problem = _problemWith(name);
    if (problem != null || _weekdays.isEmpty) {
      setState(() => _error = problem);
      return;
    }
    if (widget.activity case final activity?) {
      _change(activity, name);
    } else if (widget.task case final task?) {
      _makeWeekly(task, name);
    }
    Navigator.pop(context);
  }

  Future<void> _makeWeekly(Task task, String name) async {
    final messenger = ScaffoldMessenger.of(context);
    final undo = await makeWeekly(
      ProviderScope.containerOf(context, listen: false),
      task,
      name: name,
      weekdays: {..._weekdays},
      remindMinute: _minute,
    );
    offerUndo(messenger, '$name is now every week', undo);
  }

  void _change(Activity activity, String name) {
    final repository = ref.read(routineRepositoryProvider);
    if (name != activity.name) repository.rename(activity.id, name);
    if (_isNewTime) {
      repository.remind(
        activity,
        _minute,
        onlyOn: _hasManyTimes && _onlyHere ? {_weekday} : null,
      );
    }
    if (!_weekdays.containsAll(_before) || !_before.containsAll(_weekdays)) {
      repository.planOn(
        _routine,
        ref.read(todayProvider),
        _weekdays,
        activity.id,
      );
    }
    // Otherwise it would seem to be gone.
    if (!_weekdays.contains(_weekday)) {
      final next = [for (var i = 1; i <= 7; i++) (_weekday + i - 1) % 7 + 1]
          .firstWhere(_weekdays.contains);
      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(
          SnackBar(content: Text('$name is next on ${weekdayNames[next - 1]}')),
        );
    }
  }

  @override
  Widget build(BuildContext context) => EditSheet(
    onSave: _weekdays.isEmpty ? null : _save,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        widget.header,
        TextField(
          controller: widget.name,
          maxLength: maxActivityLength,
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(labelText: 'Name', errorText: _error),
          onChanged: (_) {
            if (_error != null) setState(() => _error = null);
          },
          onSubmitted: (_) => _save(),
        ),
        const SizedBox(height: 8),
        const Text('Every', style: quietStyle),
        const SizedBox(height: 6),
        Row(
          spacing: 5,
          children: [
            for (var day = 1; day <= 7; day++)
              Expanded(
                child: PickButton(
                  weekdayNames[day - 1].substring(0, 3),
                  selected: _weekdays.contains(day),
                  onTap: () => setState(
                    () => _weekdays.contains(day)
                        ? _weekdays.remove(day)
                        : _weekdays.add(day),
                  ),
                ),
              ),
          ],
        ),
        if (_weekdays.isEmpty)
          const Padding(
            padding: EdgeInsets.only(top: 6),
            child: Text('Pick at least one day', style: quietStyle),
          ),
        const SizedBox(height: 8),
        RemindMe(
          minute: _minute,
          onMinute: (minute) => setState(() => _minute = minute),
        ),
        if (_hasManyTimes && _isNewTime) ...[
          const SizedBox(height: 8),
          const Text(
            'Its days have different times. Use this on',
            style: quietStyle,
          ),
          const SizedBox(height: 6),
          Row(
            spacing: 8,
            children: [
              for (final onlyHere in const [true, false])
                Expanded(
                  child: PickButton(
                    onlyHere
                        ? 'Only ${weekdayNames[_weekday - 1]}'
                        : 'All its days',
                    selected: onlyHere == _onlyHere,
                    onTap: () => setState(() => _onlyHere = onlyHere),
                  ),
                ),
            ],
          ),
        ],
      ],
    ),
  );
}
