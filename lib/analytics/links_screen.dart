import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/pixel.dart';
import '../core/theme.dart';
import 'analytics.dart';
import 'analytics_provider.dart';
import 'analytics_screen.dart';
import 'chart_card.dart';
import 'charts.dart';

/// Which quests go together with higher or lower scores in one log. It looks
/// at every record, because it takes many days to say anything.
class LinksScreen extends ConsumerWidget {
  const LinksScreen({super.key, required this.title});

  /// Of the [ScoreSeries] to show.
  final String title;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final records = ref.watch(recordsProvider);
    final index =
        records?.series.indexWhere((series) => series.title == title) ?? -1;
    if (records == null || index < 0) {
      return AnalyticsPage(title: title, children: null);
    }
    final series = records.series[index];
    final color = seriesColor(index);
    final start = records.firstRoutine;
    final days = start == null
        ? const <QuestDay>[]
        : records.quests(Span(start, records.today));
    final links = questLinks(days, series);
    final ready = links.where((link) => link.isReady).toList();
    String name(QuestLink link) =>
        records.activities[link.id]?.name ?? 'Unnamed';
    return AnalyticsPage(
      title: '${series.title} links',
      children: [
        if (ready.isNotEmpty) ...[
          _Headline(series.title, name(ready.first), ready.first),
          _Comparison(series.title, ready, name, color),
        ] else
          const ChartCard.notEnough(
            title: 'Done or skipped',
            needs:
                'It takes a quest with ${QuestLink.daysNeeded} scored days '
                'done and ${QuestLink.daysNeeded} skipped.',
          ),
        _byQuestsDone(days, series, color),
        _stillCounting(links, name),
        if (ready.isNotEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 4),
            child: Text(
              "These go together, but one may not cause the other.",
              style: quietStyle,
            ),
          ),
      ],
    );
  }

  Widget _byQuestsDone(List<QuestDay> days, ScoreSeries series, Color color) {
    final groups = scoresByQuestsDone(days, series);
    final found = [
      for (final (name, scores) in [
        ('None', groups.none),
        ('Some', groups.some),
        ('All', groups.all),
      ])
        if (scores.length >= 3) (name, scores),
    ];
    if (found.length < 2) {
      return ChartCard.notEnough(
        title: '${series.title} by quests done',
        needs: 'It takes scores on both good and bad quest days.',
      );
    }
    return ChartCard(
      title: '${series.title} by quests done',
      finding: 'Your average score, by how many of the day\'s quests you did.',
      child: BarsChart(
        label: [
          for (final (name, scores) in found)
            '$name done: ${average(scores)!.toStringAsFixed(1)}',
        ].join(', '),
        values: [for (final (_, scores) in found) average(scores)],
        names: {
          for (final (i, (name, scores)) in found.indexed)
            i: '$name (${scores.length})',
        },
        show: (value) => value.toStringAsFixed(1),
        color: color,
        strong: {for (var i = 0; i < found.length; i++) i},
      ),
    );
  }

  Widget _stillCounting(
    List<QuestLink> links,
    String Function(QuestLink) name,
  ) {
    final waiting = links.where((link) => !link.isReady).toList();
    if (waiting.isEmpty) return const SizedBox();
    return ChartCard(
      title: 'Still counting',
      finding:
          'A quest joins in after ${QuestLink.daysNeeded} scored days done and '
          '${QuestLink.daysNeeded} skipped.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final link in waiting)
            Text(
              '${name(link)}: ${link.done.length} done, '
              '${link.skipped.length} skipped',
              style: quietStyle,
            ),
        ],
      ),
    );
  }
}

class _Headline extends StatelessWidget {
  const _Headline(this.title, this.quest, this.link);

  final String title;
  final String quest;
  final QuestLink link;

  @override
  Widget build(BuildContext context) {
    // Half a point is easily chance.
    final standsOut = link.difference >= 0.5;
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 4, 4, 16),
      child: Row(
        children: [
          const Sprite('fox', size: 72),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  standsOut
                      ? '$title is higher on $quest days'
                      : 'No quest stands out',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                Text(
                  standsOut
                      ? '${average(link.done)!.toStringAsFixed(1)} on average '
                            'when you do it, '
                            '${average(link.skipped)!.toStringAsFixed(1)} when '
                            'you skip it.'
                      : '$title is about the same whether you do them or not.',
                  style: quietStyle,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// A line for each quest, from the average when skipped to that when done.
class _Comparison extends StatelessWidget {
  const _Comparison(this.title, this.links, this.name, this.color);

  final String title;
  final List<QuestLink> links;
  final String Function(QuestLink) name;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final averages = [
      for (final link in links) ...[
        average(link.done)!,
        average(link.skipped)!,
      ],
    ];
    final low = averages.reduce((a, b) => a < b ? a : b).floor();
    final high = averages.reduce((a, b) => a > b ? a : b).floor() + 1;
    return ChartCard(
      title: 'Done or skipped',
      finding: 'Average $title on the days each quest was planned.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 16,
            children: [
              _key(color, 'Done'),
              _key(AppColors.quietText, 'Skipped'),
            ],
          ),
          const SizedBox(height: 6),
          for (final link in links) _row(context, link, low, high),
          Row(
            children: [
              const Spacer(flex: 5),
              const SizedBox(width: 8),
              Expanded(
                flex: 6,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('$low', style: quietStyle),
                    Text('$high', style: quietStyle),
                  ],
                ),
              ),
              const Spacer(flex: 2),
            ],
          ),
        ],
      ),
    );
  }

  Widget _key(Color color, String text) => Row(
    mainAxisSize: MainAxisSize.min,
    spacing: 6,
    children: [
      Container(width: 10, height: 10, color: color),
      Text(text, style: quietStyle),
    ],
  );

  Widget _row(BuildContext context, QuestLink link, int low, int high) {
    final done = average(link.done)!;
    final skipped = average(link.skipped)!;
    // From the averages as shown, so that the sums add up.
    final difference =
        double.parse(done.toStringAsFixed(1)) -
        double.parse(skipped.toStringAsFixed(1));
    return Semantics(
      label:
          '${name(link)}: ${done.toStringAsFixed(1)} when done, '
          '${skipped.toStringAsFixed(1)} when skipped',
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(
          children: [
            Expanded(
              flex: 5,
              child: Text(
                name(link),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.titleSmall,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              flex: 6,
              child: CustomPaint(
                size: const Size.fromHeight(14),
                painter: _DumbbellPainter(
                  (skipped - low) / (high - low),
                  (done - low) / (high - low),
                  color,
                ),
              ),
            ),
            Expanded(
              flex: 2,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerRight,
                child: Text(
                  '${difference < 0 ? '−' : '+'}'
                  '${difference.abs().toStringAsFixed(1)}',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DumbbellPainter extends CustomPainter {
  const _DumbbellPainter(this.skipped, this.done, this.color);

  /// From 0 to 1.
  final double skipped;
  final double done;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    const mark = 10.0;
    double x(double part) =>
        (mark / 2 + part * (size.width - mark)).roundToDouble();
    final middle = size.height / 2;
    void rect(double left, double right, double height, Color color) =>
        canvas.drawRect(
          Rect.fromLTRB(left, middle - height / 2, right, middle + height / 2),
          Paint()
            ..color = color
            ..isAntiAlias = false,
        );
    rect(0, size.width, 1, AppColors.outline);
    final (from, to) = skipped < done ? (skipped, done) : (done, skipped);
    rect(x(from), x(to), 4, softened(color));
    for (final (at, color) in [(skipped, AppColors.quietText), (done, color)]) {
      rect(x(at) - 7, x(at) + 7, 14, AppColors.card);
      rect(x(at) - 5, x(at) + 5, mark, color);
    }
  }

  @override
  bool shouldRepaint(_DumbbellPainter old) =>
      old.skipped != skipped || old.done != done || old.color != color;
}
