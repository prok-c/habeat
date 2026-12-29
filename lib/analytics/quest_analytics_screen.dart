import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/dates.dart';
import '../core/theme.dart';
import 'analytics.dart';
import 'analytics_provider.dart';
import 'chart_card.dart';
import 'charts.dart';
import 'score_analytics_screen.dart';

/// Which quests get done and when, and where focus time goes.
class QuestAnalyticsScreen extends ConsumerStatefulWidget {
  const QuestAnalyticsScreen({super.key});

  @override
  ConsumerState<QuestAnalyticsScreen> createState() =>
      _QuestAnalyticsScreenState();
}

class _QuestAnalyticsScreenState extends ConsumerState<QuestAnalyticsScreen> {
  var _reach = Reach.month;

  @override
  Widget build(BuildContext context) {
    final records = ref.watch(recordsProvider);
    if (records == null) {
      return const AnalyticsPage(title: 'Quests', children: null);
    }
    final buckets = _reach.buckets(
      records.today,
      [records.firstRoutine, records.firstSession].nonNulls.fold<DateTime?>(
        null,
        (first, day) => first == null || day.isBefore(first) ? day : first,
      ),
    );
    final span = Span(buckets.first.start, records.today);
    final days = records.quests(span);
    return AnalyticsPage(
      title: 'Quests',
      children: [
        Choices(
          values: Reach.values,
          current: _reach,
          name: (reach) => reach.label,
          onChanged: (reach) => setState(() => _reach = reach),
        ),
        if (tallyOf(days).total == 0)
          const ChartCard.notEnough(
            title: 'Quests done',
            needs: 'Set up your weekly routine and tick things off.',
          )
        else ...[
          _byQuest(records, days),
          _overTime(records, buckets),
          _weekdays(days),
        ],
        _focus(records, span),
      ],
    );
  }

  Widget _byQuest(Records records, List<QuestDay> days) {
    final tallies =
        [
            for (final id in {for (final day in days) ...day.planned})
              (_name(records, id), tallyOf(days, id)),
          ].where((quest) => quest.$2.total > 0).toList()
          ..sort((a, b) => b.$2.percent!.compareTo(a.$2.percent!));
    // Only quests with a few chances behind them get singled out.
    final ready = [
      for (final quest in tallies)
        if (quest.$2.total >= 3) quest,
    ];
    final isClear =
        ready.length > 1 &&
        ready.first.$2.percent!.round() > ready.last.$2.percent!.round();
    return ChartCard(
      title: 'Done when planned',
      finding: isClear
          ? '${ready.first.$1} sticks best. '
                '${ready.last.$1} gets skipped the most.'
          : 'How often you did each quest on the days you planned it.',
      child: Column(
        children: [
          for (final (name, tally) in tallies)
            NamedBar(
              name: name,
              value: tally.percent! / 100,
              text: '${tally.done} of ${tally.total}',
              color: AppColors.green,
              track: true,
            ),
        ],
      ),
    );
  }

  Widget _overTime(Records records, List<Span> buckets) {
    final tallies = [
      for (final bucket in buckets) tallyOf(records.quests(bucket)),
    ];
    final isYear = _reach == Reach.year;
    if (tallies.where((tally) => tally.total > 0).length < 2) {
      return ChartCard.notEnough(
        title: isYear ? 'Month by month' : 'Week by week',
        needs: 'It takes quests in two different ${_reach.bucketName}s.',
      );
    }
    // The running week or month isn't over, so it can't be the best yet.
    final best = extremes([
      for (final (i, tally) in tallies.indexed)
        buckets[i].end.isBefore(records.today) ? tally.percent : null,
    ], 0)?.highest;
    return ChartCard(
      title: isYear ? 'Month by month' : 'Week by week',
      finding: best == null
          ? 'How much of each ${_reach.bucketName} you got done.'
          : '${isYear ? monthNames[buckets[best].start.month - 1] : 'The week of ${shortDate(buckets[best].start)}'} '
                'was your best, with ${tallies[best].percent!.round()}% done.',
      child: BarsChart(
        label: 'Percent of quests done by ${_reach.bucketName}',
        values: [for (final tally in tallies) tally.percent],
        names: bucketNames(_reach, buckets),
        show: _percent,
        color: AppColors.green,
        top: 100,
        strong: {?best},
        describe: (slot) =>
            '${bucketName(_reach, buckets[slot])}: '
            '${_describe(tallies[slot])}',
      ),
    );
  }

  Widget _weekdays(List<QuestDay> days) {
    if (days.where((day) => day.tally().total > 0).length < 7) {
      return const ChartCard.notEnough(
        title: 'Where the week slips',
        needs: 'It takes seven days with quests.',
      );
    }
    final tallies = [
      for (var weekday = 1; weekday <= 7; weekday++)
        tallyOf(days.where((day) => day.date.weekday == weekday)),
    ];
    final found = extremes([
      for (final tally in tallies) tally.total < 3 ? null : tally.percent,
    ], 0);
    return ChartCard(
      title: 'Where the week slips',
      finding: found == null
          ? 'How much you got done on each day of the week.'
          : '${weekdayNames[found.lowest]}s are the hardest: '
                '${_percent(tallies[found.lowest].percent!)} done, against '
                '${_percent(tallies[found.highest].percent!)} on '
                '${weekdayNames[found.highest]}s.',
      child: BarsChart(
        label: 'Percent of quests done by weekday',
        values: [for (final tally in tallies) tally.percent],
        names: weekdayLabels,
        show: _percent,
        color: AppColors.green,
        top: 100,
        strong: {?found?.highest, ?found?.lowest},
        describe: (slot) =>
            '${weekdayNames[slot]}s: ${_describe(tallies[slot])}',
      ),
    );
  }

  Widget _focus(Records records, Span span) {
    final minutes = <String, int>{};
    for (final session in records.sessions) {
      if (!span.contains(DateTime.parse(session.date))) continue;
      final id = session.activityId;
      minutes.update(
        id == null ? 'Anything' : _name(records, id),
        (sum) => sum + session.minutes,
        ifAbsent: () => session.minutes,
      );
    }
    if (minutes.isEmpty) {
      return const ChartCard.notEnough(
        title: 'Where focus time went',
        needs: 'Finish a pomodoro session to see it here.',
      );
    }
    final sorted = minutes.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final total = minutes.values.reduce((a, b) => a + b);
    final most = sorted.first;
    return ChartCard(
      title: 'Where focus time went',
      finding: sorted.length == 1
          ? '${duration(total)} in all.'
          : '${most.key} took ${_percent(most.value * 100 / total)} of '
                '${duration(total)}.',
      child: Column(
        children: [
          for (final MapEntry(key: name, :value) in sorted)
            NamedBar(
              name: name,
              value: value / most.value,
              text: duration(value),
              color: AppColors.ember,
            ),
        ],
      ),
    );
  }

  String _name(Records records, String id) =>
      records.activities[id]?.name ?? 'Unnamed';

  String _percent(double value) => '${value.round()}%';

  String _describe(Tally tally) => tally.percent == null
      ? 'nothing planned'
      : '${tally.done} of ${tally.total} done, ${_percent(tally.percent!)}';
}
