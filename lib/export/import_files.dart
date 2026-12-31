import 'dart:convert';

import '../core/dates.dart';
import '../data/doc_store.dart';
import '../focus/focus_models.dart';
import '../logs/log_models.dart';
import '../tasks/task_models.dart';

/// What was in a file that somebody wants to import.
class ImportFile {
  const ImportFile(this.records, {this.leftOut = 0, this.testDay});

  final Map<String, Fields> records;

  /// How many records this version of the app didn't fully understand. They
  /// come from a newer version, or were changed by hand.
  final int leftOut;

  /// The day that counts as today in a file with test data, or null when the
  /// file has somebody's real records.
  final DateTime? testDay;

  /// The first and last day in the file, or null when it has none.
  (String, String)? get span {
    final days = [
      for (final path in records.keys)
        if (_date.hasMatch(path.split('/').last)) path.split('/').last,
    ]..sort();
    return days.isEmpty ? null : (days.first, days.last);
  }
}

/// Reads `habeat-everything.json` from an export, or a file with test data.
///
/// Test data is the same map of records, wrapped so that it can move along
/// with the calendar: `{"testDay": "2027-01-04", "records": {...}}`.
///
/// Only what the app itself could have written gets through, because a record
/// of the wrong shape could keep the app from opening, or be refused by the
/// cloud. Throws a [FormatException] when there is nothing to import.
ImportFile readImport(String text) {
  final json = jsonDecode(text);
  if (json is! Map) throw const FormatException('Not a map of records');
  // Paths always have a slash, so these can't be records themselves.
  final records = json['records'] ?? json;
  final testDay = json['testDay'];
  if (records is! Map) throw const FormatException('No records');
  if (testDay != null && !_isDate(testDay)) {
    throw const FormatException('Unreadable test day');
  }

  final found = <String, Fields>{};
  var leftOut = 0;
  for (final MapEntry(key: path as String, :value) in records.entries) {
    // A timer that ran back then means nothing now.
    if (path == timerPath) continue;
    final kind = _kindOf(path);
    if (kind == null || value is! Map) {
      leftOut++;
      continue;
    }
    final known = <String, Object?>{
      for (final field in value.entries)
        if (kind.containsKey(field.key)) field.key as String: field.value,
    };
    if (kind.entries.any((field) => !field.value(known[field.key]))) {
      leftOut++;
      continue;
    }
    if (known.length < value.length) leftOut++;
    found[path] = known;
  }
  if (found.isEmpty) throw const FormatException('No records');
  return ImportFile(
    found,
    leftOut: leftOut,
    testDay: testDay == null ? null : DateTime.parse(testDay as String),
  );
}

/// Adds [imported] to [current]. Where both have something, [current] wins.
Map<String, Fields> fillIn(
  Map<String, Fields> current,
  Map<String, Fields> imported,
) => {
  for (final MapEntry(key: path, value: fields) in imported.entries)
    path: mergeFields(fields, current[path] ?? const {}),
};

/// Moves test data so that its [testDay] lands on [today].
///
/// The weekly plan turns along with the days, so a day keeps the activities it
/// was planned with even when it lands on another weekday. Logs belong to a
/// year, so their days may end up in the log of another one. For that, ids of
/// logs in test data end in their year, as in `mood-2027`.
Map<String, Fields> moveTestData(
  Map<String, Fields> records,
  DateTime testDay,
  DateTime today,
) {
  final shift = daysBetween(testDay, today);
  DateTime move(String date) => addDays(DateTime.parse(date), shift);
  String logId(String id, int year) =>
      '${id.replaceFirst(RegExp(r'-\d{4}$'), '')}-$year';

  final moved = <String, Fields>{};
  void addLog(String id, int year) {
    if (records['logs/$id'] case final log?) {
      moved['logs/${logId(id, year)}'] = {...log, 'year': year};
    }
  }

  for (final MapEntry(key: path, value: fields) in records.entries) {
    switch (path.split('/')) {
      case ['logs', final id]:
        addLog(id, (fields['year']! as int) + today.year - testDay.year);
      case ['logs', final id, 'days', final date]:
        final day = move(date);
        addLog(id, day.year);
        moved['logs/${logId(id, day.year)}/days/${dateKey(day)}'] = fields;
      case ['routines', final date]:
        moved['routines/${dateKey(move(date))}'] = {
          'days': {
            for (final MapEntry(:key, :value)
                in (fields['days']! as Map).entries)
              '${(int.parse(key as String) - 1 + shift) % 7 + 1}': value,
          },
        };
      case [final collection && ('routineDays' || 'focusDays'), final date]:
        moved['$collection/${dateKey(move(date))}'] = fields;
      case ['tasks', _]:
        final doneOn = fields['doneOn'] as String?;
        moved[path] = {
          ...fields,
          'day': dateKey(move(fields['day']! as String)),
          if (doneOn != null) 'doneOn': dateKey(move(doneOn)),
        };
      default:
        moved[path] = fields;
    }
  }
  return moved;
}

typedef _Check = bool Function(Object? value);

/// The fields of the kind of record at [path], each with what it may hold, or
/// null for a path the app doesn't use. They match `firebase/firestore.rules`.
Map<String, _Check>? _kindOf(String path) => switch (path.split('/')) {
  ['logs', final id] when _isId(id) => {
    'title': _isName,
    'year': (value) => value is int && value >= 1 && value <= 9999,
    'position': (value) => value == null || value is int,
  },
  ['logs', final id, 'days', final date] when _isId(id) && _isDate(date) => {
    'color': (value) =>
        value == null || value is String && _color.hasMatch(value),
    'score': (value) => value == null || _isWithin(value, 1, maxScore),
    'note': (value) => value == null || value is String && value.length <= 2000,
    // No longer used, but older days still have them.
    'tags': (value) => value == null || _isTexts(value, most: 10),
    'updatedAt': (value) => value == null || value is String,
  },
  ['activities', final id] when _isId(id) => {
    'name': _isName,
    'remindAt': _isTime,
    // Other times by weekday, where null is no reminder.
    'remindOn': (value) =>
        value == null ||
        value is Map &&
            value.entries.every(
              (day) => _weekday.hasMatch('${day.key}') && _isTime(day.value),
            ),
  },
  ['routines', final date] when _isDate(date) => {
    'days': (value) =>
        value is Map &&
        value.entries.every(
          (day) => _weekday.hasMatch('${day.key}') && _isTexts(day.value),
        ),
  },
  ['routineDays', final date] when _isDate(date) => {
    'done': (value) =>
        value is Map &&
        value.entries.every((tick) => _isId(tick.key) && tick.value is bool),
  },
  ['tasks', final id] when _isId(id) => {
    'name': _isName,
    'level': TaskLevel.values.asNameMap().containsKey,
    'day': _isDate,
    'remindAt': _isTime,
    'position': (value) => value is int,
    'doneOn': (value) => value == null || _isDate(value),
  },
  ['focusDays', final date] when _isDate(date) => {
    'sessions': (value) =>
        value is Map &&
        value.entries.every(
          (entry) => _isId(entry.key) && _isSession(entry.value),
        ),
  },
  ['profile', 'score'] => {
    'deletedDays': (value) => value == null || value is int && value >= 0,
  },
  ['profile', 'focus'] => {
    'focus': (value) => value == null || _isWithin(value, 1, maxFocusMinutes),
    'rest': (value) => value == null || _isWithin(value, 1, maxBreakMinutes),
  },
  ['profile', 'camp'] => {
    'away': (value) => value == null || _isTexts(value, most: 100),
    'bought': (value) =>
        value == null ||
        value is Map &&
            value.length <= 100 &&
            value.values.every((price) => price is int && price >= 0),
    'looks': _isLooks,
  },
  ['profile', 'me'] => {'looks': _isLooks},
  _ => null,
};

final _id = RegExp(r'^(?!__)[A-Za-z0-9_-]{1,100}$');
final _date = RegExp(r'^\d{4}-\d{2}-\d{2}$');
final _color = RegExp(r'^[0-9A-Fa-f]{6}$');
final _weekday = RegExp(r'^[1-7]$');

bool _isId(Object? value) => value is String && _id.hasMatch(value);

/// Also refuses dates that don't exist, such as 31 February.
bool _isDate(Object? value) =>
    value is String &&
    _date.hasMatch(value) &&
    dateKey(DateTime.parse(value)) == value;

bool _isTime(Object? value) =>
    value == null || value is String && minuteOf(value) != null;

bool _isName(Object? value) => value is String && value.length <= 100;

bool _isWithin(Object? value, int least, int most) =>
    value is int && value >= least && value <= most;

bool _isTexts(Object? value, {int most = 1000}) =>
    value is List && value.length <= most && value.every((v) => v is String);

bool _isLooks(Object? value) =>
    value == null ||
    value is Map &&
        value.length <= 100 &&
        value.values.every((look) => look is String && look.length <= 100);

bool _isSession(Object? value) =>
    value is Map &&
    _isWithin(value['minutes'], 1, maxFocusMinutes) &&
    (value['activityId'] == null || value['activityId'] is String);
