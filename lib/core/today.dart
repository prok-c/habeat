import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'dates.dart';

/// Today's date. It moves on at midnight and when the app is reopened.
final todayProvider = Provider<DateTime>((ref) {
  final now = DateTime.now();
  final today = dateOnly(now);
  final timer = Timer(
    addDays(today, 1).difference(now) + const Duration(seconds: 1),
    ref.invalidateSelf,
  );
  final lifecycle = AppLifecycleListener(onResume: ref.invalidateSelf);
  ref.onDispose(() {
    timer.cancel();
    lifecycle.dispose();
  });
  return today;
});
