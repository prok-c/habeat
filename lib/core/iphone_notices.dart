import 'dart:async';
import 'dart:convert';

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart';

import 'phone.dart';

/// Plain notifications on iPhone, which keeps and shows them by itself while the
/// app is closed. Taps on them come back here.
class IphoneNotices implements Places {
  IphoneNotices([FlutterLocalNotificationsPlugin? plugin])
    : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  /// The kind of notification that has a button to tick something off.
  static const _withDone = 'done';

  final FlutterLocalNotificationsPlugin _plugin;
  late final Future<void> _ready = _start();
  final _opened = StreamController<void>.broadcast();
  final _tapped = StreamController<void>.broadcast();
  String? _place;
  var _ticks = <Map<String, Object?>>[];

  Future<void> _start() async {
    await _plugin.initialize(
      settings: InitializationSettings(
        iOS: DarwinInitializationSettings(
          // [allow] asks when there is a reason to.
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
          notificationCategories: [
            DarwinNotificationCategory(
              _withDone,
              actions: [
                DarwinNotificationAction.plain(
                  _withDone,
                  'Mark done',
                  // Opens the app, which is what files it in the records.
                  options: {DarwinNotificationActionOption.foreground},
                ),
              ],
            ),
          ],
        ),
      ),
      onDidReceiveNotificationResponse: _answered,
    );
    final launch = await _plugin.getNotificationAppLaunchDetails();
    if (launch?.notificationResponse case final response?
        when launch!.didNotificationLaunchApp) {
      _answered(response);
    }
  }

  void _answered(NotificationResponse response) {
    final Map<String, Object?> payload;
    try {
      payload = (jsonDecode(response.payload ?? '') as Map).cast();
    } on FormatException {
      return;
    }
    if (payload['tick'] case final Map<Object?, Object?> tick
        when response.actionId == _withDone) {
      _ticks.add(tick.cast());
      _tapped.add(null);
    } else {
      _place = payload['place'] as String?;
      _opened.add(null);
    }
  }

  /// Asks to send notifications if needed. False when that isn't allowed.
  Future<bool> allow() async {
    await _ready;
    final iphone = _plugin
        .resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin
        >();
    return await iphone?.requestPermissions(alert: true, sound: true) ?? false;
  }

  /// A tap on it leads to [place]. With a [tick] it gets a Mark done button,
  /// which hands that to [takeTicks].
  Future<void> schedule(
    int id, {
    required DateTime at,
    required String title,
    required String body,
    required String place,
    String? sound,
    Map<String, Object?>? tick,
  }) async {
    await _ready;
    await _plugin.zonedSchedule(
      id: id,
      title: title,
      body: body,
      scheduledDate: TZDateTime.from(at, UTC),
      notificationDetails: NotificationDetails(
        iOS: DarwinNotificationDetails(
          sound: sound,
          categoryIdentifier: tick == null ? null : _withDone,
        ),
      ),
      payload: jsonEncode({'place': place, 'tick': ?tick}),
      androidScheduleMode: AndroidScheduleMode.inexact,
    );
  }

  /// Takes back every notification, shown or still to come, whose id fits.
  Future<void> cancelWhere(bool Function(int id) test) async {
    await _ready;
    final ids = {
      for (final notice in await _plugin.pendingNotificationRequests())
        notice.id,
      for (final notice in await _plugin.getActiveNotifications()) ?notice.id,
    };
    for (final id in ids.where(test)) {
      await _plugin.cancel(id: id);
    }
  }

  /// What was ticked off since the last call.
  Future<List<Map<String, Object?>>> takeTicks() async {
    await _ready;
    final taken = _ticks;
    _ticks = [];
    return taken;
  }

  /// Fires when there are new ones while the app is open.
  Stream<void> get tapped => _tapped.stream;

  @override
  Stream<void> get opened => _opened.stream;

  @override
  Future<String?> takePlace() async {
    await _ready;
    final place = _place;
    _place = null;
    return place;
  }
}
