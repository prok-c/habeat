import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/dates.dart';
import '../core/pixel.dart';
import '../core/theme.dart';
import '../core/today.dart';
import '../reminders/remind_me.dart';
import '../today/quest_menu.dart';
import 'routine_models.dart';
import 'routine_repository.dart';

/// Changes the name, the days and the reminder of a weekly quest, from its
/// place on [weekday].
class EditQuest extends ConsumerStatefulWidget {
  const EditQuest({super.key, required this.activity, required this.weekday});

  final Activity activity;
  final int weekday;

  @override
  ConsumerState<EditQuest> createState() => _EditQuestState();
}

class _EditQuestState extends ConsumerState<EditQuest> {
  late final _name = TextEditingController(text: widget.activity.name);
  late final Set<int> _before = {
    for (var day = 1; day <= 7; day++)
      if (_routine.on(day).contains(widget.activity.id)) day,
  };
  late final _weekdays = {..._before};
  late var _minute = widget.activity.remindMinuteOn(widget.weekday);

  /// Whether its days have different times, so that one can't be changed for
  /// all without asking.
  late final _hasManyTimes =
      _before.map(widget.activity.remindMinuteOn).toSet().length > 1;
  var _onlyHere = true;
  String? _error;

  Routine get _routine => routineOn(
    ref.read(routinesProvider).value ?? [],
    ref.read(todayProvider),
  );

  bool get _isNewTime =>
      _minute != widget.activity.remindMinuteOn(widget.weekday);

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  String? _problemWith(String name) {
    if (name.isEmpty) return 'Enter a name';
    final activities = ref.read(activitiesProvider).value ?? const {};
    final planned = {for (var day = 1; day <= 7; day++) ..._routine.on(day)}
      ..remove(widget.activity.id);
    return planned.any(
          (id) => activities[id]?.name.toLowerCase() == name.toLowerCase(),
        )
        ? 'You already have this quest'
        : null;
  }

  void _save() {
    final activity = widget.activity;
    final name = _name.text.trim();
    final problem = _problemWith(name);
    if (problem != null || _weekdays.isEmpty) {
      setState(() => _error = problem);
      return;
    }
    final repository = ref.read(routineRepositoryProvider);
    if (name != activity.name) repository.rename(activity.id, name);
    if (_isNewTime) {
      repository.remind(
        activity,
        _minute,
        onlyOn: _hasManyTimes && _onlyHere ? {widget.weekday} : null,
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
    if (!_weekdays.contains(widget.weekday)) {
      final next = [
        for (var i = 1; i <= 7; i++) (widget.weekday + i - 1) % 7 + 1,
      ].firstWhere(_weekdays.contains);
      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(
          SnackBar(content: Text('$name is next on ${weekdayNames[next - 1]}')),
        );
    }
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => EditSheet(
    onSave: _weekdays.isEmpty ? null : _save,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: _name,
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
                        ? 'Only ${weekdayNames[widget.weekday - 1]}'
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
