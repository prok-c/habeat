import '../core/dates.dart';
import '../data/doc_store.dart';
import '../focus/focus_models.dart';
import '../logs/log_models.dart';
import '../me/camper_repository.dart';
import '../routine/routine_models.dart';

/// What to add to an account so that it holds [cloud] and [phone] together.
/// Nothing in the account is lost, and doing it twice changes nothing more.
///
/// The same quest or log made in both places has two ids, so the phone's
/// records take over the id of the cloud's one with the same name.
Map<String, Fields> combineRecords({
  required Map<String, Fields> cloud,
  required Map<String, Fields> phone,
  required DateTime today,
}) {
  if (cloud.isEmpty) return phone;
  final quests = _sameIds(cloud, phone, 'activities', _questName);
  final logs = _sameIds(cloud, phone, 'logs', _logName);
  String quest(String id) => quests[id] ?? id;

  final found = <String, Fields>{};
  for (final MapEntry(key: path, value: fields) in phone.entries) {
    final parts = path.split('/');
    switch (parts) {
      case ['activities', final id] when quests.containsKey(id):
        // The account's reminder stays, if it has one.
        final to = 'activities/${quests[id]}';
        final times = {...fields}..remove('name');
        final there = cloud[to]!;
        if (times.isNotEmpty &&
            there['remindAt'] == null &&
            there['remindOn'] == null) {
          found[to] = times;
        }
      case ['logs', final id] when logs.containsKey(id):
        break;
      case ['routines', _]:
        // They come below, all at once.
        break;
      case ['logs', final id, ...final rest]:
        final to = ['logs', logs[id] ?? id, ...rest].join('/');
        found[to] = rest.isEmpty ? fields : _filled(fields, cloud[to]);
      case ['routineDays', _]:
        found[path] = _ticks(fields, cloud[path], quest);
      case ['focusDays', _]:
        found[path] = {
          ...fields,
          'sessions': {
            for (final MapEntry(key: id, value: session) in _map(
              fields['sessions'],
            ).entries)
              id: _withQuest(_map(session), quest),
          },
        };
      case _ when path == timerPath:
        found[path] = _withQuest(fields, quest);
      case _ when path == camperPath && cloud.containsKey(path):
        // The account's camper keeps its clothes.
        break;
      case ['profile', 'score']:
        // Not added up, as that would count twice when it is done again.
        final (here, there) = (
          fields['deletedDays'] as int? ?? 0,
          cloud[path]?['deletedDays'] as int? ?? 0,
        );
        found[path] = {'deletedDays': here > there ? here : there};
      default:
        found[path] = fields;
    }
  }
  return {
    ...found,
    ..._routines(cloud: cloud, phone: phone, today: today, quest: quest),
  };
}

/// Whether both have a weekly routine for [today].
bool haveTwoRoutines(
  Map<String, Fields> cloud,
  Map<String, Fields> phone,
  DateTime today,
) =>
    !routineOn(_routinesIn(cloud), today).isEmpty &&
    !routineOn(_routinesIn(phone), today).isEmpty;

/// From [today] on, each weekday has the quests of both.
///
/// Earlier days can only have one plan. That is the account's, unless nothing
/// was ticked there since the phone got its own.
Map<String, Fields> _routines({
  required Map<String, Fields> cloud,
  required Map<String, Fields> phone,
  required DateTime today,
  required String Function(String) quest,
}) {
  final key = dateKey(today);
  final there = _routinesIn(cloud);
  final here = [
    for (final routine in _routinesIn(phone))
      Routine(
        start: routine.start,
        days: {
          for (final MapEntry(key: day, value: ids) in routine.days.entries)
            day: {...ids.map(quest)}.toList(),
        },
      ),
  ]..sort((a, b) => a.start.compareTo(b.start));
  if (here.isEmpty) return const {};
  Fields fields(List<String> Function(int day) on) => {
    'days': {for (var day = 1; day <= 7; day++) '$day': on(day)},
  };
  if (there.isEmpty) {
    return {
      for (final routine in here)
        'routines/${routine.start}': fields(routine.on),
    };
  }

  final since = here.first.start;
  final usedThere = cloud.entries.any(
    (doc) =>
        doc.key.startsWith('routineDays/') &&
        doc.key.split('/').last.compareTo(since) >= 0 &&
        _map(doc.value['done']).containsValue(true),
  );
  final (cloudPlan, phonePlan) = (
    routineOn(there, today),
    routineOn(here, today),
  );
  return {
    if (!usedThere)
      for (final routine in here)
        if (routine.start.compareTo(key) < 0)
          'routines/${routine.start}': fields(routine.on),
    'routines/$key': fields(
      (day) => {...cloudPlan.on(day), ...phonePlan.on(day)}.toList(),
    ),
  };
}

List<Routine> _routinesIn(Map<String, Fields> docs) => [
  for (final MapEntry(key: path, value: fields) in docs.entries)
    if (path.split('/') case ['routines', final start])
      Routine.fromDoc(Doc(start, fields)),
];

/// For each of the phone's records in [collection] that the cloud has under
/// another id, that id.
Map<String, String> _sameIds(
  Map<String, Fields> cloud,
  Map<String, Fields> phone,
  String collection,
  Object Function(Doc) nameOf,
) {
  Iterable<Doc> inside(Map<String, Fields> docs) sync* {
    for (final MapEntry(key: path, value: fields) in docs.entries) {
      final parts = path.split('/');
      if (parts.length == 2 && parts.first == collection) {
        yield Doc(parts.last, fields);
      }
    }
  }

  final ids = <Object, String>{};
  for (final doc in inside(cloud)) {
    ids.putIfAbsent(nameOf(doc), () => doc.id);
  }
  return {
    for (final doc in inside(phone))
      if (!cloud.containsKey('$collection/${doc.id}'))
        doc.id: ?ids[nameOf(doc)],
  };
}

Object _questName(Doc doc) => Activity.fromDoc(doc).name.trim().toLowerCase();

Object _logName(Doc doc) {
  final log = Log.fromDoc(doc);
  return (log.title.trim().toLowerCase(), log.year);
}

/// [fields] without the empty ones that [there] has something for.
Fields _filled(Fields fields, Fields? there) => {
  for (final MapEntry(:key, :value) in fields.entries)
    if (!(value == null || value == '') || there?[key] == null) key: value,
};

/// A quest ticked in either place is done.
Fields _ticks(Fields fields, Fields? there, String Function(String) quest) {
  final before = _map(there?['done']);
  final done = <String, Object?>{};
  for (final MapEntry(key: id, value: isDone) in _map(fields['done']).entries) {
    final to = quest(id);
    done[to] = isDone == true || done[to] == true || before[to] == true;
  }
  return {'done': done};
}

Fields _withQuest(Fields fields, String Function(String) quest) => {
  ...fields,
  if (fields['activityId'] case final String id) 'activityId': quest(id),
};

Fields _map(Object? value) =>
    (value as Map? ?? const {}).cast<String, Object?>();
