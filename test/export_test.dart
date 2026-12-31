import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:habeat/data/doc_store.dart';
import 'package:habeat/export/export_files.dart';

void main() {
  test('records become tables sorted by date, and a complete file', () {
    final docs = <String, Fields>{
      'logs/a': {'title': 'Mood, 2027'},
      'logs/a/days/2027-01-05': {'score': 7, 'note': 'Said "hi"\nпривет'},
      'logs/a/days/2027-01-04': {'color': '5EAD42'},
      'activities/gym': {'name': 'Gym'},
      'routineDays/2027-01-04': {
        'done': {'gym': true, 'old': true, 'skipped': false},
      },
      'tasks/a': {'name': 'Renew passport', 'doneOn': '2027-01-05'},
      'tasks/b': {'name': 'Still open', 'doneOn': null},
      'focusDays/2027-01-04': {
        'sessions': {
          '1': {'minutes': 25, 'activityId': null},
          '2': {'minutes': 50, 'activityId': 'gym'},
        },
      },
    };
    final files = exportFiles(docs);
    expect(
      files['habeat-days.csv'],
      '\uFEFFDate,Log,Score,Color,Note\r\n'
      '2027-01-04,"Mood, 2027",,5EAD42,\r\n'
      '2027-01-05,"Mood, 2027",7,,"Said ""hi""\nпривет"\r\n',
    );
    final routine = files['habeat-routine.csv']!.trim().split('\r\n');
    expect(routine, hasLength(6));
    expect(
      routine,
      containsAll([
        '2027-01-04,Gym,Done,',
        '2027-01-04,Removed activity,Done,',
        '2027-01-05,Renew passport,Task,',
        '2027-01-04,,Focus,25',
        '2027-01-04,Gym,Focus,50',
      ]),
    );
    expect(jsonDecode(files['habeat-everything.json']!), docs);
  });
}
