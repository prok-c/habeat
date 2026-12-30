import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../routine/routine_repository.dart';
import 'focus_alerts.dart';
import 'focus_models.dart';
import 'focus_repository.dart';

/// Keeps the timer going whatever screen is open: counts a session when its
/// time is up, catches up when the app is reopened, and passes the timer on to
/// the notifications and back.
final focusKeeperProvider = Provider<void>((ref) {
  final run = ref.watch(focusRunProvider);
  if (!run.hasValue) return;
  final now = ref.watch(nowProvider);
  final repository = ref.watch(focusRepositoryProvider);
  final alerts = ref.watch(focusAlertsProvider);
  final current = run.value;
  final quest = ref.watch(
    activitiesProvider.select((all) => all.value?[current?.activityId]?.name),
  );

  Timer? next;
  Future<void> settle() async {
    next?.cancel();
    if (current == null || current.pausedAt != null) return;
    await repository.settle(current);
    if (!ref.mounted || current.phase(now()) == FocusPhase.over) return;
    next = Timer(current.left(now()), settle);
  }

  // Buttons used on a notification come first: the timer in the records may
  // still run while the person has paused it there.
  Future<void> catchUp() async {
    try {
      final taps = await alerts.takeTaps();
      final filed = await repository.file(taps, current);
      // A changed timer comes back here through the records.
      if (!ref.mounted || !identical(filed, current)) return;
      await alerts.follow(current, quest: quest);
    } on Exception catch (error) {
      // The timer itself still works without them.
      debugPrint('Focus alerts failed: $error');
    }
    if (ref.mounted) await settle();
  }

  final lifecycle = AppLifecycleListener(onResume: settle);
  final taps = alerts.tapped.listen((_) => catchUp());
  ref.onDispose(() {
    next?.cancel();
    lifecycle.dispose();
    taps.cancel();
  });
  catchUp();
});
