import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/json_file.dart';

enum ReminderKind {
  /// Which quests there are today.
  morning(8 * 60),

  /// Which of them are left.
  evening(20 * 60),

  /// To give the day a score.
  score(21 * 60 + 30);

  const ReminderKind(this.usualMinute);

  /// Minutes after midnight.
  final int usualMinute;
}

@immutable
class ReminderTime {
  const ReminderTime({required this.isOn, required this.minute});

  /// Anything missing or odd in [json] is as usual for [kind].
  factory ReminderTime.fromJson(Object? json, ReminderKind kind) {
    final (isOn, minute) = json is Map
        ? (json['on'], json['minute'])
        : (null, null);
    return ReminderTime(
      // Off until asked for.
      isOn: isOn == true,
      minute: minute is int && minute >= 0 && minute < 24 * 60
          ? minute
          : kind.usualMinute,
    );
  }

  final bool isOn;

  /// Minutes after midnight. Kept while it is off.
  final int minute;

  Map<String, Object> toJson() => {'on': isOn, 'minute': minute};
}

typedef ReminderSettings = Map<ReminderKind, ReminderTime>;

ReminderSettings reminderSettingsFrom(Object? json) => {
  for (final kind in ReminderKind.values)
    kind: ReminderTime.fromJson(json is Map ? json[kind.name] : null, kind),
};

class ReminderSettingsNotifier extends Notifier<ReminderSettings> {
  @override
  ReminderSettings build() =>
      reminderSettingsFrom(ref.watch(reminderFileProvider).content);

  void set(ReminderKind kind, {bool? isOn, int? minute}) {
    final before = state[kind]!;
    state = {
      ...state,
      kind: ReminderTime(
        isOn: isOn ?? before.isOn,
        minute: minute ?? before.minute,
      ),
    };
    ref.read(reminderFileProvider).save({
      for (final MapEntry(:key, :value) in state.entries)
        key.name: value.toJson(),
    });
  }
}

final reminderFileProvider = Provider((ref) => JsonFile.none());

final reminderSettingsProvider =
    NotifierProvider<ReminderSettingsNotifier, ReminderSettings>(
      ReminderSettingsNotifier.new,
    );
