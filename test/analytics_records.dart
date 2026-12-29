import 'dart:math';

import 'package:habeat/core/dates.dart';
import 'package:habeat/data/doc_store.dart';

/// Half a year of made-up records, the same every time.
Map<String, Fields> sampleRecords(DateTime today) {
  final random = Random(7);
  const week = {
    '1': ['gym', 'frm'],
    '2': ['tennis', 'code'],
    '3': ['gym', 'frm', 'russian'],
    '4': ['vocals', 'code'],
    '5': ['gym', 'frm'],
    '6': ['tennis', 'frm', 'russian'],
    '7': ['frm', 'photos'],
  };
  final docs = <String, Fields>{
    'logs/mood': {'title': 'Mood', 'year': today.year, 'position': 1},
    'logs/study': {'title': 'Study', 'year': today.year, 'position': 2},
    'activities/gym': {'name': 'Gym'},
    'activities/frm': {'name': 'FRM'},
    'activities/tennis': {'name': 'Tennis'},
    'activities/code': {'name': 'LeetCode'},
    'activities/russian': {'name': 'Russian'},
    'activities/vocals': {'name': 'Vocals'},
    'activities/photos': {'name': 'Wildlife photography'},
    'routines/${today.year}-01-01': {'days': week},
  };
  for (
    var day = DateTime(today.year);
    !day.isAfter(today);
    day = addDays(day, 1)
  ) {
    final key = dateKey(day);
    final done = {
      for (final id in week['${day.weekday}']!)
        if (random.nextDouble() < (id == 'russian' ? 0.45 : 0.75)) id: true,
    };
    docs['routineDays/$key'] = {'done': done};
    final lift = done.containsKey('gym') ? 2 : 0;
    if (random.nextDouble() < 0.94) {
      docs['logs/mood/days/$key'] = {'score': 2 + lift + random.nextInt(6)};
    }
    if (random.nextDouble() < 0.9) {
      docs['logs/study/days/$key'] = {
        'score': 3 + done.length + random.nextInt(4),
      };
    }
    if (done.containsKey('frm') || done.containsKey('code')) {
      docs['focusDays/$key'] = {
        'sessions': {
          '1': {
            'minutes': 25 * (1 + random.nextInt(3)),
            'activityId': done.containsKey('frm') ? 'frm' : 'code',
          },
          if (random.nextBool()) '2': {'minutes': 25, 'activityId': null},
        },
      };
    }
  }
  return docs;
}
