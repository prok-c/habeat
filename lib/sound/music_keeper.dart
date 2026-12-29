import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../camp/camp_time.dart';
import 'sound_player.dart';
import 'sound_settings.dart';

/// Plays the song for the time of day while the app is open and music is on.
final musicKeeperProvider = Provider<void>((ref) {
  final player = ref.watch(soundPlayerProvider);
  final music = ref.watch(soundSettingsProvider.select((s) => s.music));
  final isDark = ref.watch(campTimeProvider.select((time) => time.isDark));

  void start() => player.setMusic(
    music.loudness == 0
        ? null
        : isDark
        ? Song.night
        : Song.morning,
    music.loudness,
  );
  final lifecycle = AppLifecycleListener(
    onHide: () => player.setMusic(null, 0),
    onShow: start,
  );
  ref.onDispose(lifecycle.dispose);
  start();
});
