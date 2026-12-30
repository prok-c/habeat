import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../camp/camp_time.dart';
import '../focus/focus_models.dart';
import '../focus/focus_repository.dart';
import 'playing_notice.dart';
import 'sound_player.dart';
import 'sound_settings.dart';

/// Plays the chosen background sound while the app is open. During a focus
/// session it carries on with the screen off, and in the break it is quiet.
final backgroundKeeperProvider = Provider<void>((ref) {
  final player = ref.watch(soundPlayerProvider);
  final notice = ref.watch(playingNoticeProvider);
  final (background, loudness) = ref.watch(
    soundSettingsProvider.select((s) => (s.background, s.backgroundLoudness)),
  );
  final isDark = ref.watch(campTimeProvider.select((time) => time.isDark));
  final now = ref.watch(nowProvider);
  final timer = ref.watch(focusRunProvider);
  // Until this is known, a sound could start in the middle of a break.
  if (timer.isLoading && !timer.hasValue) return;
  final run = timer.value;

  var isOpen = switch (WidgetsBinding.instance.lifecycleState) {
    AppLifecycleState.hidden ||
    AppLifecycleState.paused ||
    AppLifecycleState.detached => false,
    _ => true,
  };
  Timer? focusOver;

  // Called straight from the timer and the phone. Providers wait for the next
  // frame to update, and with the screen off there are none.
  void update() {
    focusOver?.cancel();
    final phase = run?.phase(now());
    final isFocusing = phase == FocusPhase.focus && run!.pausedAt == null;
    if (isFocusing) focusOver = Timer(run.left(now()), update);

    final track = switch (background) {
      _ when loudness == 0 => null,
      _ when !isFocusing && (!isOpen || phase == FocusPhase.rest) => null,
      Background.off => null,
      Background.music => isDark ? Track.night : Track.morning,
      Background.campfire => Track.campfire,
      Background.darkBrown => Track.darkBrown,
      Background.brown => Track.brown,
      Background.lightBrown => Track.lightBrown,
    };
    // The notice comes first and goes last: Android silences an app that plays
    // with the screen off without one.
    if (track != null && isFocusing) {
      notice.show(background.fullName, run.focusEndsAt);
      player.setBackground(track, loudness);
    } else {
      player.setBackground(track, loudness);
      notice.hide();
    }
  }

  final lifecycle = AppLifecycleListener(
    onHide: () {
      isOpen = false;
      update();
    },
    onShow: () {
      isOpen = true;
      update();
    },
  );
  ref.onDispose(() {
    focusOver?.cancel();
    lifecycle.dispose();
  });
  update();
});
