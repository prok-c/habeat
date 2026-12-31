import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/phone.dart';
import 'focus_models.dart';

/// Shows the timer outside the app, and tells the person when time is up, even
/// with the app closed.
abstract interface class FocusAlerts {
  /// Asks to send notifications if needed. False when that isn't allowed.
  Future<bool> allow();

  /// Whether Android lets the alerts ring at the exact moment. Otherwise it may
  /// hold them back for a while to save battery.
  Future<bool> areOnTime();

  /// Opens the phone's setting for that, and waits until the person is back.
  Future<void> askToBeOnTime();

  /// Replaces what is shown and still to ring by [run], which is for [quest].
  Future<void> follow(FocusRun? run, {String? quest});

  /// The buttons used on the notifications since the last call.
  Future<List<FocusTap>> takeTaps();

  /// Fires when there are new ones while the app is open.
  Stream<void> get tapped;
}

/// The two alerts, each with a sound of its own.
///
/// Android fixes a channel's sound when the channel is made. To change one, give
/// the channel a new id and delete the old one in [AndroidAlerts].
enum FocusAlertKind {
  focusDone('focus_done', 'Focus over', 'When a focus session is over'),
  breakOver('break_over', 'Break over', 'When a break is over');

  const FocusAlertKind(this.id, this.label, this.description);

  /// Names the channel, and the sound in `android/app/src/main/res/raw` and
  /// `ios/Runner`.
  final String id;

  /// What the phone's settings call it.
  final String label;
  final String description;
}

class FocusAlert {
  const FocusAlert(this.kind, this.at, this.title, this.body);

  final FocusAlertKind kind;
  final DateTime at;
  final String title;
  final String body;

  /// The alerts of [run] that are still to come.
  static List<FocusAlert> of(FocusRun? run, DateTime now) => [
    if (run != null && run.pausedAt == null) ...[
      FocusAlert(
        FocusAlertKind.focusDone,
        run.focusEndsAt,
        'Focus done',
        'Take a ${run.lengths.rest}-minute break.',
      ),
      FocusAlert(
        FocusAlertKind.breakOver,
        run.restEndsAt,
        'Break over',
        'Ready for the next session?',
      ),
    ],
  ].where((alert) => alert.at.isAfter(now)).toList();
}

/// The [Phone] draws the notifications and rings by itself, so this only asks
/// for the permissions.
class AndroidAlerts implements FocusAlerts {
  AndroidAlerts(this._phone);

  final Phone _phone;
  final _plugin = FlutterLocalNotificationsPlugin();
  late final Future<void> _ready = _start();

  Future<void> _start() async {
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('ic_stat_fire'),
      ),
    );
    // From before the alerts had their own sounds.
    await _android?.deleteNotificationChannel(channelId: 'focus');
    // From before the phone rang by itself: an update may come mid-session.
    for (final id in const [1, 2]) {
      await _plugin.cancel(id: id);
    }
  }

  AndroidFlutterLocalNotificationsPlugin? get _android => _plugin
      .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >();

  @override
  Future<bool> areOnTime() async {
    await _ready;
    return await _android?.canScheduleExactNotifications() ?? true;
  }

  @override
  Future<void> askToBeOnTime() async {
    await _ready;
    await _android?.requestExactAlarmsPermission();
  }

  @override
  Future<bool> allow() async {
    await _ready;
    return await _android?.requestNotificationsPermission() ?? false;
  }

  Future<void> _last = Future.value();

  /// One at a time, so an older timer can't replace a newer one.
  @override
  Future<void> follow(FocusRun? run, {String? quest}) =>
      _last = _last.catchError((_) {}).then((_) async {
        await _ready;
        await _phone.call<void>(
          'followTimer',
          run == null ? null : {...run.toFields(), 'quest': quest},
        );
      });

  @override
  Future<List<FocusTap>> takeTaps() async => [
    for (final tap in await _phone.call<List<Object?>>('takeTaps') ?? const [])
      FocusTap.fromFields((tap! as Map).cast()),
  ];

  @override
  Stream<void> get tapped => _phone.tapped;
}

final focusAlertsProvider = Provider<FocusAlerts>(
  (ref) => throw UnimplementedError('focusAlertsProvider must be overridden'),
);
