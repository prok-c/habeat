import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/dates.dart';
import '../core/theme.dart';
import '../core/today.dart';
import '../reminders/remind_me.dart';
import 'routine_models.dart';
import 'routine_repository.dart';

/// Adds a new activity, or one used before, to the weekly routine.
class AddActivity extends ConsumerStatefulWidget {
  /// To one [weekday].
  const AddActivity({super.key, required this.weekday})
    : picksDays = false,
      name = null,
      header = null;

  /// To the weekdays picked in the window, which starts with [weekday].
  const AddActivity.onDays({
    super.key,
    required this.weekday,
    this.name,
    this.header,
  }) : picksDays = true;

  final int weekday;
  final bool picksDays;

  /// Holds the text when it has to outlive this window.
  final TextEditingController? name;

  /// Goes above the fields.
  final Widget? header;

  @override
  ConsumerState<AddActivity> createState() => _AddActivityState();
}

class _AddActivityState extends ConsumerState<AddActivity> {
  late final _name = widget.name ?? TextEditingController();
  late final _weekdays = {widget.weekday};
  int? _remindMinute;

  @override
  void dispose() {
    if (widget.name == null) _name.dispose();
    super.dispose();
  }

  Future<void> _add(String name) async {
    name = name.trim();
    if (name.isEmpty || _weekdays.isEmpty) return;
    Navigator.pop(context);
    final repository = ref.read(routineRepositoryProvider);
    final today = ref.read(todayProvider);
    final activities = ref.read(activitiesProvider).value ?? const {};
    final routine = routineOn(ref.read(routinesProvider).value ?? [], today);
    final known = activities.values
        .where((a) => a.name.toLowerCase() == name.toLowerCase())
        .firstOrNull;
    if (known != null && _remindMinute != null) {
      // Its other days keep the times they have.
      await repository.remind(known, _remindMinute, onlyOn: {..._weekdays});
    }
    final id =
        known?.id ??
        await repository.createActivity(name, remindMinute: _remindMinute);
    if (_weekdays.every((day) => routine.on(day).contains(id))) return;
    await repository.addTo(routine, today, _weekdays, id);
  }

  @override
  Widget build(BuildContext context) {
    final activities = ref.watch(activitiesProvider).value ?? const {};
    final routine = routineOn(
      ref.watch(routinesProvider).value ?? [],
      ref.watch(todayProvider),
    );
    final others =
        activities.values
            .where(
              (a) => !_weekdays.every((day) => routine.on(day).contains(a.id)),
            )
            .toList()
          ..sort((a, b) => a.name.compareTo(b.name));
    return AlertDialog(
      title: Text(
        widget.picksDays ? 'Add a quest' : weekdayNames[widget.weekday - 1],
      ),
      scrollable: true,
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ?widget.header,
          if (widget.picksDays) ...[
            const Text('Every', style: quietStyle),
            Wrap(
              spacing: 8,
              children: [
                for (var day = 1; day <= 7; day++)
                  FilterChip(
                    label: Text(weekdayNames[day - 1].substring(0, 3)),
                    tooltip: weekdayNames[day - 1],
                    selected: _weekdays.contains(day),
                    selectedColor: AppColors.gold,
                    labelStyle: _weekdays.contains(day)
                        ? Theme.of(context).textTheme.bodySmall!
                              .copyWith(color: AppColors.background)
                        : null,
                    onSelected: (isPicked) => setState(
                      () =>
                          isPicked ? _weekdays.add(day) : _weekdays.remove(day),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),
          ],
          TextField(
            controller: _name,
            autofocus: true,
            maxLength: maxActivityLength,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(labelText: 'New activity'),
            onSubmitted: _add,
          ),
          RemindMe(
            minute: _remindMinute,
            onMinute: (minute) => setState(() => _remindMinute = minute),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: [
              for (final activity in others)
                ActionChip(
                  label: Text(activity.name),
                  onPressed: _weekdays.isEmpty
                      ? null
                      : () => _add(activity.name),
                ),
            ],
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _weekdays.isEmpty ? null : () => _add(_name.text),
          child: const Text('Add'),
        ),
      ],
    );
  }
}
