import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../camp/visitors/all_visitors.dart';
import '../core/dates.dart';
import '../core/today.dart';
import '../data/trial.dart';
import '../game/progress_provider.dart';
import '../logs/log_repository.dart';
import '../routine/routine_models.dart';
import '../routine/routine_repository.dart';
import '../tasks/task_repository.dart';
import 'reminder_phone.dart';
import 'reminder_plan.dart';
import 'reminder_settings.dart';

/// Whether this year's Mood log has a score for today. Null while loading.
final _isTodayScoredProvider = Provider<bool?>((ref) {
  final today = ref.watch(todayProvider);
  final logs = ref.watch(logsProvider).value;
  if (logs == null) return null;
  final days = [
    for (final log in logs)
      if (log.isMood && log.year == today.year)
        ref.watch(daysProvider(log.id)).value,
  ];
  if (days.contains(null)) return null;
  return days.any((entries) => entries![dateKey(today)]?.score != null);
});

/// The cards to come. Null while the records load.
final reminderPlanProvider = Provider<List<ReminderCard>?>((ref) {
  final settings = ref.watch(reminderSettingsProvider);
  final routines = ref.watch(routinesProvider).value;
  final activities = ref.watch(activitiesProvider).value;
  final done = ref.watch(doneProvider).value;
  final tasks = ref.watch(tasksProvider).value;
  final progress = ref.watch(progressProvider);
  final isTodayScored = ref.watch(_isTodayScoredProvider);
  final newVisitors = ref.watch(newVisitorsProvider);
  final today = ref.watch(todayProvider);
  if (routines == null ||
      activities == null ||
      done == null ||
      tasks == null ||
      progress == null ||
      isTodayScored == null) {
    return null;
  }
  return planReminders(
    today: today,
    settings: settings,
    routines: routines,
    activities: activities,
    doneToday: done[dateKey(today)] ?? const {},
    isTodayScored: isTodayScored,
    tasks: tasks,
    streaks: {
      for (final MapEntry(key: id, value: streak) in progress.habits.entries)
        id: streak.current,
    },
    newcomer: [
      for (final visitor in allVisitors)
        if (newVisitors.contains(visitor.name))
          (name: visitor.name, art: visitor.resting(0, isDark: true)),
    ].firstOrNull,
  );
});

/// Why a reminder that is on has nothing to send today, for each such kind.
final quietTodayProvider = Provider<Map<ReminderKind, String>>((ref) {
  final plan = ref.watch(reminderPlanProvider);
  if (plan == null) return const {};
  final today = ref.watch(todayProvider);
  final settings = ref.watch(reminderSettingsProvider);
  final activities = ref.watch(activitiesProvider).value ?? const {};
  final routines = ref.watch(routinesProvider).value ?? const [];
  final isAnyPlanned = routineOn(
    routines,
    today,
  ).on(today.weekday).any(activities.containsKey);
  return {
    for (final kind in ReminderKind.values)
      if (settings[kind]!.isOn &&
          !plan.any((card) => card.kind == kind && card.day == today))
        kind: switch (kind) {
          ReminderKind.score => 'Today already has a score',
          _ when isAnyPlanned => "Today's quests are all done",
          _ => 'No quests planned for today',
        },
  };
});

/// Keeps the phone's reminders in line with the records and the settings, and
/// files the quests ticked off on them.
final reminderKeeperProvider = Provider<void>((ref) {
  final phone = ref.watch(reminderPhoneProvider);
  // Reminders are about the person's own records, not about test data.
  if (phone == null || ref.watch(trialProvider) != null) return;
  final repository = ref.watch(routineRepositoryProvider);
  final tasks = ref.watch(taskRepositoryProvider);
  final taskIds = {...?ref.watch(tasksProvider).value?.map((task) => task.id)};

  Future<void> file() async {
    for (final tap in await phone.takeTaps()) {
      if (tap.activityId case final id?) {
        await repository.setDone(tap.day, id, true);
      }
      // It may have been deleted on another phone.
      if (tap.taskId case final id? when taskIds.contains(id)) {
        await tasks.setDoneOn(id, tap.day);
      }
    }
  }

  final plan = ref.watch(reminderPlanProvider);
  if (plan == null) return;

  Future<void> catchUp() async {
    try {
      // A quest that was ticked off changes the records, and so the plan.
      await file();
      if (!ref.mounted) return;
      await phone.follow(plan);
    } on Exception catch (error) {
      debugPrint('Reminders failed: $error');
    }
  }

  final taps = phone.tapped.listen((_) => catchUp());
  // Also when alarms on time have just been allowed.
  final lifecycle = AppLifecycleListener(onResume: catchUp);
  ref.onDispose(() {
    taps.cancel();
    lifecycle.dispose();
  });
  catchUp();
});
