import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:timezone/timezone.dart';

/// Tells the person when time is up, even with the app closed.
abstract interface class FocusAlerts {
  /// Asks to send notifications if needed. False when that isn't allowed.
  Future<bool> allow();

  /// Whether Android lets the alerts ring at the exact moment. Otherwise it may
  /// hold them back for a while to save battery.
  Future<bool> areOnTime();

  /// Opens the phone's setting for that, and waits until the person is back.
  Future<void> askToBeOnTime();

  /// Replaces every alert that is still to come.
  Future<void> schedule(List<FocusAlert> alerts);
}

/// The two alerts, each with a sound of its own.
///
/// Android fixes a channel's sound when the channel is made. To change one, give
/// the channel a new id and delete the old one in [NotificationAlerts].
enum FocusAlertKind {
  focusDone('focus_done', 'Focus over', 'When a focus session is over'),
  breakOver('break_over', 'Break over', 'When a break is over');

  const FocusAlertKind(this.id, this.label, this.description);

  /// Names both the channel and the sound in `android/app/src/main/res/raw`.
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
}

class NotificationAlerts implements FocusAlerts {
  final _plugin = FlutterLocalNotificationsPlugin();
  late final Future<void> _ready = _start();

  Future<void> _start() async {
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('ic_stat_fire'),
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      ),
    );
    // From before the alerts had their own sounds.
    await _android?.deleteNotificationChannel(channelId: 'focus');
  }

  /// The most alerts one timer has: focus over, and break over.
  static const _ids = [1, 2];

  static NotificationDetails _details(FocusAlertKind kind) =>
      NotificationDetails(
        android: AndroidNotificationDetails(
          kind.id,
          kind.label,
          channelDescription: kind.description,
          sound: RawResourceAndroidNotificationSound(kind.id),
          importance: Importance.high,
          priority: Priority.high,
          category: AndroidNotificationCategory.alarm,
        ),
        iOS: const DarwinNotificationDetails(),
      );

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
    final android = _android;
    if (android != null) {
      return await android.requestNotificationsPermission() ?? false;
    }
    final ios = _plugin
        .resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin
        >();
    return await ios?.requestPermissions(alert: true, sound: true) ?? false;
  }

  Future<void> _last = Future.value();

  /// One at a time, so an older timer's alerts can't replace a newer one's.
  @override
  Future<void> schedule(List<FocusAlert> alerts) =>
      _last = _last.catchError((_) {}).then((_) => _replace(alerts));

  Future<void> _replace(List<FocusAlert> alerts) async {
    await _ready;
    for (final (index, id) in _ids.indexed) {
      if (index >= alerts.length) {
        await _plugin.cancel(id: id);
        continue;
      }
      try {
        await _schedule(
          id,
          alerts[index],
          AndroidScheduleMode.exactAllowWhileIdle,
        );
      } on PlatformException {
        // Newer phones need the person's permission. Late beats never.
        await _schedule(
          id,
          alerts[index],
          AndroidScheduleMode.inexactAllowWhileIdle,
        );
      }
    }
  }

  Future<void> _schedule(int id, FocusAlert alert, AndroidScheduleMode mode) =>
      _plugin.zonedSchedule(
        id: id,
        title: alert.title,
        body: alert.body,
        scheduledDate: TZDateTime.from(alert.at, UTC),
        notificationDetails: _details(alert.kind),
        androidScheduleMode: mode,
      );
}

final focusAlertsProvider = Provider<FocusAlerts>(
  (ref) => throw UnimplementedError('focusAlertsProvider must be overridden'),
);
