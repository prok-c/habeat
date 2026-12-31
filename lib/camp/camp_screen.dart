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
import '../sound/sound_effects.dart';
import 'camp_look.dart';
import 'camp_scene.dart';
import 'postcard/postcard_screen.dart';
import 'tall_camp.dart';
import 'visitors/visitor_picker.dart';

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
    final streaks = {
      for (final id in current)
        ?activities[id]: progress.habits[id] ?? const Streak(),
    };
    final details = _Details(progress, streaks);
    final tall = ref.watch(campLookProvider).terrain.tall;
    if (tall == null) {
      return ListView(
        padding: EdgeInsets.zero,
        children: [
          const CampScene(child: _Title()),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 12,
              children: [_LevelPanel(progress), details],
            ),
          ),
        ],
      );
    }
    return TallCamp(
      tall,
      title: const _Title(),
      summary: _Summary(progress),
      details: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 16,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            spacing: 12,
            children: [
              Text(_xpToNextLevel(progress), style: quietStyle),
              Text('Best: ${dayCount(progress.fire.best)}', style: quietStyle),
              Text('Spare logs: ${progress.spareLogs}', style: quietStyle),
            ],
          ),
          details,
        ],
      ),
    );
  }
}

class _Title extends ConsumerWidget {
  const _Title();

  @override
  Widget build(BuildContext context, WidgetRef ref) => Row(
    children: [
      const ProfileButton(),
      const SizedBox(width: 4),
      Expanded(
        child: Text('Camp', style: Theme.of(context).textTheme.headlineLarge),
      ),
      FilledButton(
        onPressed: () {
          ref.read(soundsProvider).play(SoundEffect.save);
          ref.read(saverProvider.notifier).save();
        },
        child: const Text('Save'),
      ),
    ],
  );
}

/// What stays in view below a tall camp.
class _Summary extends StatelessWidget {
  const _Summary(this.progress);

  final Progress progress;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 8,
    children: [
      Row(
        spacing: 12,
        children: [
          Expanded(
            child: Text(
              'Level ${progress.level}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.titleLarge!
                  .copyWith(color: AppColors.gold),
            ),
          ),
          Text('Fire: ${dayCount(progress.fire.current)}', maxLines: 1),
        ],
      ),
      PixelBar(progress.xpInLevel / progress.xpForNextLevel),
    ],
  );
}

String _xpToNextLevel(Progress progress) =>
    '${progress.xpForNextLevel - progress.xpInLevel} XP to level '
    '${progress.level + 1}';

/// Everything about the camp but the level and the fire.
class _Details extends ConsumerWidget {
  const _Details(this.progress, this.streaks);

  final Progress progress;

  /// Those of the activities in the routine.
  final Map<Activity, Streak> streaks;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const _ShareButton(),
      const SectionTitle('Habit streaks', trailing: 'Now / best'),
      if (streaks.isEmpty)
        const Text(
          'Set up a routine to start your first streak.',
          style: quietStyle,
        ),
      for (final MapEntry(key: activity, value: streak) in streaks.entries)
        _HabitRow(activity, streak),
      VisitorPicker(progress),
      ?ref.watch(campLookProvider).panel,
    ],
  );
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
            Text(_xpToNextLevel(progress), style: quietStyle),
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

class _ShareButton extends StatelessWidget {
  const _ShareButton();

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    child: Panel(
      onTap: () => Navigator.of(
        context,
      ).push(MaterialPageRoute<void>(builder: (_) => const PostcardScreen())),
      child: const Row(
        mainAxisAlignment: MainAxisAlignment.center,
        spacing: 12,
        children: [
          PixelIcon('share'),
          Flexible(child: Text('Share my camp')),
        ],
      ),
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
