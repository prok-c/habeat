import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/dates.dart';
import '../core/theme.dart';
import '../core/today.dart';
import '../logs/day_editor.dart';
import '../logs/log_form.dart';
import '../logs/log_models.dart';
import '../logs/log_repository.dart';
import '../routine/routine_models.dart';
import '../routine/routine_repository.dart';

/// Opens on today. The arrows reach earlier days, to fill in what was missed.
class TodayScreen extends ConsumerStatefulWidget {
  const TodayScreen({super.key, required this.onEditRoutine});

  final VoidCallback onEditRoutine;

  @override
  ConsumerState<TodayScreen> createState() => _TodayScreenState();
}

class _TodayScreenState extends ConsumerState<TodayScreen> {
  var _daysAgo = 0;

  @override
  Widget build(BuildContext context) {
    ref.listen(todayProvider, (_, _) => setState(() => _daysAgo = 0));
    final day = addDays(ref.watch(todayProvider), -_daysAgo);
    final logs = ref.watch(logsProvider).value;
    final routines = ref.watch(routinesProvider).value;
    final activities = ref.watch(activitiesProvider).value;
    final done = ref.watch(doneProvider).value;
    if (logs == null ||
        routines == null ||
        activities == null ||
        done == null) {
      return const Center(child: CircularProgressIndicator());
    }

    final routine = routineOn(routines, day);
    final planned = [for (final id in routine.on(day.weekday)) ?activities[id]];
    final doneToday = done[dateKey(day)] ?? const {};
    final yearLogs = logs.where((log) => log.year == day.year).toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
      children: [
        Row(
          children: [
            IconButton(
              tooltip: 'Previous day',
              onPressed: () => setState(() => _daysAgo++),
              icon: const Icon(Icons.chevron_left),
            ),
            Expanded(
              child: Column(
                children: [
                  Text(
                    _daysAgo == 0 ? 'Today' : weekdayNames[day.weekday - 1],
                    style: const TextStyle(fontSize: 32),
                  ),
                  Text(
                    _daysAgo == 0
                        ? '${weekdayNames[day.weekday - 1]}, ${longDate(day)}'
                        : longDate(day),
                    style: const TextStyle(color: AppColors.quietText),
                  ),
                ],
              ),
            ),
            IconButton(
              tooltip: 'Next day',
              onPressed: _daysAgo == 0
                  ? null
                  : () => setState(() => _daysAgo--),
              icon: const Icon(Icons.chevron_right),
            ),
          ],
        ),
        SectionTitle(
          planned.isEmpty
              ? 'Routine'
              : 'Routine  '
                    '${planned.where((a) => doneToday.contains(a.id)).length}'
                    '/${planned.length}',
        ),
        if (planned.isEmpty)
          Panel(
            onTap: widget.onEditRoutine,
            child: Text(
              routine.isEmpty
                  ? 'Set up your weekly routine'
                  : 'Nothing planned for this day',
            ),
          ),
        for (final activity in planned)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: _ActivityTile(
              activity: activity,
              done: doneToday.contains(activity.id),
              onChanged: (value) => ref
                  .read(routineRepositoryProvider)
                  .setDone(day, activity.id, value),
            ),
          ),
        const SectionTitle('Logs'),
        for (final log in yearLogs)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: _LogTile(log: log, day: day),
          ),
        if (yearLogs.isEmpty)
          Panel(
            onTap: () => showLogForm(context, year: day.year),
            child: Text('Create a log for ${day.year}'),
          ),
      ],
    );
  }
}

class _ActivityTile extends StatelessWidget {
  const _ActivityTile({
    required this.activity,
    required this.done,
    required this.onChanged,
  });

  final Activity activity;
  final bool done;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => Material(
    color: AppColors.card,
    borderRadius: BorderRadius.circular(14),
    clipBehavior: Clip.antiAlias,
    child: CheckboxListTile(
      value: done,
      onChanged: (value) => onChanged(value ?? false),
      controlAffinity: ListTileControlAffinity.leading,
      title: Text(
        activity.name,
        style: TextStyle(color: done ? AppColors.quietText : Colors.white),
      ),
    ),
  );
}

class _LogTile extends ConsumerWidget {
  const _LogTile({required this.log, required this.day});

  final Log log;
  final DateTime day;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final entry =
        ref.watch(daysProvider(log.id)).value?[dateKey(day)] ?? DayEntry.empty;
    final color = entry.color;
    return Panel(
      onTap: () => showDayEditor(context, log: log, day: day),
      child: Row(
        children: [
          Semantics(
            label: color == null ? 'No color yet' : null,
            child: Container(
              width: 24,
              height: 24,
              decoration: BoxDecoration(
                color: color == null ? AppColors.emptyDay : hexColor(color),
                borderRadius: BorderRadius.circular(7),
                border: Border.all(color: AppColors.outline),
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(child: Text(log.title)),
          if (entry.hasText)
            const Icon(
              Icons.notes,
              size: 18,
              color: AppColors.quietText,
              semanticLabel: 'Has a note',
            ),
        ],
      ),
    );
  }
}
