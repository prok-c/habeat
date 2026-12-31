import 'dart:async';
import 'dart:io';

import 'package:audio_session/audio_session.dart'
    show AudioSession, AudioSessionConfiguration;
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio/just_audio.dart' as gapless;

import 'sound_effects.dart';

/// What can play in the background, all from `tool/sounds/make_sounds.py`.
enum Track {
  morning('morning'),
  night('night'),
  campfire('campfire'),
  darkBrown('dark_brown'),
  brown('brown'),
  lightBrown('light_brown');

  const Track(this._file);

  final String _file;

  /// Inside `assets`.
  String get path => 'music/$_file.m4a';
}

/// Makes the actual noise. Loudness goes from 0 to 1.
abstract interface class SoundPlayer {
  void play(SoundEffect effect, double loudness);

  /// Plays [track] over and over, or only changes its loudness if it is already
  /// playing. Null stops it.
  void setBackground(Track? track, double loudness);
}

class SilentPlayer implements SoundPlayer {
  const SilentPlayer();

  @override
  void play(SoundEffect effect, double loudness) {}

  @override
  void setBackground(Track? track, double loudness) {}
}

/// Sound is an extra, so when it fails the app carries on without it.
class PhoneSoundPlayer implements SoundPlayer {
  /// Effects follow the phone's media volume, also when it is on silent, and
  /// leave music from other apps playing.
  static final _effectContext = AudioContext(
    android: const AudioContextAndroid(
      contentType: AndroidContentType.sonification,
      usageType: AndroidUsageType.media,
      audioFocus: AndroidAudioFocus.none,
    ),
  );

  /// One for each effect, loaded when it is first heard.
  final _effects = <SoundEffect, Future<AudioPlayer>>{};

  static Future<AudioPlayer> _load(SoundEffect effect) async {
    final player = AudioPlayer();
    await player.setPlayerMode(PlayerMode.lowLatency);
    await player.setAudioContext(_effectContext);
    await player.setReleaseMode(ReleaseMode.stop);
    await player.setSource(AssetSource(effect.path));
    return player;
  }

  @override
  Future<void> play(SoundEffect effect, double loudness) async {
    try {
      final player = await (_effects[effect] ??= _load(effect));
      // Short sounds never say when they are over, so start from the top.
      await player.stop();
      await player.setVolume(loudness);
      await player.resume();
    } on Exception catch (error) {
      _effects.remove(effect);
      debugPrint('${effect.name} failed to play: $error');
    }
  }

  /// Called before a background sound plays, and after it stops.
  @protected
  Future<void> prepare({required bool hasBackground}) async {
    if (!hasBackground || _background != null) return;
    // Takes turns with other apps, and stops for a call.
    final session = await AudioSession.instance;
    await session.configure(const AudioSessionConfiguration.music());
  }

  gapless.AudioPlayer? _background;
  Track? _track;
  Future<void> _last = Future.value();

  /// One at a time, so that quick changes end up in the right order.
  @override
  Future<void> setBackground(Track? track, double loudness) =>
      _last = _last.then((_) async {
        try {
          await _setBackground(track, loudness);
        } on Exception catch (error) {
          _track = null;
          debugPrint('The background sound failed to play: $error');
        }
      });

  Future<void> _setBackground(Track? track, double loudness) async {
    if (track == null) {
      await _background?.pause();
      await prepare(hasBackground: false);
      return;
    }
    await prepare(hasBackground: true);
    final player = _background ??= await _makeBackground();
    await player.setVolume(loudness);
    if (track != _track) {
      await player.pause();
      await player.setAsset('assets/${track.path}');
      _track = track;
    }
    // This only finishes when the sound stops, so there is nothing to wait for.
    unawaited(
      player.play().catchError(
        (Object error) => debugPrint('Playing stopped: $error'),
      ),
    );
  }

  /// Unlike the player for effects, this one starts over without a gap, which
  /// would stand out in a steady sound.
  static Future<gapless.AudioPlayer> _makeBackground() async {
    try {
      // It keeps copies by name, which would outlive a sound that an update
      // changed.
      await gapless.AudioPlayer.clearAssetCache();
    } on FileSystemException {
      // There are none yet.
    }
    final player = gapless.AudioPlayer();
    await player.setLoopMode(gapless.LoopMode.one);
    return player;
  }
}

/// Silent unless the app sets one, so tests need no sound.
final soundPlayerProvider = Provider<SoundPlayer>(
  (ref) => const SilentPlayer(),
);
