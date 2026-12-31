import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/dates.dart';
import '../core/pixel.dart';
import '../core/theme.dart';
import '../core/today.dart';
import '../reminders/remind_me.dart';
import '../reminders/reminder_phone.dart';
import 'quest_times.dart';
import 'add_activity.dart';
import 'routine_models.dart';
import 'routine_repository.dart';

/// The weekly plan, opened from the Routine tab. A change applies from today, and past days keep theirs.
class RoutineScreen extends ConsumerWidget {
  const RoutineScreen({super.key, this.isGuided = false});

  /// Whether it is the last part of the guide. Then the way out is forward.
  final bool isGuided;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final today = ref.watch(todayProvider);
    final routines = ref.watch(routinesProvider).value;
    final activities = ref.watch(activitiesProvider).value;
    if (routines == null || activities == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final routine = routineOn(routines, today);
    final canRemind = ref.watch(reminderPhoneProvider) != null;

    void save(int weekday, List<String> ids) => ref
        .read(routineRepositoryProvider)
        .setWeekday(routine, today, weekday, ids);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Weekly routine'),
        automaticallyImplyLeading: !isGuided,
      ),
      bottomNavigationBar: isGuided ? const _GoToCamp() : null,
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
                              builder: (_) => AddActivity(weekday: weekday),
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
                                label: Text.rich(
                                  TextSpan(
                                    text: activity.name,
                                    children: [
                                      if (activity.remindMinuteOn(weekday)
                                          case final minute?)
                                        TextSpan(
                                          text: '  ${clock(context, minute)}',
                                          style: const TextStyle(
                                            color: AppColors.gold,
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                                tooltip: canRemind
                                    ? 'Reminder for ${activity.name}'
                                    : null,
                                onPressed: canRemind
                                    ? () => showDialog<void>(
                                        context: context,
                                        builder: (_) => QuestTimes(
                                          activity: activity,
                                          weekday: weekday,
                                          hasOtherDays: [
                                            for (var day = 1; day <= 7; day++)
                                              if (day != weekday)
                                                ...routine.on(day),
                                          ].contains(id),
                                        ),
                                      )
                                    : null,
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

class _GoToCamp extends StatelessWidget {
  const _GoToCamp();

  @override
  Widget build(BuildContext context) => SafeArea(
    child: Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
      child: Align(
        alignment: Alignment.centerRight,
        heightFactor: 1,
        child: FilledButton.icon(
          onPressed: () =>
              Navigator.popUntil(context, (route) => route.isFirst),
          iconAlignment: IconAlignment.end,
          icon: const PixelIcon('next', size: 18, color: AppColors.background),
          label: const Text('Go to camp'),
        ),
      ),
    ),
  );
}
