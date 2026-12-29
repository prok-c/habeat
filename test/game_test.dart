import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:habeat/core/dates.dart';
import 'package:habeat/data/doc_store.dart';
import 'package:habeat/focus/focus_models.dart';
import 'package:habeat/game/progress.dart';
import 'package:habeat/routine/routine_models.dart';
import 'package:habeat/saves/save_repository.dart';
import 'package:habeat/saves/save_storage.dart';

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
    expect(progress.arrivedVisitors, ['fox', 'owl']);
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

  group('saves', () {
    test('a running timer is not saved, and loading leaves it alone', () async {
      final store = MemoryDocStore({
        'logs/a': {'title': 'Mood'},
        timerPath: {'startedAt': 1},
      });
      final saves = SaveRepository(store, MemorySaveStorage());
      await saves.save('slot-1', 'Mine', const Progress(xp: 0));
      final save = (await saves.list()).single;
      expect(save.docs.keys, ['logs/a']);
      await store.merge(timerPath, {'startedAt': 2});
      await saves.load(save, const Progress(xp: 0));
      expect(store.docs[timerPath], {'startedAt': 2});
    });

    test('a week of autosaves is kept, one a day', () async {
      final storage = MemorySaveStorage();
      final saves = SaveRepository(
        MemoryDocStore({
          'logs/a': {'title': 'Mood'},
        }),
        storage,
      );
      await saves.save('slot-1', 'Mine', const Progress(xp: 0));
      for (var i = 0; i < 9; i++) {
        await saves.autosave(addDays(start, i), const Progress(xp: 0));
        await saves.autosave(addDays(start, i), const Progress(xp: 0));
      }
      expect(storage.saves.keys, [
        'slot-1',
        for (var i = 2; i < 9; i++) 'auto-${dateKey(addDays(start, i))}',
      ]);
    });

    test('saves survive on disk, and a damaged one is skipped', () async {
      final folder = Directory.systemTemp.createTempSync('habeat');
      addTearDown(() => folder.deleteSync(recursive: true));
      final store = MemoryDocStore({
        'logs/a': {'title': 'Mood', 'year': 2027},
      });
      final storage = FileSaveStorage(Directory('${folder.path}/saves'));
      final saves = SaveRepository(store, storage);
      expect(await saves.list(), isEmpty);
      await saves.save('slot-1', 'Mine', const Progress(xp: 350));
      await storage.write('slot-2', '{"name": "Half');

      final list = await SaveRepository(store, storage).list();
      expect(list.map((save) => (save.name, save.level)), [('Mine', 3)]);
      await store.delete('logs/a');
      await saves.load(list.single, const Progress(xp: 0));
      expect(store.docs, {
        'logs/a': {'title': 'Mood', 'year': 2027},
      });
    });
  });
}
