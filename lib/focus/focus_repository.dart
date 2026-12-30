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

  Future<void> pause(FocusRun run) => _saveRun(run.pause(_now()));

  Future<void> resume(FocusRun run) => _saveRun(run.resume(_now()));

  /// Does what the buttons on the notifications already did there, as of the
  /// moments they were used. [current] is the timer in the records. Returns the
  /// one that is in them now.
  Future<FocusRun?> file(List<FocusTap> taps, FocusRun? current) async {
    var run = current;
    for (final tap in taps) {
      final isSame = run?.startedAt.isAtSameMomentAs(tap.run.startedAt);
      switch (tap.action) {
        // Another phone may have started one since.
        case 'start' when run == null || run.phase(tap.at) == FocusPhase.over:
          if (run != null) await _count(run);
          run = tap.run;
        case 'pause' when isSame == true && run!.pausedAt == null:
          run = run.pause(tap.at);
        case 'resume' when isSame == true && run!.pausedAt != null:
          run = run.resume(tap.at);
        case 'skipBreak'
            when isSame == true && run!.phase(tap.at) != FocusPhase.focus:
          await _count(run);
          run = null;
      }
    }
    // Only the outcome, as a timer in between would look long over.
    if (!identical(run, current)) {
      await (run == null ? stop() : _saveRun(run));
    }
    return run;
  }

  /// Ends the timer early. During the break the session already counts.
  Future<void> stop() => _store.delete(timerPath);

  /// Counts the session once its focus time is up, and clears the timer once
  /// the break is over too. Safe to repeat: a session is filed under its start
  /// time, so it can't count twice.
  Future<void> settle(FocusRun run) async {
    final phase = run.phase(_now());
    if (phase == FocusPhase.focus) return;
    await _count(run);
    if (phase == FocusPhase.over) await stop();
  }

  Future<void> _count(FocusRun run) =>
      _store.merge('focusDays/${dateKey(run.startedAt)}', {
        'sessions': {
          '${run.startedAt.millisecondsSinceEpoch}': {
            'minutes': run.lengths.focus,
            'activityId': run.activityId,
          },
        },
      });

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
