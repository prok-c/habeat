import 'package:flutter_test/flutter_test.dart';
import 'package:habeat/core/dates.dart';
import 'package:habeat/focus/focus_models.dart';
import 'package:habeat/game/progress.dart';
import 'package:habeat/routine/routine_models.dart';
import 'package:habeat/tasks/task_models.dart';

void main() {
  final start = DateTime(2027, 1, 4); // A Monday.
  const everyDay = Routine(
    start: '2027-01-04',
    days: {
      1: ['a'],
      2: ['a'],
      3: ['a'],
      4: ['a'],
      5: ['a'],
      6: ['a'],
      7: ['a'],
    },
  );

  /// Progress on day [length], with 'a' done on every day not in [missed].
  Progress after(int length, {Set<int> missed = const {}, Routine? routine}) =>
      computeProgress(
        routines: [routine ?? everyDay],
        done: {
          for (var i = 0; i < length; i++)
            if (!missed.contains(i)) dateKey(addDays(start, i)): {'a'},
        },
        loggedDays: 0,
        today: addDays(start, length - 1),
      );

  test('levels take 100 XP more each time', () {
    Progress at(int xp) => Progress(xp: xp);
    expect(at(0).level, 1);
    expect(at(99).level, 1);
    expect(at(100).level, 2);
    expect(at(299).level, 2);
    expect(at(300).level, 3);
    expect((at(350).xpInLevel, at(350).xpForNextLevel), (50, 300));
  });

  test('tasks earn XP by level and count as quests, but leave the fire', () {
    final progress = computeProgress(
      routines: [everyDay],
      done: {
        dateKey(addDays(start, 1)): {'a'},
      },
      loggedDays: 0,
      today: addDays(start, 2),
      tasks: [
        for (final level in TaskLevel.values)
          Task(
            id: level.name,
            name: '',
            level: level,
            day: '',
            doneOn: dateKey(start),
          ),
        const Task(id: 'open', name: '', day: '', level: TaskLevel.hard),
      ],
    );
    expect(progress.xp, 10 + 5 + 10 + 20);
    expect(progress.fire.current, 1);
    expect(progress.fedToday, isFalse);
    expect(progress.feats[Feat.quests], [
      for (var i = 0; i < 3; i++) dateKey(start),
      dateKey(addDays(start, 1)),
    ]);
  });

  test('ticks earn 10 XP and logged days 5, with or without a routine', () {
    final progress = computeProgress(
      routines: [],
      done: {
        '2027-01-04': {'a', 'b'},
      },
      loggedDays: 3,
      today: start,
    );
    expect(progress.xp, 35);
  });

  test('half of the routine keeps the fire going, less puts it out', () {
    const routine = Routine(
      start: '2027-01-04',
      days: {
        1: ['a', 'b', 'c'],
        2: ['a', 'b'],
        3: [],
      },
    );
    Progress on(int day, Map<String, Set<String>> done) => computeProgress(
      routines: [routine],
      done: done,
      loggedDays: 0,
      today: addDays(start, day),
    );
    expect(
      on(1, {
        '2027-01-04': {'a', 'b'},
        '2027-01-05': {'b'},
      }).fire.current,
      2,
    );
    expect(
      on(1, {
        '2027-01-04': {'a'},
        '2027-01-05': {'b'},
      }).fire.current,
      1,
    );
  });

  test('today is not missed until it is over', () {
    final progress = after(4, missed: {3});
    expect((progress.fire.current, progress.fedToday), (3, false));
    expect(progress.habits['a']!.current, 3);
  });

  test('days with nothing planned do not break a streak', () {
    const gym = Routine(
      start: '2027-01-04',
      days: {
        1: ['a'],
        3: ['a'],
        5: ['a'],
      },
    );
    final progress = computeProgress(
      routines: [gym],
      done: {
        for (final day in [4, 6, 8]) '2027-01-0$day': {'a'},
      },
      loggedDays: 0,
      today: DateTime(2027, 1, 10),
    );
    expect((progress.fire.current, progress.habits['a']!.current), (3, 3));
  });

  test('a spare log covers one missed day, then the fire goes out', () {
    expect(after(7).spareLogs, 1);
    final covered = after(9, missed: {7});
    expect((covered.fire.current, covered.spareLogs), (8, 0));
    final out = after(10, missed: {7, 8});
    expect((out.fire.current, out.fire.best), (1, 7));
    expect(out.habits['a']!.best, 7);
  });

  test('visitors stay after the fire goes out', () {
    final progress = after(40, missed: {31, 32, 33, 34, 35, 36, 37, 38});
    expect(progress.fire.current, 1);
    expect(progress.arrivedVisitors, [
      'rabbit',
      'fox',
      'cat',
      'hedgehog',
      'owl',
    ]);
  });

  test('some visitors come for all quests ever done, streak or not', () {
    List<String> arrived(int quests, {List<Routine> routines = const []}) =>
        computeProgress(
          routines: routines,
          // Two a week, so there is never a streak.
          done: {
            for (var i = 0; i < quests; i += 2)
              dateKey(addDays(start, i ~/ 2 * 7)): {
                'a',
                if (i + 1 < quests) 'b',
              },
          },
          loggedDays: 0,
          today: addDays(start, 400),
        ).arrivedVisitors;
    expect(arrived(9), isEmpty);
    expect(arrived(10), ['cat']);
    expect(arrived(99), ['cat']);
    expect(arrived(100), ['cat', 'squirrel']);
    expect(arrived(499), ['cat', 'squirrel']);
    expect(arrived(500), ['cat', 'squirrel', 'elephant']);
    expect(arrived(100, routines: [everyDay]), ['cat', 'squirrel']);
  });

  test('visitors are listed in the order they came', () {
    // 25 quests a day: the squirrel is there before the fox.
    final progress = computeProgress(
      routines: [everyDay],
      done: {
        for (var i = 0; i < 7; i++)
          dateKey(addDays(start, i)): {'a', for (var n = 0; n < 24; n++) '$n'},
      },
      loggedDays: 0,
      today: addDays(start, 6),
    );
    expect(progress.arrivedVisitors, ['cat', 'rabbit', 'squirrel', 'fox']);
  });

  test('focus earns 2 XP for every 25 minutes', () {
    expect([5, 12, 13, 25, 45, 50, 180].map(xpForFocus), [
      0,
      0,
      1,
      2,
      3,
      4,
      14,
    ]);
  });

  test('the fire ahead is what the coming days will show', () {
    const weekdays = Routine(
      start: '2027-01-04',
      days: {
        1: ['a'],
        2: ['a'],
        3: ['a'],
        4: ['a'],
        5: ['a'],
      },
    );
    for (final routine in [everyDay, weekdays]) {
      for (final length in [1, 5, 9, 16]) {
        for (final missed in [
          <int>{},
          {length - 1},
        ]) {
          final progress = after(length, missed: missed, routine: routine);
          final today = addDays(start, length - 1);
          final ahead = fireAhead(progress, [routine], today);
          expect(ahead.last.streak, 0);
          for (final (i, day) in ahead.indexed) {
            final later = after(
              length + i,
              missed: {...missed, for (var j = 0; j < i; j++) length + j},
              routine: routine,
            );
            expect(day, (streak: later.fire.current, isFed: later.fedToday));
          }
        }
      }
    }
  });
}
