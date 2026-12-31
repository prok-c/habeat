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
import '../routine/add_activity.dart';
import '../routine/routine_models.dart';
import '../routine/routine_repository.dart';
import '../routine/routine_screen.dart';
import '../sound/sound_effects.dart';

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

  @override
  Widget build(BuildContext context) {
    ref.listen(todayProvider, (_, _) => setState(() => _daysAgo = 0));
    final day = addDays(ref.watch(todayProvider), -_daysAgo);
    final logs = ref.watch(logsProvider).value;
    final routines = ref.watch(routinesProvider).value;
    final activities = ref.watch(activitiesProvider).value;
    final done = ref.watch(doneProvider).value;
    final progress = ref.watch(progressProvider);
    if (logs == null ||
        routines == null ||
        activities == null ||
        done == null ||
        progress == null) {
      return const Center(child: CircularProgressIndicator());
    }

    final routine = routineOn(routines, day);
    final planned = [for (final id in routine.on(day.weekday)) ?activities[id]];
    final doneToday = done[dateKey(day)] ?? const {};
    final yearLogs = logs.where((log) => log.year == day.year).toList();

    final finished = planned.where((a) => doneToday.contains(a.id)).length;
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
                trailing: planned.isEmpty
                    ? null
                    : '$finished of ${planned.length}',
                // A change to the routine only counts from today on.
                action: _daysAgo > 0
                    ? null
                    : IconButton(
                        tooltip: 'Add a quest',
                        onPressed: () => showDialog<void>(
                          context: context,
                          builder: (_) =>
                              AddActivity.onDays(weekday: day.weekday),
                        ),
                        icon: const PixelIcon('add', color: AppColors.gold),
                      ),
              ),
              if (planned.isEmpty && !routine.isEmpty)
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
                  child: _QuestTile(
                    activity: activity,
                    streak: progress.habits[activity.id]?.current ?? 0,
                    done: doneToday.contains(activity.id),
                    onFocus: _daysAgo == 0
                        ? () => widget.onFocus(activity.id)
                        : null,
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
                  ? 'Do half your quests to light it'
                  : 'Do half your quests to keep it lit',
              style: quietStyle,
            ),
          ],
        ),
      ),
    ],
  );
}

class _QuestTile extends StatelessWidget {
  const _QuestTile({
    required this.activity,
    required this.streak,
    required this.done,
    required this.onChanged,
    required this.onFocus,
  });

  final Activity activity;
  final int streak;
  final bool done;
  final ValueChanged<bool> onChanged;

  /// Null on earlier days, when there is nothing left to time.
  final VoidCallback? onFocus;

  @override
  Widget build(BuildContext context) => Panel(
    onTap: () => onChanged(!done),
    padding: const EdgeInsets.only(left: 16),
    child: Row(
      children: [
        Expanded(
          child: MergeSemantics(
            child: Semantics(
              checked: done,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 48),
                  child: Row(
                    spacing: 14,
                    children: [
                      Swatch(
                        color: done ? AppColors.green : null,
                        child: done
                            ? const PixelIcon(
                                'check',
                                size: 18,
                                color: AppColors.background,
                              )
                            : null,
                      ),
                      Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              activity.name,
                              style: TextStyle(
                                color: done ? AppColors.quietText : null,
                              ),
                            ),
                            if (streak > 1)
                              Text('$streak in a row', style: quietStyle),
                          ],
                        ),
                      ),
                      Text(
                        '+$xpPerActivity',
                        style: quietStyle.copyWith(
                          color: done ? AppColors.green : AppColors.gold,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        if (onFocus != null)
          IconButton(
            tooltip: 'Focus on ${activity.name}',
            onPressed: onFocus,
            icon: const PixelIcon('focus', color: AppColors.quietText),
          )
        else
          const SizedBox(width: 16),
      ],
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
