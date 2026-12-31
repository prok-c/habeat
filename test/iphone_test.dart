import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:habeat/core/dates.dart';
import 'package:habeat/core/iphone_notices.dart';
import 'package:habeat/focus/focus_models.dart';
import 'package:habeat/focus/iphone_alerts.dart';
import 'package:habeat/reminders/iphone_reminders.dart';
import 'package:habeat/reminders/reminder_plan.dart';

/// The iPhone's end of the notifications package.
class _FakeIphone {
  _FakeIphone() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_channel, _answer);
  }

  static const _channel = MethodChannel(
    'dexterous.com/flutter/local_notifications',
  );

  final pending = <int, Map<Object?, Object?>>{};

  /// How the app was opened.
  Map<String, Object?>? launch;

  Future<Object?> _answer(MethodCall call) async {
    switch (call.method) {
      case 'initialize':
        return true;
      case 'getNotificationAppLaunchDetails':
        return {
          'notificationLaunchedApp': launch != null,
          'notificationResponse': launch,
        };
      case 'zonedSchedule':
        final notice = call.arguments as Map<Object?, Object?>;
        pending[notice['id']! as int] = notice;
      case 'cancel':
        pending.remove(call.arguments);
      case 'pendingNotificationRequests' || 'getActiveNotifications':
        return [
          for (final notice in pending.values)
            {
              for (final key in ['id', 'title', 'body', 'payload'])
                key: notice[key],
            },
        ];
    }
    return null;
  }

  static Map<String, Object?> _tap(Object? payload, {String? action}) => {
    'notificationId': 100,
    'payload': payload,
    'actionId': action,
    'notificationResponseType': action == null ? 0 : 1,
  };

  Future<void> tap(Object? payload, {String? action}) =>
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .handlePlatformMessage(
            _channel.name,
            const StandardMethodCodec().encodeMethodCall(
              MethodCall(
                'didReceiveNotificationResponse',
                _tap(payload, action: action),
              ),
            ),
            (_) {},
          );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late _FakeIphone iphone;
  late IphoneNotices notices;
  final today = dateOnly(DateTime.now());

  setUp(() {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    IOSFlutterLocalNotificationsPlugin.registerWith();
    iphone = _FakeIphone();
    notices = IphoneNotices();
  });
  tearDown(() => debugDefaultTargetPlatformOverride = null);

  ReminderCard card(int daysAhead, {CardButton? button, String? detail}) =>
      ReminderCard(
        kind: null,
        day: addDays(today, daysAhead),
        minute: 540,
        color: CardColor.teal,
        title: 'Day $daysAhead',
        line: 'Line',
        detail: detail,
        button: button,
        place: 'camp',
      );

  test('reminders leave out what has passed, and room for the timer', () async {
    final reminders = IphoneReminders(notices);
    await IphoneAlerts(notices).follow(
      FocusRun(startedAt: DateTime.now(), lengths: const FocusLengths()),
    );
    await reminders.follow([
      for (var day = 80; day >= -1; day--)
        if (day != 0) card(day, detail: 'More'),
    ]);
    expect(iphone.pending, hasLength(62));
    final titles = [
      for (final notice in iphone.pending.values)
        if ((notice['id']! as int) >= 100) notice['title'],
    ];
    expect((titles.first, titles.last), ('Day 1', 'Day 60'));
    expect(iphone.pending[100]!['body'], 'Line\nMore');

    await reminders.follow([card(3)]);
    expect(iphone.pending.keys, unorderedEquals([1, 2, 100]));
  });

  test('a paused timer rings no more', () async {
    final alerts = IphoneAlerts(notices);
    final run = FocusRun(
      startedAt: DateTime.now(),
      lengths: const FocusLengths(),
    );
    await alerts.follow(run);
    expect(
      [
        for (final notice in iphone.pending.values)
          ((notice['platformSpecifics']! as Map)['sound'], notice['title']),
      ],
      [('focus_done.caf', 'Focus done'), ('break_over.caf', 'Break over')],
    );
    await alerts.follow(run.pause(DateTime.now()));
    expect(iphone.pending, isEmpty);
  });

  test('Mark done ticks off, and a tap leads to a place', () async {
    final reminders = IphoneReminders(notices);
    await reminders.follow([
      card(1, button: const DoneButton('Mark done', 'gym')),
      card(2, button: const DoneButton.task('Mark done', 'call')),
      card(3, button: const OpenButton('See quests', 'today')),
    ]);
    final [gym, call, plain] = [...iphone.pending.values];
    String? category(Map<Object?, Object?> notice) =>
        (notice['platformSpecifics']! as Map)['categoryIdentifier'] as String?;
    expect([gym, call, plain].map(category), ['done', 'done', null]);

    var changes = 0;
    reminders.tapped.listen((_) => changes++);
    await iphone.tap(gym['payload'], action: 'done');
    await iphone.tap(call['payload'], action: 'done');
    await pumpEventQueue();
    expect(changes, 2);
    expect(await notices.takePlace(), isNull);
    expect(await reminders.takeTaps(), [
      (day: addDays(today, 1), activityId: 'gym', taskId: null),
      (day: addDays(today, 2), activityId: null, taskId: 'call'),
    ]);
    expect(await reminders.takeTaps(), isEmpty);

    await iphone.tap(gym['payload']);
    expect(await notices.takePlace(), 'camp');
    expect(await notices.takePlace(), isNull);
  });

  test('knows which notification opened the app', () async {
    iphone.launch = _FakeIphone._tap(
      jsonEncode({
        'place': 'today',
        'tick': {'day': '2027-01-04', 'activityId': 'gym', 'taskId': null},
      }),
      action: 'done',
    );
    expect(await IphoneReminders(notices).takeTaps(), [
      (day: DateTime(2027, 1, 4), activityId: 'gym', taskId: null),
    ]);
  });
}
