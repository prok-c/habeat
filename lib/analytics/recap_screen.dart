import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../camp/camp_time.dart';
import '../camp/scene/scene_background.dart';
import '../core/dates.dart';
import '../core/pixel.dart';
import '../core/theme.dart';
import '../logs/log_models.dart';
import '../share/share_picture.dart';
import 'analytics.dart';
import 'analytics_provider.dart';
import 'chart_card.dart';

/// A finished month on one card, which can be shared as a picture.
class RecapScreen extends ConsumerWidget {
  const RecapScreen({super.key, required this.month});

  final Period month;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final records = ref.watch(recordsProvider);
    return AnalyticsPage(
      title: '${monthNames[month.start.month - 1]} recap',
      children: records == null
          ? null
          : [
              SharePicture(
                name: 'habeat-${dateKey(month.start).substring(0, 7)}',
                child: _RecapCard(records, month),
              ),
            ],
    );
  }
}

class _RecapCard extends StatelessWidget {
  const _RecapCard(this.records, this.month);

  final Records records;
  final Period month;

  @override
  Widget build(BuildContext context) {
    final days = records.quests(month.span);
    final tally = tallyOf(days);
    final mood = average(records.mood.within(month.span));
    final best = bestDay(days, records.mood);
    final minutes = focusMinutes(records.sessions, month.span);
    return ColoredBox(
      color: AppColors.background,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _scene(context),
          const SizedBox(height: 12),
          _nights(days),
          TileRow(
            children: [
              FigureTile(
                label: 'Quests done',
                figure: '${tally.done}',
                detail: 'of ${tally.total} planned',
              ),
              FigureTile(
                label: 'Longest fire',
                figure: _days(longestFire(days)),
                detail: 'in a row',
              ),
            ],
          ),
          if (records.tasksDone(month.span).length case final count
              when count > 0)
            TasksCard(count, month),
          TileRow(
            children: [
              FigureTile(
                label: 'Average mood',
                figure: mood?.toStringAsFixed(1) ?? '-',
                detail: mood == null ? 'no scores' : 'out of $maxScore',
              ),
              FigureTile(
                label: 'XP earned',
                figure: '${records.xp(month.span)}',
                detail: '${duration(minutes)} of focus',
              ),
            ],
          ),
          if (best != null) ChartCard(title: 'Best day', finding: _about(best)),
        ],
      ),
    );
  }

  Widget _scene(BuildContext context) => AspectRatio(
    aspectRatio: 130 / 72,
    child: LayoutBuilder(
      builder: (context, box) {
        final pixel = box.maxWidth / 130;
        return Stack(
          fit: StackFit.expand,
          children: [
            const SceneBackground(CampTime.dusk),
            Positioned(
              left: 57 * pixel,
              top: 51 * pixel,
              child: Sprite('fire', size: 16 * pixel),
            ),
            Positioned(
              left: 77 * pixel,
              top: 51 * pixel,
              child: Sprite('fox', size: 16 * pixel),
            ),
            Positioned(
              left: 12,
              right: 12,
              top: 6,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  '${month.name} at camp',
                  style: Theme.of(context).textTheme.headlineMedium,
                ),
              ),
            ),
          ],
        );
      },
    ),
  );

  Widget _nights(List<QuestDay> days) {
    final planned = days.where((day) => day.planned.isNotEmpty).toList();
    if (planned.isEmpty) {
      return const ChartCard.notEnough(
        title: 'Campfire',
        needs: 'No quests were planned this month.',
      );
    }
    final lit = planned.where((day) => isLit(day)!).length;
    final full = planned.where(_isFull).length;
    return ChartCard(
      title: 'The fire was lit $lit of ${planned.length} nights',
      finding: 'You finished every quest on $full of them.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var start = 0; start < days.length; start += 10)
            Row(
              children: [
                for (var i = start; i < start + 10; i++)
                  Expanded(
                    child: i < days.length
                        ? AspectRatio(
                            aspectRatio: 1,
                            child: Container(
                              margin: const EdgeInsets.all(2),
                              color: _nightColor(days[i]),
                            ),
                          )
                        : const SizedBox(),
                  ),
              ],
            ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 14,
            children: [
              _key(AppColors.gold, 'All quests'),
              _key(AppColors.ember, 'Half or more'),
              _key(AppColors.emptyDay, 'Fewer'),
            ],
          ),
        ],
      ),
    );
  }

  bool _isFull(QuestDay day) => day.done.length == day.planned.toSet().length;

  /// Nights with nothing planned stay empty.
  Color _nightColor(QuestDay day) => switch (isLit(day)) {
    null => AppColors.background,
    true => _isFull(day) ? AppColors.gold : AppColors.ember,
    false => AppColors.emptyDay,
  };

  Widget _key(Color color, String text) => Row(
    mainAxisSize: MainAxisSize.min,
    spacing: 6,
    children: [
      Container(width: 14, height: 14, color: color),
      Text(text, style: quietStyle),
    ],
  );

  String _about(QuestDay day) {
    final names = [
      for (final id in day.done) records.activities[id]?.name ?? 'Unnamed',
    ];
    final done = switch (names) {
      [] => '',
      [final only] => ', with $only done',
      [...final most, final last] => ', with ${most.join(', ')} and $last done',
    };
    return '${weekdayNames[day.date.weekday - 1]} ${day.date.day} '
        '${monthNames[day.date.month - 1]}. '
        'Mood ${records.mood.on(day.date)}/$maxScore$done.';
  }
}

String _days(int count) => count == 1 ? '1 day' : '$count days';
