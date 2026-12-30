import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'sound_player.dart';
import 'sound_settings.dart';

/// Every short sound. To add one, write it in `tool/sounds/make_sounds.py`, run
/// that, and name it here.
enum SoundEffect {
  tap('tap'),
  tick('tick'),
  untick('untick'),
  log('log'),
  save('save'),
  fire('fire'),
  levelUp('level_up'),
  visitor('visitor'),
  focusStart('focus_start'),
  star('star'),
  birds('birds'),
  fox('fox'),
  owl('owl'),
  stag('stag'),
  rabbit('rabbit'),
  hedgehog('hedgehog'),
  squirrel('squirrel'),
  cat('cat'),
  elephant('elephant');

  const SoundEffect(this._file);

  final String _file;

  /// Inside `assets`.
  String get path => 'sounds/$_file.wav';
}

/// Plays effects as loud as the person set them, or not at all.
class Sounds {
  const Sounds(this._player, this._level);

  final SoundPlayer _player;
  final SoundLevel Function() _level;

  void play(SoundEffect effect) {
    final loudness = _level().loudness;
    if (loudness > 0) _player.play(effect, loudness);
  }
}

final soundsProvider = Provider(
  (ref) => Sounds(
    ref.watch(soundPlayerProvider),
    () => ref.read(soundSettingsProvider).effects,
  ),
);
