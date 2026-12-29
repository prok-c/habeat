import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:habeat/core/dates.dart';
import 'package:habeat/core/palette.dart';
import 'package:habeat/data/doc_store.dart';
import 'package:habeat/data/file_doc_store.dart';
import 'package:habeat/logs/log_models.dart';
import 'package:habeat/logs/log_repository.dart';
import 'package:habeat/routine/routine_models.dart';
import 'package:habeat/routine/routine_repository.dart';

void main() {
  test('dates', () {
    expect(dateKey(DateTime(2027, 1, 4)), '2027-01-04');
    expect(daysInMonth(2028, 2), 29);
    expect(daysInMonth(2027, 2), 28);
    expect(daysInMonth(2027, 12), 31);
    expect(addDays(DateTime(2027, 12, 31), 1), DateTime(2028));
  });

  test('hex colors', () {
    expect(normalizeHex(' #5ead42 '), '5EAD42');
    expect(normalizeHex('5ead4'), isNull);
    expect(normalizeHex('green!'), isNull);
  });

  test('everybody has a Mood log each year, stored once it is used', () async {
    const mine = Log(id: 'a', title: 'mood', year: 2027, position: 1);
    expect(withMood([], 2027).single.id, 'mood-2027');
    expect(withMood([mine], 2027), [mine]);
    expect(withMood([mine], 2028).map((log) => log.year), [2028, 2027]);

    final store = MemoryDocStore();
    final logs = LogRepository(store);
    await logs.setScore('mood-2027', DateTime(2027, 1, 4), 7);
    expect(store.docs['logs/mood-2027'], {
      'title': 'Mood',
      'year': 2027,
      'position': 0,
    });
    // A later change leaves the log itself alone.
    await logs.renameLog('mood-2027', 'Feelings');
    await logs.setNote('mood-2027', DateTime(2027, 1, 4), 'Good');
    expect(store.docs['logs/mood-2027']!['title'], 'Feelings');
    expect(store.docs['logs/mood-2027/days/2027-01-04']!['score'], 7);
  });

  test('the routine in force is the latest one that has started', () {
    const january = Routine(
      start: '2027-01-01',
      days: {
        1: ['gym'],
      },
    );
    const march = Routine(
      start: '2027-03-01',
      days: {
        1: ['tennis'],
      },
    );
    String? start(DateTime day) => routineOn([march, january], day).start;
    expect(start(DateTime(2026, 12, 31)), '');
    expect(start(DateTime(2027, 2, 28)), '2027-01-01');
    expect(start(DateTime(2027, 3, 1)), '2027-03-01');
  });

  test('changing the routine leaves earlier days alone', () async {
    final repository = RoutineRepository(MemoryDocStore());
    final monday = DateTime(2027, 1, 4);
    await repository.setWeekday(Routine.none, monday, 1, ['gym']);
    var routines = await repository.watchRoutines().first;
    await repository.setWeekday(
      routineOn(routines, addDays(monday, 7)),
      addDays(monday, 7),
      1,
      ['tennis'],
    );
    routines = await repository.watchRoutines().first;
    expect(routineOn(routines, monday).on(1), ['gym']);
    expect(routineOn(routines, addDays(monday, 7)).on(1), ['tennis']);
  });

  test('ticks for one day are kept apart', () async {
    final repository = RoutineRepository(MemoryDocStore());
    final day = DateTime(2027, 1, 4);
    await repository.setDone(day, 'gym', true);
    await repository.setDone(day, 'frm', true);
    await repository.setDone(day, 'gym', false);
    expect(await repository.watchDone().first, {
      '2027-01-04': {'frm'},
    });
  });

  test('saving a color keeps the note', () async {
    final logs = LogRepository(MemoryDocStore());
    final day = DateTime(2027, 1, 4);
    await logs.setNote('a', day, 'Ran 5k');
    await logs.setColor('a', day, '5EAD42');
    final entry = (await logs.watchDays('a').first)['2027-01-04']!;
    expect((entry.note, entry.color), ('Ran 5k', '5EAD42'));
  });

  test('deleting a log deletes its days and nothing else', () async {
    final store = MemoryDocStore({
      'logs/a': {},
      'logs/a/days/2027-01-04': {},
      'logs/ab': {},
      'logs/ab/days/2027-01-04': {},
    });
    await LogRepository(store).deleteLog('a', loggedDays: 1);
    expect(store.docs.keys, [
      'logs/ab',
      'logs/ab/days/2027-01-04',
      'profile/score',
    ]);
    expect(await LogRepository(store).watchDeletedDays().first, 1);
  });

  group('file store', () {
    late Directory folder;
    late File file;
    setUp(() {
      folder = Directory.systemTemp.createTempSync('habeat');
      file = File('${folder.path}/habeat.json');
    });
    tearDown(() => folder.deleteSync(recursive: true));

    test('data survives reopening the app', () async {
      final store = await FileDocStore.open(file);
      await Future.wait([
        for (var i = 0; i < 50; i++) store.merge('logs/$i', {'title': '$i'}),
      ]);
      final reopened = await FileDocStore.open(file);
      expect(reopened.docs.length, 50);
      expect(reopened.docs['logs/49'], {'title': '49'});
    });

    test('an unreadable file is set aside, not overwritten', () async {
      file.writeAsStringSync('{"logs/a": {"ti');
      final store = await FileDocStore.open(file);
      await store.merge('logs/b', {'title': 'b'});
      final kept = folder.listSync().whereType<File>().firstWhere(
        (f) => f.path.contains('unreadable'),
      );
      expect(kept.readAsStringSync(), '{"logs/a": {"ti');
      expect((await FileDocStore.open(file)).docs.keys, ['logs/b']);
    });

    test('a damaged file is replaced by the last saved copy', () async {
      final store = await FileDocStore.open(file);
      await store.merge('logs/a', {'title': 'a'});
      await store.save();
      await store.merge('logs/b', {'title': 'b'});
      file.writeAsStringSync('{"logs/a": {"ti');
      final recovered = await FileDocStore.open(file);
      expect(recovered.docs.keys, ['logs/a']);
      await recovered.merge('logs/c', {'title': 'c'});
      final reopened = await FileDocStore.open(file);
      expect(reopened.docs.keys, ['logs/a', 'logs/c']);
    });
  });
}
