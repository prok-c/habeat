import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'focus_alerts.dart';
import 'focus_models.dart';
import 'focus_repository.dart';

/// Keeps the timer going whatever screen is open: counts a session when its
/// time is up, catches up when the app is reopened, and sets the alerts.
final focusKeeperProvider = Provider<void>((ref) {
  final run = ref.watch(focusRunProvider);
  if (!run.hasValue) return;
  final now = ref.watch(nowProvider);
  final repository = ref.watch(focusRepositoryProvider);
  final alerts = ref.watch(focusAlertsProvider);
  final current = run.value;

  final upcoming = [
    if (current != null && current.pausedAt == null) ...[
      FocusAlert(
        FocusAlertKind.focusDone,
        current.focusEndsAt,
        'Focus done',
        'Take a ${current.lengths.rest}-minute break.',
      ),
      FocusAlert(
        FocusAlertKind.breakOver,
        current.restEndsAt,
        'Break over',
        'Ready for the next session?',
      ),
    ],
  ].where((alert) => alert.at.isAfter(now())).toList();
  alerts.schedule(upcoming).catchError((Object error) {
    // The timer itself still works without them.
    debugPrint('Focus alerts failed: $error');
  });
  if (current == null || current.pausedAt != null) return;

  Timer? next;
  Future<void> settle() async {
    next?.cancel();
    await repository.settle(current);
    if (!ref.mounted || current.phase(now()) == FocusPhase.over) return;
    next = Timer(current.left(now()), settle);
  }

  final lifecycle = AppLifecycleListener(onResume: settle);
  ref.onDispose(() {
    next?.cancel();
    lifecycle.dispose();
  });
  settle();
});
