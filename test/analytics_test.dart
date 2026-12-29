import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:habeat/account/account.dart';
import 'package:habeat/analytics/analytics.dart';
import 'package:habeat/analytics/analytics_screen.dart';
import 'package:habeat/analytics/charts.dart';
import 'package:habeat/core/dates.dart';
import 'package:habeat/core/theme.dart';
import 'package:habeat/core/today.dart';
import 'package:habeat/data/doc_store.dart';
import 'package:habeat/logs/log_models.dart';
import 'package:habeat/routine/routine_models.dart';
import 'package:material_ui/material_ui.dart';

import 'analytics_records.dart';

void main() {
  group('periods', () {
    test('a running month compares with the same days of the one before', () {
      final today = DateTime(2027, 7, 21);
      final july = Period(PeriodKind.month, today);
      expect(july.name, 'July 2027');
      expect(dateKey(july.comparison(today).end), '2027-06-21');
      expect(july.comparisonName(today), 'the same days in June');
      final june = july.previous;
      expect(dateKey(june.comparison(today).start), '2027-05-01');
      expect(dateKey(june.comparison(today).end), '2027-05-31');
      expect(june.comparisonName(today), 'May');
    });

    test('months of different lengths compare within the month', () {
      final late = DateTime(2027, 3, 30);
      expect(
        dateKey(Period(PeriodKind.month, late).comparison(late).end),
        '2027-02-28',
      );
      final last = DateTime(2027, 2, 28);
      final february = Period(PeriodKind.month, last);
      expect(dateKey(february.comparison(last).end), '2027-01-31');
      expect(february.comparisonName(last), 'January');
    });

    test('weeks run from Monday, across months and years', () {
      final week = Period(PeriodKind.week, DateTime(2027, 1, 3));
      expect(week.name, '28 Dec to 3 Jan');
      expect(week.next.name, '4 to 10 Jan');
    });

    test('a detail page leaves out the time before the first record', () {
      final today = DateTime(2027, 7, 21);
      expect(Reach.quarter.buckets(today, null), hasLength(5));
      expect(Reach.quarter.buckets(today, DateTime(2027)), hasLength(13));
      final weeks = Reach.quarter.buckets(today, DateTime(2027, 6, 1));
      expect(dateKey(weeks.first.start), '2027-05-31');
      expect(weeks.last.contains(today), isTrue);
      final months = Reach.year.buckets(today, DateTime(2020));
      expect(dateKey(months.first.start), '2026-08-01');
      expect(dateKey(months.last.end), '2027-07-31');
    });
  });

  test('quests count against the routine of their time, and today only once '
      'done', () {
    final today = DateTime(2027, 1, 11);
    final days = questDays(
      routines: const [
        Routine(
          start: '2027-01-04',
          days: {
            1: ['gym', 'read'],
          },
        ),
        Routine(
          start: '2027-01-11',
          days: {
            1: ['gym', 'run'],
          },
        ),
      ],
      done: {
        '2027-01-04': {'gym', 'something else'},
        '2027-01-11': {'run'},
      },
      span: Span(DateTime(2027), DateTime(2027, 1, 31)),
      today: today,
    );
    expect(days.last.date, today);
    expect(tallyOf(days).done, 2);
    expect(tallyOf(days).total, 3);
    expect(tallyOf(days, 'gym').percent, 100);
    expect(tallyOf(days, 'read').percent, 0);
    expect(tallyOf(days, 'run').percent, 100);
    expect(tallyOf(days, 'nothing').percent, isNull);
  });

  test('logs with the same title are one series over the years', () {
    final series = scoreSeries(
      const [
        Log(id: 'a', title: 'mood ', year: 2026, position: 1),
        Log(id: 'b', title: 'Study', year: 2027, position: 2),
        Log(id: 'c', title: 'Mood', year: 2027, position: 3),
      ],
      {
        'a': {
          '2026-12-31': const DayEntry(score: 4),
          '2026-12-30': const DayEntry(note: 'No score'),
        },
        'c': {'2027-01-02': const DayEntry(score: 8)},
      },
    );
    expect(series.map((series) => series.title), ['Mood', 'Study']);
    expect(series.first.years, {2026, 2027});
    expect(series.first.weekAverage(DateTime(2027, 1, 2)), 6);
    expect(series.first.weekAverage(DateTime(2027, 1, 7)), 8);
    expect(series.first.weekAverage(DateTime(2027, 1, 9)), isNull);
    expect(series.last.first, isNull);
  });

  test('findings need enough to go on, and a clear difference', () {
    Swing swing(int day, List<int> scores) =>
        Swing(Period(PeriodKind.week, DateTime(2027, 1, day)).span, scores);
    final today = DateTime(2027, 1, 20);
    expect(
      compareSwings([
        swing(4, [1, 9, 5]),
      ], today),
      isNull,
    );
    expect(
      compareSwings([
        swing(4, [1, 9, 5]),
        swing(11, [2, 3]),
      ], today),
      isNull,
    );
    // This week isn't over.
    expect(
      compareSwings([
        swing(4, [1, 9, 5]),
        swing(18, [5, 5, 5]),
      ], today),
      isNull,
    );
    final found = compareSwings([
      swing(4, [1, 9, 5]),
      swing(11, [5, 6, 5]),
    ], today)!;
    expect(found.widest.width, 8);
    expect(found.steadiest.width, 1);

    expect(extremes([null, 5, null], 1), isNull);
    expect(extremes([5.01, 5.04], 1), isNull);
    expect(extremes([null, 5, 7, 2], 1), (highest: 2, lowest: 3));
  });

  test('changes say which way, and by how much', () {
    String points(num value) => '${value.round()} points';
    expect(change(76, 69, 'June', points), 'Up 7 points on June');
    expect(change(60, 69, 'June', points), 'Down 9 points on June');
    expect(change(69, 69, 'June', points), 'Same as June');
    expect(change(69, null, 'June', points), isNull);
    expect(duration(45), '45 min');
    expect(duration(120), '2 h');
    expect(duration(135), '2 h 15 min');
    expect(duration(2200), '37 h');
  });

  group('pages', () {
    final today = DateTime(2027, 7, 21);

    Future<void> open(WidgetTester tester, Map<String, Fields> docs) async {
      tester.view
        ..physicalSize = const Size(393, 4000)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            localStoreProvider.overrideWithValue(MemoryDocStore(docs)),
            cloudProvider.overrideWithValue(null),
            todayProvider.overrideWithValue(today),
          ],
          child: MaterialApp(
            theme: buildTheme(),
            home: const AnalyticsScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets(
      'without records there is Mood, and what the graphs still need',
      (tester) async {
        await open(tester, {});
        expect(
          find.textContaining('Set up your weekly routine'),
          findsOneWidget,
        );
        expect(find.textContaining('No pomodoro sessions'), findsOneWidget);
        await tester.tap(find.text('Mood'));
        await tester.pumpAndSettle();
        expect(find.textContaining('give it a score'), findsOneWidget);
        await tester.pageBack();
        await tester.pumpAndSettle();
        await tester.tap(find.text('Focus time'));
        await tester.pumpAndSettle();
        expect(find.textContaining('tick things off'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('the first day already has graphs', (tester) async {
      await open(tester, {
        'logs/a': {'title': 'Mood', 'year': 2027, 'position': 1},
        'logs/a/days/2027-07-21': {'score': 7},
        'activities/x': {'name': 'Gym'},
        'routines/2027-07-21': {
          'days': {
            '3': ['x'],
          },
        },
      });
      expect(find.text('Quests by day'), findsOneWidget);
      expect(find.text('7.0 /10', findRichText: true), findsOneWidget);
      // Nothing came before, so there is nothing to compare with.
      expect(find.textContaining('the same days'), findsNothing);
      await tester.tap(find.text('Mood'));
      await tester.pumpAndSettle();
      expect(find.text('Mood swings'), findsOneWidget);
      expect(find.textContaining('Not enough data yet'), findsNWidgets(4));
      expect(tester.takeException(), isNull);
    });

    testWidgets('they show how a period went, and earlier ones', (
      tester,
    ) async {
      await open(tester, sampleRecords(today));
      expect(find.text('July 2027'), findsOneWidget);
      expect(find.textContaining('the same days in June'), findsNWidgets(4));
      await tester.tap(find.byTooltip('Earlier'));
      await tester.pumpAndSettle();
      expect(find.text('June 2027'), findsOneWidget);
      expect(find.textContaining('on May'), findsNWidgets(4));
      await tester.tap(find.text('Year'));
      await tester.pumpAndSettle();
      expect(find.text('Quests by month'), findsOneWidget);
      await tester.tap(find.text('Week'));
      await tester.pumpAndSettle();
      expect(find.text('19 to 25 Jul'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('tapping a graph says what is there', (tester) async {
      await open(tester, sampleRecords(today));
      await tester.tap(find.text('Mood'));
      await tester.pumpAndSettle();
      await tester.tapAt(
        tester.getTopRight(find.byType(ScoreChart)) + const Offset(-3, 40),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('21 Jul: '), findsOneWidget);
      await tester.tap(find.text('Year'));
      await tester.pumpAndSettle();
      expect(find.textContaining('21 Jul: '), findsNothing);
    });

    testWidgets('they fit a small phone with large text', (tester) async {
      await open(tester, sampleRecords(today));
      tester.view.physicalSize = const Size(320, 5000);
      tester.platformDispatcher.textScaleFactorTestValue = 1.5;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      for (final page in ['Mood', 'Focus time']) {
        await tester.pumpAndSettle();
        await tester.tap(find.text(page));
        await tester.pumpAndSettle();
        for (final reach in ['3 months', 'Year', 'Month']) {
          await tester.tap(find.text(reach));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull, reason: '$page, $reach');
        }
        await tester.pageBack();
        await tester.pumpAndSettle();
      }
    });
  });
}
