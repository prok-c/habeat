import '../../core/pixel_art.dart';
import '../../sound/sound_effects.dart';
import 'pose.dart';
import 'spot.dart';
import 'tap_move.dart';
import 'visitor.dart';

/// Sits up high with an acorn, and drops it.
class Squirrel extends Visitor {
  const Squirrel();

  @override
  String get name => 'squirrel';

  @override
  String get about =>
      'Sits up high with an acorn. '
      'When you tap it, it drops the acorn.';

  @override
  List<Spot> get spots => const [
    Spot.leftTreetop,
    Spot.rightTreetop,
    Spot.tentTop,
  ];

  @override
  PixelArt resting(int tick, {required bool isDark}) => tick % 39 == 38
      ? _blinking
      : tick % 52 >= 42 && tick % 4 < 2
      ? _nibbling
      : _sitting;

  @override
  SoundEffect get sound => SoundEffect.squirrel;

  @override
  TapMove get move => StaysInSpot(32, (step, spot) {
    final start = spot.y + 10;
    // Falls faster and faster, bounces once and lies there for a while.
    final fallen = start + step * step;
    final bounce = switch (step - _fallSteps(start)) {
      1 || 3 => 2,
      2 => 3,
      _ => 0,
    };
    final y = (fallen < _ground ? fallen : _ground) - bounce;
    return Pose(_emptyHanded, spot.x, spot.y, behind: Pose(_acorn, spot.x, y));
  });
}

/// Where an acorn comes to lie, in the scene's pixels.
const _ground = 64;

/// The first step at which an acorn from [start] is on the ground.
int _fallSteps(int start) {
  var step = 0;
  while (start + step * step < _ground) {
    step++;
  }
  return step;
}

const _squirrel = [
  '................',
  '..........fff...',
  '...F.F...fffff..',
  '...FFFF.ffFFfff.',
  '..FFFFFFffF.fff.',
  '..FkFFFFffF..ff.',
  '.kFFFFFF.ffFfff.',
  '..ttFFF..ffffff.',
  '...tFFFF.fffff..',
  '..FFFFFFFffff...',
  'bbbFttFFFffff...',
  'BBBFttFFFfff....',
  '.B..ttFFFFff....',
  '...FttFFFFf.....',
  '..FFFFFFFF......',
  '................',
];

final _acorn = PixelArt(const ['bbb', 'BBB', '.B.']);

final _sitting = PixelArt(_squirrel);
final _blinking = PixelArt([..._squirrel]..[5] = '..FFFFFFffF..ff.');

/// Holds the acorn to its mouth.
final _nibbling = PixelArt([
  ..._squirrel.take(7),
  'bbbtFFF..ffffff.',
  'BBBFFFFF.fffff..',
  '.B.FFFFFFffff...',
  '...FttFFFffff...',
  '...FttFFFfff....',
  '....ttFFFFff....',
  ..._squirrel.skip(13),
]);

final _emptyHanded = PixelArt([
  ..._squirrel.take(10),
  '...FttFFFffff...',
  '..FFttFFFfff....',
  '....ttFFFFff....',
  ..._squirrel.skip(13),
]);
