import 'dart:async';

import '../core/iphone_notices.dart';
import 'focus_alerts.dart';
import 'focus_models.dart';

/// On iPhone the timer has two plain notifications: focus over, and break over.
class IphoneAlerts implements FocusAlerts {
  IphoneAlerts(this._notices);

  final IphoneNotices _notices;

  @override
  Future<bool> allow() => _notices.allow();

  /// iPhones always ring on time.
  @override
  Future<bool> areOnTime() async => true;

  @override
  Future<void> askToBeOnTime() async {}

  Future<void> _last = Future.value();

  /// One at a time, so an older timer can't replace a newer one.
  @override
  Future<void> follow(FocusRun? run, {String? quest}) =>
      _last = _last.catchError((_) {}).then((_) async {
        final ids = {for (final kind in FocusAlertKind.values) _idOf(kind)};
        await _notices.cancelWhere(ids.contains);
        for (final alert in FocusAlert.of(run, DateTime.now())) {
          await _notices.schedule(
            _idOf(alert.kind),
            at: alert.at,
            title: alert.title,
            body: alert.body,
            place: 'focus',
            // In `ios/Runner`.
            sound: '${alert.kind.id}.caf',
          );
        }
      });

  static int _idOf(FocusAlertKind kind) => kind.index + 1;

  /// These notifications have no buttons.
  @override
  Future<List<FocusTap>> takeTaps() async => const [];

  @override
  Stream<void> get tapped => const Stream.empty();
}
