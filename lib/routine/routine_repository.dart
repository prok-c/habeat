import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/dates.dart';
import '../data/doc_store.dart';
import '../data/providers.dart';
import 'routine_models.dart';

class RoutineRepository {
  const RoutineRepository(this._store);

  final DocStore _store;

  Stream<Map<String, Activity>> watchActivities() => _store
      .watch('activities')
      .map((docs) => {for (final doc in docs) doc.id: Activity.fromDoc(doc)});

  Stream<List<Routine>> watchRoutines() => _store
      .watch('routines')
      .map((docs) => docs.map(Routine.fromDoc).toList());

  /// Ids of finished activities, by date key.
  Stream<Map<String, Set<String>>> watchDone() => _store
      .watch('routineDays')
      .map(
        (docs) => {
          for (final doc in docs)
            doc.id: {
              for (final MapEntry(:key, :value)
                  in (doc.fields['done'] as Map? ?? const {}).entries)
                if (value == true) key as String,
            },
        },
      );

  Future<String> createActivity(String name) async {
    final id = newId();
    await _store.merge('activities/$id', {'name': name});
    return id;
  }

  /// Changes one weekday from [today] on. [current] is the plan in force.
  Future<void> setWeekday(
    Routine current,
    DateTime today,
    int weekday,
    List<String> activityIds,
  ) => _setDays(today, (day) => day == weekday ? activityIds : current.on(day));

  /// Adds an activity to some weekdays, from [today] on.
  Future<void> addTo(
    Routine current,
    DateTime today,
    Set<int> weekdays,
    String activityId,
  ) => _setDays(
    today,
    (day) =>
        {...current.on(day), if (weekdays.contains(day)) activityId}.toList(),
  );

  Future<void> _setDays(DateTime today, List<String> Function(int) on) =>
      _store.merge('routines/${dateKey(today)}', {
        'days': {for (var day = 1; day <= 7; day++) '$day': on(day)},
      });

  Future<void> setDone(DateTime day, String activityId, bool done) =>
      _store.merge('routineDays/${dateKey(day)}', {
        'done': {activityId: done},
      });
}

final routineRepositoryProvider = Provider(
  (ref) => RoutineRepository(ref.watch(docStoreProvider)),
);

final activitiesProvider = StreamProvider(
  (ref) => ref.watch(routineRepositoryProvider).watchActivities(),
);

final routinesProvider = StreamProvider(
  (ref) => ref.watch(routineRepositoryProvider).watchRoutines(),
);

final doneProvider = StreamProvider(
  (ref) => ref.watch(routineRepositoryProvider).watchDone(),
);
