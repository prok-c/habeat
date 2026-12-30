import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/dates.dart';
import '../core/phone.dart';
import '../core/today.dart';
import '../data/trial.dart';
import '../game/progress.dart';
import '../game/progress_provider.dart';
import '../routine/routine_repository.dart';

/// What the streak widget on the home screen shows, today and on the days
/// after. `StreakStore.kt` reads it. Null while the records load.
final streakWidgetProvider = Provider<String?>((ref) {
  final progress = ref.watch(progressProvider);
  final routines = ref.watch(routinesProvider).value;
  if (progress == null || routines == null) return null;
  final today = ref.watch(todayProvider);
  return jsonEncode({
    'from': dateKey(today),
    'days': [
      for (final day in fireAhead(progress, routines, today))
        [day.streak, day.isFed],
    ],
  });
});

/// Keeps the widget in line with the person's own records.
final streakWidgetKeeperProvider = Provider<void>((ref) {
  final phone = ref.watch(phoneProvider);
  if (phone == null || ref.watch(trialProvider) != null) return;
  final content = ref.watch(streakWidgetProvider);
  if (content == null) return;
  phone.call<void>('followStreak', content).catchError((Object error) {
    debugPrint('Streak widget failed: $error');
  });
});
