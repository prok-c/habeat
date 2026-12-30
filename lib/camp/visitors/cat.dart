import '../../core/pixel_art.dart';
import '../../sound/sound_effects.dart';
import 'pose.dart';
import 'spot.dart';
import 'tap_move.dart';
import 'visitor.dart';

/// Sits by the fire, and when tapped stretches and takes a nap.
class Cat extends Visitor {
  const Cat();

  @override
  String get name => 'cat';

  @override
  String get about =>
      'Likes to sit close to the fire. '
      'When you tap it, it stretches and takes a nap.';

  @override
  List<Spot> get spots => const [Spot.fireside, Spot.meadow, Spot.trees];

  @override
  PixelArt resting(int tick, {required bool isDark}) => tick % 40 == 39
      ? _blinking
      : tick % 54 >= 44 && tick % 4 < 2
      ? _flicking
      : _sitting;

  @override
  SoundEffect get sound => SoundEffect.cat;

  @override
  TapMove get move => StaysInSpot(_stretch + _nap, (step, spot) {
    if (step < _stretch) return Pose(_stretching, spot.x, spot.y);
    final asleep = step - _stretch;
    return Pose(
      _napping,
      spot.x,
      spot.y,
      behind: _snore(asleep, spot, behind: _snore(asleep - 8, spot)),
    );
  });

  /// A Z that floats up, again and again.
  static Pose? _snore(int step, Spot spot, {Pose? behind}) {
    if (step < 4) return behind;
    final age = (step - 4) % 16;
    return Pose(
      _z,
      spot.x + 3 + age ~/ 2,
      spot.y + 5 - age ~/ 2,
      behind: behind,
    );
  }
}

/// Steps it stretches, and then sleeps.
const _stretch = 8;
const _nap = 36;

const _cat = [
  '................',
  '...a....a.......',
  '...aa..aa.......',
  '...apaapa.......',
  '...aaaaaa.......',
  '..aakaakaa......',
  '..aakaakaa......',
  '..awwrrwwa......',
  '...awwwwa.......',
  '...aawwaaa...aa.',
  '...awwwwaaa...aA',
  '...awwwwaaaa..aA',
  '...aawwaaAaa.aa.',
  '...aaaaaAaaaaaa.',
  '...ww.ww.aaaaa..',
  '................',
];

final _sitting = PixelArt(_cat);
final _blinking = PixelArt([
  ..._cat.take(5),
  '..aaaaaaaa......',
  '..aaAaaAaa......',
  ..._cat.skip(7),
]);

/// The tip of its tail the other way.
final _flicking = PixelArt([
  ..._cat.take(9),
  '...aawwaaa......',
  '...awwwwaaa...aa',
  '...awwwwaaaa..aa',
  ..._cat.skip(12),
]);

final _stretching = PixelArt(const [
  '................',
  '................',
  '................',
  '................',
  '.............A..',
  '.............aa.',
  '..............a.',
  '..........aAaaa.',
  '..a..a..aAaaAaa.',
  '..aaaa.aaAaaAaa.',
  '.aaaaaaaaaaaaaa.',
  '.akaakaaaaa.aaa.',
  '.wwrwwaaaa...aa.',
  '..wwwaaaa....aa.',
  'wwaaaaa......ww.',
  '................',
]);

final _napping = PixelArt(const [
  '................',
  '................',
  '................',
  '................',
  '................',
  '................',
  '................',
  '................',
  '......aAaaA.....',
  '....aaaAaaAaa...',
  '..a..aaAaaAaaa..',
  '..aaaaAaaAaaaaa.',
  '.aaaaaaaaaaaaaa.',
  '.aAAaaAAaaaaaAA.',
  '..wwrwwAAAAAA...',
  '................',
]);

final _z = PixelArt(const ['wwww', '..w.', '.w..', 'wwww']);
