import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/dates.dart';
import '../core/pixel.dart';
import '../core/theme.dart';
import 'analytics.dart';
import 'analytics_provider.dart';
import 'chart_card.dart';
import 'charts.dart';
import 'links_screen.dart';
import 'quest_analytics_screen.dart';
import 'recap_screen.dart';
import 'score_analytics_screen.dart';

/// Each log keeps its color on every page.
Color seriesColor(int index) =>
    const [AppColors.gold, AppColors.sky, AppColors.pink][index % 3];

/// One week, month or year at a glance. Its cards open the details.
class AnalyticsScreen extends ConsumerStatefulWidget {
  const AnalyticsScreen({super.key});

  @override
  ConsumerState<AnalyticsScreen> createState() => _AnalyticsScreenState();
}

class _AnalyticsScreenState extends ConsumerState<AnalyticsScreen> {
  var _kind = PeriodKind.month;

  /// Null for the period that today is in.
  Period? _picked;

  @override
  Widget build(BuildContext context) {
    final records = ref.watch(recordsProvider);
    if (records == null) {
      return const AnalyticsPage(title: 'Analytics', children: null);
    }
    final today = records.today;
    final period = _picked ?? Period(_kind, today);
    final first = records.first ?? today;
    return AnalyticsPage(
      title: 'Analytics',
      children: [
        Choices(
          values: PeriodKind.values,
          current: _kind,
          name: (kind) => switch (kind) {
            PeriodKind.week => 'Week',
            PeriodKind.month => 'Month',
            PeriodKind.year => 'Year',
          },
          onChanged: (kind) => setState(() {
            _kind = kind;
            _picked = null;
          }),
        ),
        PeriodStepper(
          name: period.name,
          onEarlier: period.start.isAfter(first)
              ? () => setState(() => _picked = period.previous)
              : null,
          onLater: period.isRunning(today)
              ? null
              : () => setState(() => _picked = period.next),
        ),
        ..._quests(records, period),
        if (records.tasksDone(period.span).length case final count
            when count > 0)
          TasksCard(count, period),
        for (final (index, series) in records.series.indexed)
          if (series.years.contains(period.start.year) ||
              series.years.contains(period.end.year))
            _scores(records, period, series, seriesColor(index)),
        _focus(records, period),
        PageLink(
          'What lifts your mood',
          page: LinksScreen(title: records.mood.title),
        ),
        _recap(records, period),
      ],
    );
  }

  /// Of the month on screen once it is over, or else of the last one.
  Widget _recap(Records records, Period period) {
    final today = records.today;
    final month = period.kind == PeriodKind.month && !period.isRunning(today)
        ? period
        : Period(PeriodKind.month, today).previous;
    final first = records.first;
    if (first == null || month.end.isBefore(first)) {
      return const ChartCard.notEnough(
        title: 'Monthly recap',
        needs: 'The first one comes when this month is over.',
      );
    }
    return PageLink(
      '${monthNames[month.start.month - 1]} recap',
      page: RecapScreen(month: month),
    );
  }

  void _open(Widget page) =>
      Navigator.push(context, MaterialPageRoute<void>(builder: (_) => page));

  /// The slots along the bottom of each graph: days, or a year's months.
  List<Span> _slots(Period period) => period.kind == PeriodKind.year
      ? [
          for (var month = 1; month <= 12; month++)
            Period(PeriodKind.month, DateTime(period.start.year, month)).span,
        ]
      : [for (final day in period.span.days) Span(day, day)];

  Map<int, String> _names(Period period) => switch (period.kind) {
    PeriodKind.week => {
      for (var i = 0; i < 7; i++) i: weekdayNames[i].substring(0, 3),
    },
    PeriodKind.month => {
      for (final day in [1, 8, 15, 22, 29])
        if (day <= period.end.day) day - 1: '$day',
    },
    PeriodKind.year => {for (var i = 0; i < 12; i++) i: monthNames[i][0]},
  };

  List<Widget> _quests(Records records, Period period) {
    final today = records.today;
    final days = records.quests(period.span);
    final percent = tallyOf(days).percent;
    if (percent == null && days.every((day) => day.planned.isEmpty)) {
      return [
        ChartCard.notEnough(
          title: 'Quests',
          needs: records.firstRoutine == null
              ? 'Set up your weekly routine to see how much of it gets done.'
              : 'Nothing was planned in this ${period.kind.name}.',
        ),
      ];
    }
    final label = percent == null
        ? 'No quests done yet'
        : '${percent.round()} percent of quests done';
    return [
      if (percent != null)
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 8, 4, 16),
          child: Row(
            children: [
              const Sprite('fire', size: 80),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${percent.round()}%',
                      style: Theme.of(context).textTheme.displayLarge!
                          .copyWith(color: AppColors.gold, height: 1),
                    ),
                    const Text('of your quests done'),
                    if (change(
                          percent.round(),
                          tallyOf(records.quests(period.comparison(today)))
                              .percent
                              ?.round(),
                          period.comparisonName(today),
                          (points) =>
                              points == 1 ? '1 point' : '$points points',
                        )
                        case final change?)
                      Text(change, style: quietStyle),
                  ],
                ),
              ),
            ],
          ),
        ),
      if (period.kind == PeriodKind.year)
        ChartCard(
          title: 'Quests by month',
          finding: 'How much of each month you got done.',
          onTap: () => _open(const QuestAnalyticsScreen()),
          child: BarsChart(
            label: label,
            values: [
              for (final month in _slots(period))
                tallyOf(records.quests(month)).percent,
            ],
            names: _names(period),
            show: (value) => '${value.round()}%',
            color: AppColors.green,
            top: 100,
            height: 110,
          ),
        )
      else
        ChartCard(
          title: 'Quests by day',
          finding: 'Each block is one planned quest. Green is done.',
          onTap: () => _open(const QuestAnalyticsScreen()),
          child: BlocksChart(
            label: label,
            days: [
              for (final slot in _slots(period))
                switch (records.quests(slot).firstOrNull) {
                  final day? => (
                    planned: day.planned.length,
                    done: day.done.length,
                  ),
                  null => null,
                },
            ],
            names: _names(period),
          ),
        ),
    ];
  }

  Widget _scores(
    Records records,
    Period period,
    ScoreSeries series,
    Color color,
  ) {
    final today = records.today;
    final mean = average(series.within(period.span));
    if (mean == null) {
      return ChartCard.notEnough(
        title: series.title,
        needs: 'No day in this ${period.kind.name} has a score.',
        onTap: () => _open(ScoreAnalyticsScreen(title: series.title)),
      );
    }
    final before = average(series.within(period.comparison(today)));
    double shown(double value) => double.parse(value.toStringAsFixed(1));
    return ChartCard(
      title: series.title,
      figure: mean.toStringAsFixed(1),
      unit: '/10',
      finding: change(
        shown(mean),
        before == null ? null : shown(before),
        period.comparisonName(today),
        (points) => points.toStringAsFixed(1),
      ),
      onTap: () => _open(ScoreAnalyticsScreen(title: series.title)),
      child: ScoreChart(
        label: '${series.title} averages ${mean.toStringAsFixed(1)} of 10',
        line: [for (final slot in _slots(period)) average(series.within(slot))],
        names: _names(period),
        color: color,
        marks: const [1, 10],
        height: 100,
      ),
    );
  }

  Widget _focus(Records records, Period period) {
    final today = records.today;
    final minutes = focusMinutes(records.sessions, period.span);
    final compared = period.comparison(today);
    final first = records.firstSession;
    if (minutes == 0) {
      return ChartCard.notEnough(
        title: 'Focus time',
        needs: 'No pomodoro sessions in this ${period.kind.name}.',
        onTap: () => _open(const QuestAnalyticsScreen()),
      );
    }
    return ChartCard(
      title: 'Focus time',
      figure: duration(minutes),
      finding: change(
        minutes,
        // Before the first session there was no timer to compare with.
        first == null || compared.end.isBefore(first)
            ? null
            : focusMinutes(records.sessions, compared),
        period.comparisonName(today),
        (minutes) => duration(minutes.round()),
      ),
      onTap: () => _open(const QuestAnalyticsScreen()),
      child: BarsChart(
        label: '${duration(minutes)} of focus',
        values: [
          for (final slot in _slots(period))
            focusMinutes(records.sessions, slot).toDouble(),
        ],
        names: _names(period),
        show: (value) => duration(value.round()),
        color: AppColors.ember,
        height: 100,
      ),
    );
  }
}
