import 'dart:async';

import '../core/dates.dart';
import '../core/iphone_notices.dart';
import 'reminder_phone.dart';
import 'reminder_plan.dart';

/// Shows the cards as plain notifications, which is all an iPhone offers.
class IphoneReminders implements ReminderPhone {
  IphoneReminders(this._notices);

  final IphoneNotices _notices;

  /// The timer has the ids below.
  static const _firstId = 100;

  /// An iPhone keeps no more than 64, and the timer needs two of them.
  static const _most = 60;

  Future<void> _last = Future.value();

  /// One at a time, so an older plan can't replace a newer one.
  @override
  Future<void> follow(List<ReminderCard> cards) =>
      _last = _last.catchError((_) {}).then((_) async {
        await _notices.cancelWhere((id) => id >= _firstId);
        // A little room, because a time that has passed is refused.
        final soon = DateTime.now().add(const Duration(seconds: 5));
        final toCome = cards.where((card) => card.at.isAfter(soon)).toList()
          ..sort((a, b) => a.at.compareTo(b.at));
        for (final (index, card) in toCome.take(_most).indexed) {
          await _notices.schedule(
            _firstId + index,
            at: card.at,
            title: card.title,
            body: [card.line, ?card.detail].join('\n'),
            place: card.place,
            tick: switch (card.button) {
              DoneButton(:final activityId, :final taskId) => {
                'day': dateKey(card.day),
                'activityId': activityId,
                'taskId': taskId,
              },
              _ => null,
            },
          );
        }
      });

  @override
  Future<List<QuestTap>> takeTaps() async => [
    for (final tick in await _notices.takeTicks())
      (
        day: DateTime.parse(tick['day']! as String),
        activityId: tick['activityId'] as String?,
        taskId: tick['taskId'] as String?,
      ),
  ];

  @override
  Stream<void> get tapped => _notices.tapped;
}
