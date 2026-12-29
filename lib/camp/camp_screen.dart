import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/pixel.dart';
import '../core/theme.dart';
import '../core/today.dart';
import '../game/progress.dart';
import '../game/progress_provider.dart';
import '../profile/profile_button.dart';
import '../routine/routine_models.dart';
import '../routine/routine_repository.dart';
import '../saves/saver.dart';
import 'camp_scene.dart';

/// The score: level, fire, habit streaks and the animals that have come.
class CampScreen extends ConsumerWidget {
  const CampScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final progress = ref.watch(progressProvider);
    final activities = ref.watch(activitiesProvider).value;
    final routines = ref.watch(routinesProvider).value;
    if (progress == null || activities == null || routines == null) {
      return const Center(child: CircularProgressIndicator());
    }
    final routine = routineOn(routines, ref.watch(todayProvider));
    final current = {
      for (var weekday = 1; weekday <= 7; weekday++) ...routine.on(weekday),
    };
    final text = Theme.of(context).textTheme;
    return ListView(
      padding: EdgeInsets.zero,
      children: [
        CampScene(
          child: Row(
            children: [
              const ProfileButton(),
              const SizedBox(width: 4),
              Expanded(child: Text('Camp', style: text.headlineLarge)),
              FilledButton(
                onPressed: ref.read(saverProvider.notifier).save,
                child: const Text('Save'),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _LevelPanel(progress),
              const SectionTitle('Habit streaks', trailing: 'Now / best'),
              if (current.isEmpty)
                const Text(
                  'Set up a routine to start your first streak.',
                  style: quietStyle,
                ),
              for (final id in current)
                if (activities[id] case final activity?)
                  _HabitRow(activity, progress.habits[id] ?? const Streak()),
              const SectionTitle('Visitors'),
              Row(
                spacing: 12,
                children: [
                  for (final MapEntry(key: animal, value: days)
                      in visitors.entries)
                    Expanded(
                      child: _Visitor(
                        animal,
                        days: days,
                        arrived: progress.fire.best >= days,
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _LevelPanel extends StatelessWidget {
  const _LevelPanel(this.progress);

  final Progress progress;

  @override
  Widget build(BuildContext context) => Panel(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              'Level ${progress.level}',
              style: Theme.of(context).textTheme.titleLarge!
                  .copyWith(color: AppColors.gold),
            ),
            Text(
              '${progress.xpForNextLevel - progress.xpInLevel} XP to level '
              '${progress.level + 1}',
              style: quietStyle,
            ),
          ],
        ),
        const SizedBox(height: 12),
        PixelBar(progress.xpInLevel / progress.xpForNextLevel),
        const SizedBox(height: 12),
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          spacing: 12,
          children: [
            Text(
              'Fire: ${dayCount(progress.fire.current)}',
              style: quietStyle.copyWith(color: AppColors.text),
            ),
            Text('Best: ${dayCount(progress.fire.best)}', style: quietStyle),
            Text('Spare logs: ${progress.spareLogs}', style: quietStyle),
          ],
        ),
      ],
    ),
  );
}

String dayCount(int days) => days == 1 ? '1 day' : '$days days';

class _HabitRow extends StatelessWidget {
  const _HabitRow(this.activity, this.streak);

  final Activity activity;
  final Streak streak;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
      child: Row(
        spacing: 12,
        children: [
          Expanded(
            flex: 4,
            child: Text(
              activity.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          Expanded(
            flex: 5,
            child: PixelBar(
              streak.best == 0 ? 0 : streak.current / streak.best,
              color: AppColors.green,
            ),
          ),
          SizedBox(
            width: 72,
            child: Text(
              '${streak.current} / ${streak.best}',
              textAlign: TextAlign.right,
              style: quietStyle,
            ),
          ),
        ],
      ),
    ),
  );
}

class _Visitor extends StatelessWidget {
  const _Visitor(this.animal, {required this.days, required this.arrived});

  final String animal;
  final int days;
  final bool arrived;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Panel(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 12),
      child: Column(
        children: [
          Sprite(
            animal,
            size: 64,
            color: arrived ? null : AppColors.background,
          ),
          const SizedBox(height: 8),
          Text('${animal[0].toUpperCase()}${animal.substring(1)}'),
          Text(
            arrived ? 'Here' : '$days days',
            style: quietStyle.copyWith(color: arrived ? AppColors.green : null),
          ),
        ],
      ),
    ),
  );
}
