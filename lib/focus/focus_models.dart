import '../data/doc_store.dart';

const timerPath = 'timer/current';

const maxFocusMinutes = 180;
const maxBreakMinutes = 60;

/// 2 XP for every 25 minutes of focus, rounded down. Going by minutes keeps
/// many tiny sessions from beating one long one.
int xpForFocus(int minutes) => minutes * 2 ~/ 25;

class FocusLengths {
  const FocusLengths({this.focus = 25, this.rest = 5});

  /// Minutes.
  final int focus;
  final int rest;
}

/// A finished stretch of focus.
class FocusSession {
  const FocusSession({
    required this.date,
    required this.minutes,
    this.activityId,
  });

  /// Date key of the day it started on.
  final String date;
  final int minutes;
  final String? activityId;

  int get xp => xpForFocus(minutes);
}

enum FocusPhase { focus, rest, over }

/// A running timer. It holds times rather than a countdown, so it stays right
/// while the phone sleeps or the app is closed.
class FocusRun {
  const FocusRun({
    required this.startedAt,
    required this.lengths,
    this.activityId,
    this.pausedAt,
    this.paused = Duration.zero,
  });

  FocusRun.fromFields(Fields fields)
    : startedAt = _time(fields['startedAt'])!,
      lengths = FocusLengths(
        focus: fields['focus']! as int,
        rest: fields['rest']! as int,
      ),
      activityId = fields['activityId'] as String?,
      pausedAt = _time(fields['pausedAt']),
      paused = Duration(milliseconds: fields['paused']! as int);

  final DateTime startedAt;
  final FocusLengths lengths;
  final String? activityId;

  /// When it was paused, or null while it runs.
  final DateTime? pausedAt;

  /// How long earlier pauses took together.
  final Duration paused;

  Duration get _focus => Duration(minutes: lengths.focus);
  Duration get _total => Duration(minutes: lengths.focus + lengths.rest);

  /// When focus ends and when the break ends, if it isn't paused again.
  DateTime get focusEndsAt => startedAt.add(paused + _focus);
  DateTime get restEndsAt => startedAt.add(paused + _total);

  Duration _elapsed(DateTime now) {
    final elapsed = (pausedAt ?? now).difference(startedAt) - paused;
    return elapsed.isNegative ? Duration.zero : elapsed;
  }

  FocusPhase phase(DateTime now) => switch (_elapsed(now)) {
    final elapsed when elapsed < _focus => FocusPhase.focus,
    final elapsed when elapsed < _total => FocusPhase.rest,
    _ => FocusPhase.over,
  };

  /// Time left in the current phase.
  Duration left(DateTime now) => switch (phase(now)) {
    FocusPhase.focus => _focus - _elapsed(now),
    FocusPhase.rest => _total - _elapsed(now),
    FocusPhase.over => Duration.zero,
  };

  FocusRun pause(DateTime now) => FocusRun(
    startedAt: startedAt,
    lengths: lengths,
    activityId: activityId,
    pausedAt: now,
    paused: paused,
  );

  FocusRun resume(DateTime now) => FocusRun(
    startedAt: startedAt,
    lengths: lengths,
    activityId: activityId,
    paused: paused + now.difference(pausedAt!),
  );

  Fields toFields() => {
    'startedAt': startedAt.millisecondsSinceEpoch,
    'focus': lengths.focus,
    'rest': lengths.rest,
    'activityId': activityId,
    'pausedAt': pausedAt?.millisecondsSinceEpoch,
    'paused': paused.inMilliseconds,
  };
}

/// A button that was used on one of the timer's notifications, maybe a while ago
/// with the app closed.
class FocusTap {
  const FocusTap({required this.action, required this.at, required this.run});

  FocusTap.fromFields(Fields fields)
    : action = fields['action']! as String,
      at = _time(fields['at'])!,
      run = FocusRun.fromFields(fields);

  /// As `TimerNotice.kt` calls it.
  final String action;
  final DateTime at;

  /// The timer the button belonged to, or the new one for `start`.
  final FocusRun run;
}

DateTime? _time(Object? milliseconds) => milliseconds == null
    ? null
    : DateTime.fromMillisecondsSinceEpoch(milliseconds as int);
