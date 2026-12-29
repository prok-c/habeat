import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:timezone/timezone.dart';

/// Tells the person when time is up, even with the app closed.
abstract interface class FocusAlerts {
  /// Asks to send notifications if needed. False when that isn't allowed.
  Future<bool> allow();

  /// Replaces every alert that is still to come.
  Future<void> schedule(List<FocusAlert> alerts);
}

class FocusAlert {
  const FocusAlert(this.at, this.title, this.body);

  final DateTime at;
  final String title;
  final String body;
}

class NotificationAlerts implements FocusAlerts {
  final _plugin = FlutterLocalNotificationsPlugin();
  late final Future<void> _ready = _plugin.initialize(
    settings: const InitializationSettings(
      android: AndroidInitializationSettings('ic_stat_fire'),
      iOS: DarwinInitializationSettings(
        requestAlertPermission: false,
        requestBadgePermission: false,
        requestSoundPermission: false,
      ),
    ),
  );

  /// The most alerts one timer has: focus over, and break over.
  static const _ids = [1, 2];

  static const _details = NotificationDetails(
    android: AndroidNotificationDetails(
      'focus',
      'Focus timer',
      channelDescription: 'When a focus session or a break is over',
      importance: Importance.high,
      priority: Priority.high,
      category: AndroidNotificationCategory.alarm,
    ),
    iOS: DarwinNotificationDetails(),
  );

  @override
  Future<bool> allow() async {
    await _ready;
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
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
        // Exact alarms can be switched off on some phones. Late beats never.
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
        notificationDetails: _details,
        androidScheduleMode: mode,
      );
}

final focusAlertsProvider = Provider<FocusAlerts>(
  (ref) => throw UnimplementedError('focusAlertsProvider must be overridden'),
);
