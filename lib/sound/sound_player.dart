import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'sound_effects.dart';

/// The songs, both from `tool/sounds/make_sounds.py`.
enum Song {
  morning,
  night;

  /// Inside `assets`.
  String get path => 'music/$name.m4a';
}

/// Makes the actual noise. Loudness goes from 0 to 1.
abstract interface class SoundPlayer {
  void play(SoundEffect effect, double loudness);

  /// Plays [song] over and over, or only changes its loudness if it is already
  /// playing. Null stops the music.
  void setMusic(Song? song, double loudness);
}

class SilentPlayer implements SoundPlayer {
  const SilentPlayer();

  @override
  void play(SoundEffect effect, double loudness) {}

  @override
  void setMusic(Song? song, double loudness) {}
}

/// Sound is an extra, so when it fails the app carries on without it.
class PhoneSoundPlayer implements SoundPlayer {
  /// Effects count as the phone's own sounds. They are quiet when it is on
  /// silent, and leave music from other apps playing.
  static final _effectContext = AudioContext(
    android: const AudioContextAndroid(
      contentType: AndroidContentType.sonification,
      usageType: AndroidUsageType.assistanceSonification,
      audioFocus: AndroidAudioFocus.none,
    ),
    iOS: AudioContextIOS(category: AVAudioSessionCategory.ambient),
  );

  /// Music takes turns with other apps, and stops for a call.
  static final _musicContext = AudioContext(
    iOS: AudioContextIOS(category: AVAudioSessionCategory.ambient),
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

  AudioPlayer? _music;
  Song? _song;
  Future<void> _last = Future.value();

  /// One at a time, so that quick changes end up in the right order.
  @override
  Future<void> setMusic(Song? song, double loudness) =>
      _last = _last.then((_) async {
        try {
          await _setMusic(song, loudness);
        } on Exception catch (error) {
          _song = null;
          debugPrint('Music failed to play: $error');
        }
      });

  Future<void> _setMusic(Song? song, double loudness) async {
    if (song == null) {
      await _music?.pause();
      return;
    }
    var player = _music;
    if (player == null) {
      player = _music = AudioPlayer();
      await player.setAudioContext(_musicContext);
      await player.setReleaseMode(ReleaseMode.loop);
    }
    await player.setVolume(loudness);
    if (song != _song) {
      await player.stop();
      await player.setSource(AssetSource(song.path));
      _song = song;
    }
    await player.resume();
  }
}

/// Silent unless the app sets one, so tests need no sound.
final soundPlayerProvider = Provider<SoundPlayer>(
  (ref) => const SilentPlayer(),
);
