import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The light at the campsite. The scene's background is named after it.
enum CampTime {
  dawn(5, Color(0xFF3F3A6E)),
  day(8, Color(0xFF24578C)),
  dusk(17, Color(0xFF2A2140)),
  night(20, Color(0xFF12122B));

  const CampTime(this.from, this.sky);

  /// The hour it starts.
  final int from;

  /// The top of the sky, which goes on under the status bar.
  final Color sky;

  bool get isDark => this == dusk || this == night;

  static CampTime at(DateTime now) =>
      values.lastWhere((time) => now.hour >= time.from, orElse: () => night);
}

/// Follows the phone's clock, and looks again when the app is reopened.
final campTimeProvider = Provider<CampTime>((ref) {
  final now = DateTime.now();
  final timer = Timer(
    DateTime(now.year, now.month, now.day, now.hour + 1).difference(now) +
        const Duration(seconds: 1),
    ref.invalidateSelf,
  );
  final lifecycle = AppLifecycleListener(onResume: ref.invalidateSelf);
  ref.onDispose(() {
    timer.cancel();
    lifecycle.dispose();
  });
  return CampTime.at(now);
});
