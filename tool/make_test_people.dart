import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:habeat/core/dates.dart';
import 'package:habeat/data/doc_store.dart';

/// Writes the made-up people in `test_data`. Run it from the repository's main
/// folder with `dart run tool/make_test_people.dart`.
///
/// The files hold only records. The app works out streaks, levels and visitors
/// from them, so whatever is added to the game later needs no new files.
void main() {
  for (final MapEntry(key: name, value: person) in testPeople.entries) {
    File('test_data/$name.json').writeAsStringSync(testFile(person));
  }
}

class TestPerson {
  const TestPerson(
    this.days, {
    this.doneToday = true,
    this.doesAll = false,
    this.misses = false,
  });

  /// Length of the routine, today included.
  final int days;

  /// Whether today's quests are done already, or left to tick off.
  final bool doneToday;

  /// Every quest of every day, or at least half of them.
  final bool doesAll;

  /// Skips whole days now and then, which puts the fire out.
  final bool misses;
}

const testPeople = {
  'new': TestPerson(1, doneToday: false),
  'streak-7': TestPerson(7, doesAll: true),
  'streak-30': TestPerson(30),
  'streak-99-tick-today-for-100': TestPerson(100, doneToday: false),
  'streak-100': TestPerson(100),
  'streak-299-tick-today-for-300': TestPerson(300, doneToday: false),
  'streak-400': TestPerson(400),
  'on-and-off': TestPerson(200, misses: true),
};

/// The day the files are written for. The app moves it to the real today.
final _today = DateTime(2027, 1, 4);

const _week = {
  1: ['gym', 'study'],
  2: ['tennis', 'code'],
  3: ['gym', 'study', 'language'],
  4: ['singing', 'code'],
  5: ['gym', 'study'],
  6: ['tennis', 'study', 'language'],
  7: ['reading', 'photos'],
};

const _colors = ['D94F4F', 'E8963A', 'E8D44D', '9CCB4B', '5EAD42'];

/// One record per line, so that changes are easy to read.
String testFile(TestPerson person) {
  final lines = [
    for (final MapEntry(:key, :value) in testRecords(person).entries)
      '    ${jsonEncode(key)}: ${jsonEncode(value)}',
  ];
  return '{\n  "testDay": "${dateKey(_today)}",\n'
      '  "records": {\n${lines.join(',\n')}\n  }\n}\n';
}

/// The same every time.
Map<String, Fields> testRecords(TestPerson person) {
  final random = Random(person.days);
  final start = addDays(_today, 1 - person.days);
  final docs = <String, Fields>{
    'activities/gym': {'name': 'Gym'},
    'activities/study': {'name': 'Study'},
    'activities/tennis': {'name': 'Tennis'},
    'activities/code': {'name': 'Coding'},
    'activities/language': {'name': 'Language'},
    'activities/singing': {'name': 'Singing'},
    'activities/reading': {'name': 'Reading'},
    'activities/photos': {'name': 'Photography'},
    'routines/${dateKey(start)}': {
      'days': {for (final day in _week.entries) '${day.key}': day.value},
    },
    for (var year = start.year; year <= _today.year; year++) ...{
      'logs/mood-$year': {'title': 'Mood', 'year': year, 'position': 0},
      'logs/sleep-$year': {'title': 'Sleep', 'year': year, 'position': 1},
    },
  };
  for (var day = start; !day.isAfter(_today); day = addDays(day, 1)) {
    if (day == _today && !person.doneToday) continue;
    if (person.misses && random.nextDouble() < 0.2) continue;
    final date = dateKey(day);
    final planned = [..._week[day.weekday]!]..shuffle(random);
    final least = (planned.length / 2).ceil();
    final count = person.doesAll
        ? planned.length
        : least + random.nextInt(planned.length - least + 1);
    final done = planned.take(count).toList();
    docs['routineDays/$date'] = {
      'done': {for (final id in done) id: true},
    };

    final sleep = 3 + random.nextInt(8);
    final mood =
        ((sleep + (done.contains('gym') ? 9 : 5) + random.nextInt(4)) / 2)
            .round()
            .clamp(1, 10);
    docs['logs/mood-${day.year}/days/$date'] = {
      'score': mood,
      'color': _colors[(mood - 1) ~/ 2],
      if (random.nextInt(9) == 0) 'note': 'A made-up note for testing',
    };
    if (random.nextDouble() < 0.9) {
      docs['logs/sleep-${day.year}/days/$date'] = {
        'score': sleep,
        'color': _colors[(sleep - 1) ~/ 2],
      };
    }
    if (done.contains('study') || done.contains('code')) {
      docs['focusDays/$date'] = {
        'sessions': {
          '1': {
            'minutes': 25 * (1 + random.nextInt(3)),
            'activityId': done.contains('study') ? 'study' : 'code',
          },
        },
      };
    }
  }
  return docs;
}
