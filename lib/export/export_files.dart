import 'dart:convert';

import '../data/doc_store.dart';

/// The person's records as files: two tables that open in any spreadsheet app,
/// and one file with everything exactly as it is stored.
Map<String, String> exportFiles(Map<String, Fields> docs) {
  final days = <List<Object?>>[];
  final routine = <List<Object?>>[];

  String activity(Object? id) =>
      docs['activities/$id']?['name'] as String? ?? 'Removed activity';

  for (final MapEntry(key: path, value: fields) in docs.entries) {
    switch (path.split('/')) {
      case ['logs', final log, 'days', final date]:
        days.add([
          date,
          docs['logs/$log']?['title'],
          fields['score'],
          fields['color'],
          fields['note'],
        ]);
      case ['routineDays', final date]:
        for (final MapEntry(:key, :value)
            in (fields['done'] as Map? ?? const {}).entries) {
          if (value == true) routine.add([date, activity(key), 'Done', null]);
        }
      case ['tasks', _]:
        if (fields['doneOn'] case final date?) {
          routine.add([date, fields['name'], 'Task', null]);
        }
      case ['focusDays', final date]:
        for (final session in (fields['sessions'] as Map? ?? const {}).values) {
          final id = (session as Map)['activityId'];
          routine.add([
            date,
            id == null ? null : activity(id),
            'Focus',
            session['minutes'],
          ]);
        }
    }
  }

  return {
    'habeat-days.csv': _csv(['Date', 'Log', 'Score', 'Color', 'Note'], days),
    'habeat-routine.csv': _csv([
      'Date',
      'Activity',
      'What',
      'Minutes',
    ], routine),
    'habeat-everything.json': const JsonEncoder.withIndent('  ').convert(docs),
  };
}

/// Starts with a mark that makes Excel read other alphabets correctly.
String _csv(List<String> header, List<List<Object?>> rows) {
  rows.sort((a, b) {
    final byDate = '${a[0]}'.compareTo('${b[0]}');
    return byDate != 0 ? byDate : '${a[1]}'.compareTo('${b[1]}');
  });
  return '\uFEFF${[header, ...rows].map((row) => row.map(_cell).join(',')).join('\r\n')}\r\n';
}

String _cell(Object? value) {
  final text = '${value ?? ''}';
  return text.contains(RegExp('[",\r\n]'))
      ? '"${text.replaceAll('"', '""')}"'
      : text;
}
