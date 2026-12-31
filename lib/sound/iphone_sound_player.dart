import 'dart:async';

import 'package:audio_session/audio_session.dart';
import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart' as gapless;

import 'sound_effects.dart';
import 'sound_player.dart';

/// An iPhone app has a single audio session for all its sounds. `audioplayers`
/// ends it after every effect, which would stop the background sound too, so
/// here `just_audio` plays both.
class IphoneSoundPlayer extends PhoneSoundPlayer {
  /// Quiet when the phone is on silent, and lets other apps play on.
  static const _effectsOnly = AudioSessionConfiguration(
    avAudioSessionCategory: AVAudioSessionCategory.ambient,
  );

  /// Lets a background sound play on with the screen off.
  static const _withBackground = AudioSessionConfiguration.music();

  final _effects = <SoundEffect, Future<gapless.AudioPlayer>>{};
  AudioSessionConfiguration? _session;

  Future<void> _use(AudioSessionConfiguration wanted) async {
    if (identical(_session, wanted)) return;
    _session = wanted;
    await (await AudioSession.instance).configure(wanted);
  }

  @override
  Future<void> prepare({required bool hasBackground}) =>
      _use(hasBackground ? _withBackground : _effectsOnly);

  static Future<gapless.AudioPlayer> _load(SoundEffect effect) async {
    final player = gapless.AudioPlayer();
    await player.setAsset('assets/${effect.path}');
    return player;
  }

  @override
  Future<void> play(SoundEffect effect, double loudness) async {
    try {
      if (_session == null) await _use(_effectsOnly);
      final player = await (_effects[effect] ??= _load(effect));
      await player.pause();
      await player.setVolume(loudness);
      await player.seek(Duration.zero);
      // This only finishes when the sound does.
      await player.play();
    } on Exception catch (error) {
      _effects.remove(effect);
      debugPrint('${effect.name} failed to play: $error');
    }
  }
}
