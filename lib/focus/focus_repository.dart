import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/dates.dart';
import '../data/doc_store.dart';
import '../data/providers.dart';
import 'focus_models.dart';

class FocusRepository {
  const FocusRepository(this._store, this._now);

  final DocStore _store;
  final DateTime Function() _now;

  Stream<FocusRun?> watchRun() => _store
      .watch('timer')
      .map(
        (docs) => docs.isEmpty ? null : FocusRun.fromFields(docs.single.fields),
      );

  Stream<FocusLengths> watchLengths() => _store.watch('profile').map((docs) {
    final fields = docs.where((doc) => doc.id == 'focus').firstOrNull?.fields;
    const usual = FocusLengths();
    return FocusLengths(
      focus: fields?['focus'] as int? ?? usual.focus,
      rest: fields?['rest'] as int? ?? usual.rest,
    );
  });

  Stream<List<FocusSession>> watchSessions() => _store
      .watch('focusDays')
      .map(
        (docs) => [
          for (final doc in docs)
            for (final session
                in (doc.fields['sessions'] as Map? ?? const {}).values)
              FocusSession(
                date: doc.id,
                minutes: (session as Map)['minutes'] as int,
                activityId: session['activityId'] as String?,
              ),
        ],
      );

  Future<void> setLengths(FocusLengths lengths) =>
      _store.merge('profile/focus', {
        'focus': lengths.focus.clamp(1, maxFocusMinutes),
        'rest': lengths.rest.clamp(1, maxBreakMinutes),
      });

  Future<void> start(FocusLengths lengths, String? activityId) => _saveRun(
    FocusRun(startedAt: _now(), lengths: lengths, activityId: activityId),
  );

  Future<void> pause(FocusRun run) => _saveRun(
    FocusRun(
      startedAt: run.startedAt,
      lengths: run.lengths,
      activityId: run.activityId,
      pausedAt: _now(),
      paused: run.paused,
    ),
  );

  Future<void> resume(FocusRun run) => _saveRun(
    FocusRun(
      startedAt: run.startedAt,
      lengths: run.lengths,
      activityId: run.activityId,
      paused: run.paused + _now().difference(run.pausedAt!),
    ),
  );

  /// Ends the timer early. During the break the session already counts.
  Future<void> stop() => _store.delete(timerPath);

  /// Counts the session once its focus time is up, and clears the timer once
  /// the break is over too. Safe to repeat: a session is filed under its start
  /// time, so it can't count twice.
  Future<void> settle(FocusRun run) async {
    final phase = run.phase(_now());
    if (phase == FocusPhase.focus) return;
    await _store.merge('focusDays/${dateKey(run.startedAt)}', {
      'sessions': {
        '${run.startedAt.millisecondsSinceEpoch}': {
          'minutes': run.lengths.focus,
          'activityId': run.activityId,
        },
      },
    });
    if (phase == FocusPhase.over) await stop();
  }

  Future<void> _saveRun(FocusRun run) =>
      _store.merge(timerPath, run.toFields());
}

/// The current time. Tests set their own.
final nowProvider = Provider<DateTime Function()>((ref) => DateTime.now);

final focusRepositoryProvider = Provider(
  (ref) => FocusRepository(ref.watch(docStoreProvider), ref.watch(nowProvider)),
);

final focusRunProvider = StreamProvider(
  (ref) => ref.watch(focusRepositoryProvider).watchRun(),
);

final focusLengthsProvider = StreamProvider(
  (ref) => ref.watch(focusRepositoryProvider).watchLengths(),
);

final focusSessionsProvider = StreamProvider(
  (ref) => ref.watch(focusRepositoryProvider).watchSessions(),
);
