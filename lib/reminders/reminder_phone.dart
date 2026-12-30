import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/dates.dart';
import '../core/phone.dart';
import 'reminder_plan.dart';

/// A quest ticked off on a card, maybe a while ago with the app closed.
typedef QuestTap = ({DateTime day, String activityId});

/// The part of the phone that shows the cards at their time.
abstract interface class ReminderPhone {
  /// Replaces every card that is shown or still to come.
  Future<void> follow(List<ReminderCard> cards);

  /// The quests ticked off on cards since the last call.
  Future<List<QuestTap>> takeTaps();

  /// Fires when there may be new ones while the app is open.
  Stream<void> get tapped;
}

class AndroidReminders implements ReminderPhone {
  AndroidReminders(this._phone);

  final Phone _phone;
  Future<void> _last = Future.value();

  /// One at a time, so an older plan can't replace a newer one.
  @override
  Future<void> follow(List<ReminderCard> cards) =>
      _last = _last.catchError((_) {}).then((_) async {
        await _phone.call<void>(
          'followReminders',
          jsonEncode([for (final card in cards) await _toJson(card)]),
        );
      });

  /// `Reminder.kt` reads it.
  static Future<Map<String, Object?>> _toJson(ReminderCard card) async => {
    'kind': card.kind.name,
    'day': dateKey(card.day),
    'minute': card.minute,
    'color': card.color.name,
    'title': card.title,
    'line': card.line,
    'detail': ?card.detail,
    'sprite': ?card.sprite,
    if (card.art case final art?) 'art': base64Encode(await art.toPng()),
    ...switch (card.button) {
      OpenButton(:final label, :final place) => {
        'button': label,
        'opens': place,
      },
      DoneButton(:final label, :final activityId) => {
        'button': label,
        'ticks': activityId,
      },
      null => const {},
    },
    'canWait': card.canWait,
    'place': card.place,
  };

  @override
  Future<List<QuestTap>> takeTaps() async => [
    for (final tap
        in await _phone.call<List<Object?>>('takeQuestTaps') ?? const [])
      if (tap case {'day': final String day, 'activityId': final String id})
        (day: DateTime.parse(day), activityId: id),
  ];

  @override
  Stream<void> get tapped => _phone.tapped;
}

/// Null where cards can't be shown, as on iPhone and in tests.
final reminderPhoneProvider = Provider<ReminderPhone?>((ref) => null);
