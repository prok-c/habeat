import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../analytics/analytics_button.dart';
import '../camp/camp_scene.dart';
import '../core/dates.dart';
import '../core/pixel.dart';
import '../core/theme.dart';
import '../core/today.dart';
import '../game/progress.dart';
import '../game/progress_provider.dart';
import '../logs/day_editor.dart';
import '../logs/log_form.dart';
import '../logs/log_models.dart';
import '../logs/log_repository.dart';
import '../profile/profile_button.dart';
import '../reminders/remind_me.dart';
import '../routine/edit_quest.dart';
import '../routine/routine_models.dart';
import '../routine/routine_repository.dart';
import '../routine/routine_screen.dart';
import '../sound/sound_effects.dart';
import '../tasks/task_models.dart';
import '../tasks/task_repository.dart';
import '../tasks/task_tile.dart';
import 'add_quest.dart';
import 'quest_menu.dart';
import 'tick_tile.dart';

/// The Routine tab. It opens on today's part of the weekly routine. The arrows reach earlier days, to fill in what was missed.
class TodayScreen extends ConsumerStatefulWidget {
  const TodayScreen({super.key, required this.onFocus});

  /// Opens the timer for an activity.
  final ValueChanged<String> onFocus;

  @override
  ConsumerState<TodayScreen> createState() => _TodayScreenState();
}

class _TodayScreenState extends ConsumerState<TodayScreen> {
  var _daysAgo = 0;

  /// Takes a quest off the week, and returns how to undo that.
  VoidCallback _delete(String id) {
    // The undo may come after this tab is closed.
    final container = ProviderScope.containerOf(context, listen: false);
    final repository = ref.read(routineRepositoryProvider);
    Routine current() => routineOn(
      container.read(routinesProvider).value ?? const [],
      container.read(todayProvider),
    );
    final before = current();
    repository.planOn(before, container.read(todayProvider), const {}, id);
    return () => repository.putBack(
      current(),
      container.read(todayProvider),
      before,
      id,
    );
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(todayProvider, (_, _) => setState(() => _daysAgo = 0));
    final day = addDays(ref.watch(todayProvider), -_daysAgo);
    final logs = ref.watch(logsProvider).value;
    final routines = ref.watch(routinesProvider).value;
    final activities = ref.watch(activitiesProvider).value;
    final done = ref.watch(doneProvider).value;
    final tasks = ref.watch(tasksProvider).value;
    final progress = ref.watch(progressProvider);
    if (logs == null ||
        routines == null ||
        activities == null ||
        done == null ||
        tasks == null ||
        progress == null) {
      return const Center(child: CircularProgressIndicator());
    }

    final routine = routineOn(routines, day);
    final planned = [for (final id in routine.on(day.weekday)) ?activities[id]];
    final doneToday = done[dateKey(day)] ?? const {};
    final yearLogs = logs.where((log) => log.year == day.year).toList();

    final shownTasks = tasksOn(tasks, day, withOpen: _daysAgo == 0);
    final questCount = planned.length + shownTasks.length;
    final finished =
        planned.where((a) => doneToday.contains(a.id)).length +
        shownTasks.where((task) => task.isDone).length;
    final text = Theme.of(context).textTheme;

    return ListView(
      padding: EdgeInsets.zero,
      children: [
        CampScene(child: _LevelBar(progress)),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  IconButton(
                    tooltip: 'Previous day',
                    onPressed: () => setState(() => _daysAgo++),
                    icon: const PixelIcon('next', flipped: true),
                  ),
                  Expanded(
                    child: Column(
                      children: [
                        Text(
                          _daysAgo == 0
                              ? 'Today'
                              : weekdayNames[day.weekday - 1],
                          style: text.headlineLarge,
                        ),
                        Text(
                          _daysAgo == 0
                              ? '${weekdayNames[day.weekday - 1]}, '
                                    '${day.day} ${monthNames[day.month - 1]}'
                              : longDate(day),
                          textAlign: TextAlign.center,
                          style: quietStyle,
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Next day',
                    disabledColor: AppColors.outline,
                    onPressed: _daysAgo == 0
                        ? null
                        : () => setState(() => _daysAgo--),
                    icon: const PixelIcon('next'),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              _Fire(progress),
              SectionTitle(
                'Quests',
                trailing: questCount == 0 ? null : '$finished of $questCount',
                // A change to the routine only counts from today on.
                action: _daysAgo > 0
                    ? null
                    : IconButton(
                        tooltip: 'Add a quest',
                        onPressed: () => showDialog<void>(
                          context: context,
                          builder: (_) => AddQuest(weekday: day.weekday),
                        ),
                        icon: const PixelIcon('add', color: AppColors.gold),
                      ),
              ),
              if (questCount == 0 && !routine.isEmpty)
                const Padding(
                  padding: EdgeInsets.fromLTRB(4, 0, 4, 14),
                  child: Text(
                    'Nothing planned for this day',
                    style: quietStyle,
                  ),
                ),
              for (final activity in planned)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: TickTile(
                    name: activity.name,
                    detail: [
                      if (activity.remindMinuteOn(day.weekday)
                          case final minute?)
                        clock(context, minute),
                      if (progress.habits[activity.id]?.current
                          case final streak? when streak > 1)
                        '$streak in a row',
                    ].join(', '),
                    xp: xpPerActivity,
                    done: doneToday.contains(activity.id),
                    // On earlier days there is nothing left to time, and a
                    // change to the routine only counts from today on.
                    action: _daysAgo > 0
                        ? null
                        : Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                tooltip: 'Focus on ${activity.name}',
                                onPressed: () => widget.onFocus(activity.id),
                                icon: const PixelIcon(
                                  'focus',
                                  color: AppColors.quietText,
                                ),
                              ),
                              QuestMenu(
                                name: activity.name,
                                editDetail: 'Name, days, reminder',
                                deleteDetail: 'Past days and XP stay',
                                editor: (_) => EditQuest(
                                  activity: activity,
                                  weekday: day.weekday,
                                ),
                                onDelete: () => _delete(activity.id),
                              ),
                            ],
                          ),
                    onChanged: (value) {
                      ref
                          .read(soundsProvider)
                          .play(value ? SoundEffect.tick : SoundEffect.untick);
                      ref
                          .read(routineRepositoryProvider)
                          .setDone(day, activity.id, value);
                    },
                  ),
                ),
              for (final task in shownTasks)
                Padding(
                  key: ValueKey(task.id),
                  padding: const EdgeInsets.only(bottom: 10),
                  child: TaskTile(task, day: day),
                ),
              Panel(
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) => const RoutineScreen(),
                  ),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        routine.isEmpty
                            ? 'Set up your weekly routine'
                            : 'Weekly routine',
                      ),
                    ),
                    const PixelIcon('next'),
                  ],
                ),
              ),
              SectionTitle(
                'Logs',
                trailing: '+$xpPerLoggedDay XP each',
                action: IconButton(
                  tooltip: 'New log',
                  onPressed: () => showLogForm(context, year: day.year),
                  icon: const PixelIcon('add', color: AppColors.gold),
                ),
              ),
              for (final log in yearLogs)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: _LogTile(log: log, day: day),
                ),
              if (yearLogs.isEmpty)
                Panel(
                  onTap: () => showLogForm(context, year: day.year),
                  child: Text('Create a log for ${day.year}'),
                ),
              const AnalyticsButton(),
            ],
          ),
        ),
      ],
    );
  }
}

class _LevelBar extends StatelessWidget {
  const _LevelBar(this.progress);

  final Progress progress;

  @override
  Widget build(BuildContext context) => Row(
    spacing: 10,
    children: [
      const ProfileButton(),
      Text(
        'LV ${progress.level}',
        style: Theme.of(context).textTheme.titleLarge!
            .copyWith(color: AppColors.gold),
      ),
      Expanded(child: PixelBar(progress.xpInLevel / progress.xpForNextLevel)),
      Text(
        '${progress.xpInLevel}/${progress.xpForNextLevel} XP',
        style: quietStyle.copyWith(color: AppColors.text),
      ),
    ],
  );
}

class _Fire extends StatelessWidget {
  const _Fire(this.progress);

  final Progress progress;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisAlignment: MainAxisAlignment.center,
    spacing: 12,
    children: [
      const Sprite('fire', size: 48),
      Flexible(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              progress.fire.current == 1
                  ? '1 day'
                  : '${progress.fire.current} days',
              style: Theme.of(context).textTheme.titleLarge!
                  .copyWith(color: AppColors.gold),
            ),
            Text(
              progress.fedToday
                  ? 'The fire is burning'
                  : progress.fire.current == 0
                  ? 'Do half your routine to light it'
                  : 'Do half your routine to keep it lit',
              style: quietStyle,
            ),
          ],
        ),
      ),
    ],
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
    // A day with only a score or a note is green, like a quest that is done.
    final color = switch (entry.color) {
      final hex? => hexColor(hex),
      null => entry.isEmpty ? null : AppColors.green,
    };
    return Panel(
      onTap: () => showDayEditor(context, log: log, day: day),
      child: Row(
        children: [
          Semantics(
            label: color == null ? 'Not filled in yet' : 'Filled in',
            child: Swatch(
              color: color,
              child: color == null
                  ? null
                  : PixelIcon(
                      'check',
                      size: 18,
                      color: color.computeLuminance() < 0.18
                          ? AppColors.text
                          : AppColors.background,
                    ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(child: Text(log.title)),
          if (entry.score case final score?)
            Padding(
              padding: const EdgeInsets.only(left: 12),
              child: Text('$score/$maxScore', style: quietStyle),
            ),
          if (entry.note.isNotEmpty)
            Semantics(
              label: 'Has a note',
              child: const PixelIcon('note', color: AppColors.quietText),
            ),
        ],
      ),
    );
  }
}
