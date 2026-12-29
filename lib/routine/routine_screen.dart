import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/dates.dart';
import '../core/pixel.dart';
import '../core/theme.dart';
import '../core/today.dart';
import 'routine_models.dart';
import 'routine_repository.dart';

/// The weekly plan, opened from the Routine tab. A change applies from today, and past days keep theirs.
class RoutineScreen extends ConsumerWidget {
  const RoutineScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final today = ref.watch(todayProvider);
    final routines = ref.watch(routinesProvider).value;
    final activities = ref.watch(activitiesProvider).value;
    if (routines == null || activities == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final routine = routineOn(routines, today);

    void save(int weekday, List<String> ids) => ref
        .read(routineRepositoryProvider)
        .setWeekday(routine, today, weekday, ids);

    return Scaffold(
      appBar: AppBar(title: const Text('Weekly routine')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
          children: [
            const Text(
              'Changes apply from today',
              textAlign: TextAlign.center,
              style: quietStyle,
            ),
            const SizedBox(height: 24),
            for (var weekday = 1; weekday <= 7; weekday++)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Panel(
                  padding: const EdgeInsets.fromLTRB(16, 4, 4, 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              weekdayNames[weekday - 1],
                              style: TextStyle(
                                color: weekday == today.weekday
                                    ? AppColors.gold
                                    : null,
                              ),
                            ),
                          ),
                          IconButton(
                            tooltip: 'Add to ${weekdayNames[weekday - 1]}',
                            onPressed: () => showDialog<void>(
                              context: context,
                              builder: (_) => _AddActivity(weekday: weekday),
                            ),
                            icon: const PixelIcon('add'),
                          ),
                        ],
                      ),
                      Wrap(
                        spacing: 8,
                        children: [
                          for (final id in routine.on(weekday))
                            if (activities[id] case final activity?)
                              InputChip(
                                label: Text(activity.name),
                                deleteIcon: const PixelIcon('close', size: 12),
                                deleteButtonTooltipMessage:
                                    'Remove ${activity.name}',
                                onDeleted: () => save(
                                  weekday,
                                  routine
                                      .on(weekday)
                                      .where((other) => other != id)
                                      .toList(),
                                ),
                              ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _AddActivity extends ConsumerStatefulWidget {
  const _AddActivity({required this.weekday});

  final int weekday;

  @override
  ConsumerState<_AddActivity> createState() => _AddActivityState();
}

class _AddActivityState extends ConsumerState<_AddActivity> {
  final _name = TextEditingController();

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _add(String name) async {
    name = name.trim();
    if (name.isEmpty) return;
    Navigator.pop(context);
    final repository = ref.read(routineRepositoryProvider);
    final today = ref.read(todayProvider);
    final activities = ref.read(activitiesProvider).value ?? const {};
    final routine = routineOn(ref.read(routinesProvider).value ?? [], today);
    final id =
        activities.values
            .where((a) => a.name.toLowerCase() == name.toLowerCase())
            .firstOrNull
            ?.id ??
        await repository.createActivity(name);
    final planned = routine.on(widget.weekday);
    if (planned.contains(id)) return;
    await repository.setWeekday(routine, today, widget.weekday, [
      ...planned,
      id,
    ]);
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
            .where((a) => !routine.on(widget.weekday).contains(a.id))
            .toList()
          ..sort((a, b) => a.name.compareTo(b.name));
    return AlertDialog(
      title: Text(weekdayNames[widget.weekday - 1]),
      scrollable: true,
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            controller: _name,
            autofocus: true,
            maxLength: maxActivityLength,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(labelText: 'New activity'),
            onSubmitted: _add,
          ),
          Wrap(
            spacing: 8,
            children: [
              for (final activity in others)
                ActionChip(
                  label: Text(activity.name),
                  onPressed: () => _add(activity.name),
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
          onPressed: () => _add(_name.text),
          child: const Text('Add'),
        ),
      ],
    );
  }
}
