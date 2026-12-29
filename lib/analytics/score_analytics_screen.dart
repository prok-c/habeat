import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/dates.dart';
import '../logs/log_models.dart';
import 'analytics.dart';
import 'analytics_provider.dart';
import 'analytics_screen.dart';
import 'chart_card.dart';
import 'charts.dart';
import 'links_screen.dart';
import 'pixel_year_screen.dart';

/// The scores of one log: where they are going, how much they swing, and on
/// which days they are high or low.
class ScoreAnalyticsScreen extends ConsumerStatefulWidget {
  const ScoreAnalyticsScreen({super.key, required this.title});

  /// Of the [ScoreSeries] to show.
  final String title;

  @override
  ConsumerState<ScoreAnalyticsScreen> createState() =>
      _ScoreAnalyticsScreenState();
}

class _ScoreAnalyticsScreenState extends ConsumerState<ScoreAnalyticsScreen> {
  var _reach = Reach.month;

  @override
  Widget build(BuildContext context) {
    final records = ref.watch(recordsProvider);
    final index =
        records?.series.indexWhere((series) => series.title == widget.title) ??
        -1;
    if (records == null || index < 0) {
      return AnalyticsPage(title: widget.title, children: null);
    }
    final series = records.series[index];
    final color = seriesColor(index);
    final buckets = _reach.buckets(records.today, series.first);
    final span = Span(buckets.first.start, records.today);
    return AnalyticsPage(
      title: series.title,
      children: [
        Choices(
          values: Reach.values,
          current: _reach,
          name: (reach) => reach.label,
          onChanged: (reach) => setState(() => _reach = reach),
        ),
        if (series.within(span).isEmpty)
          ChartCard.notEnough(
            title: '${series.title} scores',
            needs: 'Open a day in this log and give it a score from 1 to 10.',
          )
        else ...[
          _overTime(series, span, color),
          _swings(series, buckets, records.today, color),
          _weekdays(series, span, color),
          _spread(series, span, color),
        ],
        PageLink(
          'Whole year in pixels',
          page: PixelYearScreen(title: series.title),
        ),
        PageLink(
          'What goes with ${series.title}',
          page: LinksScreen(title: series.title),
        ),
      ],
    );
  }

  Widget _overTime(ScoreSeries series, Span span, Color color) {
    final days = span.days.toList();
    if (series.within(span).length < 2) {
      return const ChartCard.notEnough(
        title: 'Score over time',
        needs: 'It takes two days with a score.',
      );
    }
    final now = series.weekAverage(days.last);
    return ChartCard(
      title: 'Score over time',
      finding:
          'The line is your 7-day average'
          '${now == null ? '' : ', now ${now.toStringAsFixed(1)}'}. '
          'Each dot is one day.',
      child: ScoreChart(
        label: '${series.title} score by day',
        line: [for (final day in days) series.weekAverage(day)],
        dots: [for (final day in days) series.on(day)],
        names: spreadNames(days.length, (slot) => shortDate(days[slot])),
        color: color,
        describe: (slot) {
          final score = series.on(days[slot]);
          final week = series.weekAverage(days[slot]);
          return [
            '${shortDate(days[slot])}: '
                '${score == null ? 'no score' : '$score/$maxScore'}',
            if (week != null) '7-day average ${week.toStringAsFixed(1)}',
          ].join(', ');
        },
      ),
    );
  }

  Widget _swings(
    ScoreSeries series,
    List<Span> buckets,
    DateTime today,
    Color color,
  ) {
    final swings = [
      for (final span in buckets)
        switch (series.within(span)) {
          [] => null,
          final scores => Swing(span, scores),
        },
    ];
    final bucket = _reach.bucketName;
    String when(Span span) => _reach == Reach.year
        ? monthNames[span.start.month - 1]
        : 'the week of ${shortDate(span.start)}';
    if (swings.nonNulls.length < 2) {
      return ChartCard.notEnough(
        title: '${series.title} swings',
        needs: 'It takes scores in two different ${bucket}s.',
      );
    }
    final compared = compareSwings(swings.nonNulls, today);
    return ChartCard(
      title: '${series.title} swings',
      finding: [
        'A tall bar is a bumpy $bucket.',
        if (compared != null) ...[
          'The widest was ${when(compared.widest.span)}, '
              'from ${compared.widest.low} to ${compared.widest.high}.',
          'The steadiest was ${when(compared.steadiest.span)}, '
              'from ${compared.steadiest.low} to ${compared.steadiest.high}.',
        ],
      ].join(' '),
      child: SwingChart(
        label: 'Lowest, highest and average ${series.title} by $bucket',
        swings: [
          for (final swing in swings)
            swing == null
                ? null
                : (low: swing.low, high: swing.high, mean: swing.mean),
        ],
        names: _bucketNames(buckets),
        color: color,
        describe: (slot) => switch (swings[slot]) {
          null => '${_bucketName(buckets[slot])}: no scores',
          final swing =>
            '${_bucketName(buckets[slot])}: ${swing.low} to ${swing.high}, '
                'average ${swing.mean.toStringAsFixed(1)}',
        },
      ),
    );
  }

  Widget _weekdays(ScoreSeries series, Span span, Color color) {
    final byWeekday = List.generate(7, (_) => <int>[]);
    for (final day in span.days) {
      if (series.on(day) case final score?) {
        byWeekday[day.weekday - 1].add(score);
      }
    }
    if (series.within(span).length < 7) {
      return const ChartCard.notEnough(
        title: 'By weekday',
        needs: 'It takes seven days with a score.',
      );
    }
    final averages = byWeekday.map(average).toList();
    // One good Sunday doesn't make Sundays good.
    final found = extremes([
      for (final (i, scores) in byWeekday.indexed)
        scores.length < 2 ? null : averages[i],
    ], 1);
    return ChartCard(
      title: 'By weekday',
      finding: found == null
          ? 'Your average score on each day of the week.'
          : '${weekdayNames[found.highest]}s are your best days and '
                '${weekdayNames[found.lowest]}s your lowest.',
      child: BarsChart(
        label: 'Average score by weekday',
        values: averages,
        names: weekdayLabels,
        show: (value) => value.toStringAsFixed(1),
        color: color,
        strong: {?found?.highest, ?found?.lowest},
        describe: (slot) => switch (averages[slot]) {
          null => '${weekdayNames[slot]}s: no scores',
          final mean =>
            '${weekdayNames[slot]}s: ${mean.toStringAsFixed(1)} over '
                '${dayCount(byWeekday[slot].length)}',
        },
      ),
    );
  }

  Widget _spread(ScoreSeries series, Span span, Color color) {
    if (series.within(span).length < 7) {
      return const ChartCard.notEnough(
        title: 'How often each score',
        needs: 'It takes seven days with a score.',
      );
    }
    final counts = List.filled(maxScore, 0);
    for (final score in series.within(span)) {
      counts[score - 1]++;
    }
    final most = counts.reduce((a, b) => a > b ? a : b);
    final usual = counts.indexOf(most);
    final isClear = counts.lastIndexOf(most) == usual;
    return ChartCard(
      title: 'How often each score',
      finding: isClear
          ? 'You gave ${usual + 1} more than any other score.'
          : 'How many days got each score.',
      child: BarsChart(
        label: 'Number of days with each score',
        values: [for (final count in counts) count.toDouble()],
        names: {for (var i = 0; i < maxScore; i++) i: '${i + 1}'},
        show: (value) => dayCount(value.round()),
        color: color,
        strong: {if (isClear) usual},
        height: 120,
        describe: (slot) => 'Score ${slot + 1}: ${dayCount(counts[slot])}',
      ),
    );
  }

  Map<int, String> _bucketNames(List<Span> buckets) =>
      bucketNames(_reach, buckets);

  String _bucketName(Span span) => bucketName(_reach, span);
}

String dayCount(int count) => count == 1 ? '1 day' : '$count days';

final weekdayLabels = {
  for (final (i, name) in weekdayNames.indexed) i: name.substring(0, 3),
};

String bucketName(Reach reach, Span span) => reach == Reach.year
    ? monthNames[span.start.month - 1]
    : 'Week of ${shortDate(span.start)}';

/// What stands under the bars of [buckets].
Map<int, String> bucketNames(Reach reach, List<Span> buckets) =>
    reach == Reach.year
    ? {
        for (final (i, span) in buckets.indexed)
          i: monthNames[span.start.month - 1][0],
      }
    : spreadNames(buckets.length, (slot) => shortDate(buckets[slot].start));
