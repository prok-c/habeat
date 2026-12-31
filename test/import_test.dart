import 'dart:convert';
import 'dart:io';

import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:habeat/account/account.dart';
import 'package:habeat/core/dates.dart';
import 'package:habeat/core/today.dart';
import 'package:habeat/data/doc_store.dart';
import 'package:habeat/data/file_doc_store.dart';
import 'package:habeat/data/firestore_doc_store.dart';
import 'package:habeat/export/export_files.dart';
import 'package:habeat/export/import_files.dart';
import 'package:habeat/game/progress.dart';
import 'package:habeat/game/progress_provider.dart';

import '../tool/make_test_people.dart';

void main() {
  // One of each kind of record, as in firebase/rules.test.js.
  final everything = <String, Fields>{
    'logs/a': {'title': 'Study', 'year': 2027, 'position': 1},
    'logs/a/days/2027-01-04': {
      'color': '5EAD42',
      'score': 10,
      'note': 'привет',
      'tags': ['t'],
      'updatedAt': '2027-01-04T09:00:00Z',
    },
    'logs/a/days/2027-01-05': {'score': null},
    'activities/gym': {
      'name': 'Gym',
      'remindAt': '09:00',
      'remindOn': {'6': '10:30', '7': null},
    },
    'routines/2027-01-04': {
      'days': {
        '1': ['gym'],
        '2': <String>[],
      },
    },
    'routineDays/2027-01-04': {
      'done': {'gym': true},
    },
    'tasks/passport': {
      'name': 'Renew passport',
      'level': 'hard',
      'day': '2027-01-03',
      'remindAt': '18:30',
      'position': 1,
      'doneOn': '2027-01-04',
    },
    'focusDays/2027-01-04': {
      'sessions': {
        '1': {'minutes': 25, 'activityId': null},
      },
    },
    'profile/score': {'deletedDays': 2},
    'profile/focus': {'focus': 25, 'rest': 5},
    'profile/me': {
      'looks': {'hair': 'curly', 'hat': 'turban', 'hatColor': '12AB34'},
    },
    'profile/camp': {
      'away': ['fox', 'someone new'],
      'bought': {'castle': 100},
      'looks': {'home': 'castle'},
    },
  };

  group('reading', () {
    test('an export comes back as it was, but for a running timer', () {
      final file = readImport(
        exportFiles({
          ...everything,
          'timer/current': {'startedAt': 1},
        })['habeat-everything.json']!,
      );
      expect(file.records, everything);
      expect(file.leftOut, 0);
      expect(file.testDay, isNull);
      expect(file.span, ('2027-01-04', '2027-01-05'));
    });

    test('what a newer version added is left out, and counted', () {
      final file = readImport(
        jsonEncode({
          'activities/gym': {'name': 'Gym', 'icon': 'x'},
          'badges/first': {'at': 1},
          'activities/frm': {'name': 'FRM'},
        }),
      );
      expect(file.records, {
        'activities/gym': {'name': 'Gym'},
        'activities/frm': {'name': 'FRM'},
      });
      expect(file.leftOut, 2);
    });

    test('damaged records and odd paths are left out', () {
      final bad = <String, Object?>{
        'logs/a': {'title': 5, 'year': 2027},
        'logs/b': {'title': 'No year'},
        'logs/a/days/2027-02-31': {'score': 1},
        'logs/a/days/2027-01-04': {'score': 11},
        'logs/a/days/2027-01-05': {'color': 'red'},
        'logs/../days/2027-01-05': {'score': 1},
        'logs/__a__': {'title': 'Reserved', 'year': 2027},
        'activities/': {'name': 'No id'},
        'activities/x': 'text',
        'routines/2027-01-04': {
          'days': {'monday': <String>[]},
        },
        'routines/2027-01-05': <String, Object?>{},
        'tasks/a': {
          'name': 'Odd level',
          'level': 'epic',
          'day': '2027-01-04',
          'position': 1,
        },
        'tasks/b': {
          'name': 'Odd day',
          'level': 'easy',
          'day': '2027-01-04',
          'position': 1,
          'doneOn': 'today',
        },
        'focusDays/2027-01-04': {
          'sessions': {
            '1': {'minutes': '25'},
          },
        },
      };
      final file = readImport(
        jsonEncode({
          ...bad,
          'activities/gym': {'name': 'Gym'},
        }),
      );
      expect(file.records.keys, ['activities/gym']);
      expect(file.leftOut, bad.length);
    });

    test('files without records are refused', () {
      for (final text in [
        '',
        'hello',
        '[]',
        '{}',
        '{"a": 1}',
        '{"records": 1}',
      ]) {
        expect(() => readImport(text), throwsFormatException, reason: text);
      }
    });

    test('it knows every field that the database rules allow', () {
      final rules = File('firebase/firestore.rules').readAsStringSync();
      final allowed = {
        for (final list in RegExp(r'hasOnly\(\[(.*?)\]\)').allMatches(rules))
          for (final field in RegExp("'(.*?)'").allMatches(list[1]!)) field[1],
      };
      expect(allowed, {for (final fields in everything.values) ...fields.keys});
    });
  });

  group('storing', () {
    final mine = <String, Fields>{
      'activities/gym': {'name': 'My gym'},
      'activities/old': {'name': 'Old'},
      'routineDays/2027-01-04': {
        'done': {'gym': false, 'old': true},
      },
    };

    test('adding keeps what is there and fills in the rest', () {
      final added = fillIn(mine, everything);
      expect(added.keys, everything.keys);
      expect(added['activities/gym'], {
        ...everything['activities/gym']!,
        'name': 'My gym',
      });
      expect(added['routineDays/2027-01-04'], {
        'done': {'gym': false, 'old': true},
      });
      expect(added['logs/a'], everything['logs/a']);
    });

    late Directory folder;
    setUp(() => folder = Directory.systemTemp.createTempSync());
    tearDown(() => folder.deleteSync(recursive: true));

    for (final (name, open) in <(String, Future<DocStore> Function())>[
      ('phone', () => FileDocStore.open(File('${folder.path}/habeat.json'))),
      ('cloud', () async => FirestoreDocStore(FakeFirebaseFirestore(), 'me')),
    ]) {
      test('$name: records are added, or replace all others', () async {
        final store = await open();
        await store.putAll(mine);
        final seen = <List<String>>[];
        final watching = store
            .watch('activities')
            .listen(
              (docs) => seen.add([for (final doc in docs) doc.id]..sort()),
            );
        await pumpEventQueue();
        await store.putAll(everything);
        expect(await store.readAll(), {...mine, ...everything});
        await store.putAll(everything, removeOthers: true);
        expect(await store.readAll(), everything);
        await pumpEventQueue();
        expect(seen.first, ['gym', 'old']);
        expect(seen.last, ['gym']);
        await watching.cancel();
      });
    }

    test('an import on the phone is still there after a restart', () async {
      final file = File('${folder.path}/habeat.json');
      await (await FileDocStore.open(file)).putAll(everything);
      expect((await FileDocStore.open(file)).docs, everything);
    });
  });

  group('test people', () {
    /// What the app shows for a file in `test_data` that is opened on [today].
    Future<Progress> progressOf(
      String name,
      DateTime today, [
      Map<String, Fields> extra = const {},
    ]) async {
      final file = readImport(File('test_data/$name.json').readAsStringSync());
      final docs = moveTestData(file.records, file.testDay!, today);
      for (final MapEntry(:key, :value) in extra.entries) {
        docs[key] = mergeFields(docs[key] ?? const {}, value);
      }
      final container = ProviderContainer.test(
        overrides: [
          localStoreProvider.overrideWithValue(MemoryDocStore(docs)),
          todayProvider.overrideWithValue(today),
        ],
      );
      final progress = container.listen(progressProvider, (_, _) {});
      // The more logs there are, the longer it takes to load them all.
      for (var i = 0; i < 20 && progress.read() == null; i++) {
        await pumpEventQueue();
      }
      return progress.read()!;
    }

    // Every weekday, both sides of New Year, and around 29 February.
    final todays = [
      for (var i = 0; i < 8; i++) addDays(DateTime(2026, 12, 28), i),
      DateTime(2027, 6, 30),
      DateTime(2028, 2, 29),
      DateTime(2028, 3, 1),
    ];

    test('the files are what the tool writes', () {
      expect(
        {for (final file in Directory('test_data').listSync()) file.path},
        {for (final name in testPeople.keys) 'test_data/$name.json'},
      );
      for (final MapEntry(key: name, value: person) in testPeople.entries) {
        final file = File('test_data/$name.json').readAsStringSync();
        expect(file, testFile(person), reason: name);
        final read = readImport(file);
        expect(read.leftOut, 0, reason: name);
        expect(read.records, testRecords(person), reason: name);
      }
    });

    test('a task moves along with its days', () {
      final moved = moveTestData(
        {
          'tasks/a': {'day': '2027-01-03', 'doneOn': '2027-01-04'},
          'tasks/b': {'day': '2027-01-04', 'doneOn': null},
        },
        DateTime(2027, 1, 4),
        DateTime(2027, 2, 1),
      );
      expect(moved, {
        'tasks/a': {'day': '2027-01-31', 'doneOn': '2027-02-01'},
        'tasks/b': {'day': '2027-02-01', 'doneOn': null},
      });
    });

    test('streaks are right whatever day a file is opened', () async {
      for (final today in todays) {
        for (final (name, streak) in [
          ('new', 0),
          ('streak-7', 7),
          ('streak-30', 30),
          ('streak-99-tick-today-for-100', 99),
          ('streak-100', 100),
          ('streak-299-tick-today-for-300', 299),
          ('streak-400', 400),
        ]) {
          final progress = await progressOf(name, today);
          final quests = testRecords(testPeople[name]!).entries
              .where((doc) => doc.key.startsWith('routineDays/'))
              .fold(0, (sum, doc) => sum + (doc.value['done']! as Map).length);
          expect(progress.fire.current, streak, reason: '$name on $today');
          expect(progress.arrivedVisitors.toSet(), {
            for (final MapEntry(key: visitor, value: Milestone(:feat, :goal))
                in visitors.entries)
              if (goal <= (feat == Feat.streak ? streak : quests)) visitor,
          });
          expect(
            progress.fedToday,
            name.startsWith('streak-') && !name.contains('tick'),
          );
        }
        final everything = await progressOf('everything', today);
        expect(everything.arrivedVisitors, hasLength(visitors.length));
        expect(everything.fire.current, 1000);
        final onAndOff = await progressOf('on-and-off', today);
        expect(onAndOff.fire.best, lessThan(200));
      }
    });

    test("ticking today's quests off takes the streak further", () async {
      final today = DateTime(2027, 2, 3);
      final progress = await progressOf(
        'streak-299-tick-today-for-300',
        today,
        {
          'routineDays/${dateKey(today)}': {
            'done': {for (final id in _allActivities) id: true},
          },
        },
      );
      expect(progress.fire.current, 300);
    });

    test('days move into the log of their own year', () {
      final file = readImport(
        File('test_data/streak-400.json').readAsStringSync(),
      );
      for (final today in todays) {
        final docs = moveTestData(file.records, file.testDay!, today);
        expect(readImport(jsonEncode(docs)).leftOut, 0);
        for (final path in docs.keys.where((path) => path.contains('/days/'))) {
          final [_, log, _, date] = path.split('/');
          expect(docs['logs/$log']!['year'], int.parse(date.substring(0, 4)));
          expect(log, endsWith(date.substring(0, 4)));
          expect(date.compareTo(dateKey(today)), lessThanOrEqualTo(0));
        }
        expect(
          docs.keys.where((path) => path.contains('/days/')),
          hasLength(
            file.records.keys.where((path) => path.contains('/days/')).length,
          ),
        );
      }
    });
  });
}

const _allActivities = [
  'gym',
  'study',
  'tennis',
  'code',
  'language',
  'singing',
  'reading',
  'photos',
];
