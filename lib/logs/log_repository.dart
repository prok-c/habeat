import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/dates.dart';
import '../data/doc_store.dart';
import '../data/providers.dart';
import 'log_models.dart';

class LogRepository {
  const LogRepository(this._store);

  final DocStore _store;

  Stream<List<Log>> watchLogs() => _store
      .watch('logs')
      .map(
        (docs) =>
            docs.map(Log.fromDoc).toList()
              ..sort((a, b) => a.position.compareTo(b.position)),
      );

  /// Every logged day of one log, by date key.
  Stream<Map<String, DayEntry>> watchDays(String logId) => _store
      .watch('logs/$logId/days')
      .map((docs) => {for (final doc in docs) doc.id: DayEntry.fromDoc(doc)});

  Future<void> createLog({required String title, required int year}) =>
      _store.merge('logs/${newId()}', {
        'title': title,
        'year': year,
        'position': DateTime.now().millisecondsSinceEpoch,
      });

  Future<void> renameLog(String logId, String title) =>
      _store.merge('logs/$logId', {'title': title});

  /// Deletes a log and its days. The XP its [loggedDays] earned is kept.
  Future<void> deleteLog(String logId, {required int loggedDays}) async {
    final kept = await watchDeletedDays().first;
    await _store.merge('profile/score', {'deletedDays': kept + loggedDays});
    await _store.delete('logs/$logId');
  }

  /// How many logged days were in logs that have since been deleted.
  Stream<int> watchDeletedDays() => _store
      .watch('profile')
      .map(
        (docs) =>
            docs
                    .where((doc) => doc.id == 'score')
                    .firstOrNull
                    ?.fields['deletedDays']
                as int? ??
            0,
      );

  Future<void> setColor(String logId, DateTime day, String color) =>
      _saveDay(logId, day, {'color': color});

  Future<void> setNote(String logId, DateTime day, String note) =>
      _saveDay(logId, day, {'note': note});

  /// Null takes the score away.
  Future<void> setScore(String logId, DateTime day, int? score) =>
      _saveDay(logId, day, {'score': score});

  Future<void> clearDay(String logId, DateTime day) =>
      _store.delete(_dayPath(logId, day));

  Future<void> _saveDay(String logId, DateTime day, Fields fields) =>
      _store.merge(_dayPath(logId, day), {
        ...fields,
        'updatedAt': DateTime.now().toUtc().toIso8601String(),
      });

  String _dayPath(String logId, DateTime day) =>
      'logs/$logId/days/${dateKey(day)}';
}

final logRepositoryProvider = Provider(
  (ref) => LogRepository(ref.watch(docStoreProvider)),
);

final logsProvider = StreamProvider(
  (ref) => ref.watch(logRepositoryProvider).watchLogs(),
);

final deletedDaysProvider = StreamProvider(
  (ref) => ref.watch(logRepositoryProvider).watchDeletedDays(),
);

final daysProvider = StreamProvider.family<Map<String, DayEntry>, String>(
  (ref, logId) => ref.watch(logRepositoryProvider).watchDays(logId),
);
