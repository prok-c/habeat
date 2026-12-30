import '../../core/pixel_art.dart';
import '../../sound/sound_effects.dart';
import 'spot.dart';
import 'tap_move.dart';
import 'visitor.dart';

/// Sits by the fire, wags its tail, and runs off.
class Fox extends Visitor {
  const Fox();

  @override
  String get name => 'fox';

  @override
  String get about =>
      'Sits by the fire and wags its tail. '
      'When you tap it, it runs off for a while.';

  @override
  List<Spot> get spots => const [Spot.fireside, Spot.meadow, Spot.trees];

  @override
  PixelArt resting(int tick, {required bool isDark}) => tick % 34 == 33
      ? _blinking
      : tick % 48 >= 40 && tick % 4 < 2
      ? _wagging
      : _sitting;

  @override
  SoundEffect get sound => SoundEffect.fox;

  @override
  TapMove get move => LeavesCamp(_running, facesRight: true, stride: 5);
}

const _fox = [
  '......f......f..',
  '......ff....ff..',
  '......fkf..fkf..',
  '......ffffffff..',
  '.....fffffffff..',
  '.....ffkffffkf..',
  '.....fwwffffww..',
  '......fwwkwww...',
  'ff....ffwwww....',
  'fff.ffffffff....',
  'ffffffffffww....',
  'fFFfffffffww....',
  '.wwFffffffww....',
  '..wwffffffff....',
  '.....kkff.kk....',
  '................',
];

final _sitting = PixelArt(_fox);
final _blinking = PixelArt([..._fox]..[5] = '.....ffFffffFf..');
final _wagging = PixelArt([
  ..._fox.take(7),
  'ff....fwwkwww...',
  'fff...ffwwww....',
  'ffffffffffff....',
  'wwffffffffww....',
  '.wwFffffffww....',
  '....ffffffww....',
  '....ffffffff....',
  ..._fox.skip(14),
]);

/// Running to the right.
final _running = [
  PixelArt(const [
    '................f..f..',
    '................ffff..',
    'fff.............fkfff.',
    'wffff...ffffffffffffwk',
    'wwfffffffffffffffwww..',
    '..ffffffffffffffff....',
    '......fffffffffff.....',
    '......fwwwwwwwff......',
    '.....ff.......fff.....',
    '...ff...........ff....',
    '..kk.............kk...',
    '......................',
  ]),
  PixelArt(const [
    '................f..f..',
    '................ffff..',
    '................fkfff.',
    '.ffff...ffffffffffffwk',
    'wffffffffffffffffwww..',
    'wwffffffffffffffff....',
    '......fffffffffff.....',
    '......fwwwwwwwff......',
    '.......fff..fff.......',
    '........fff.ff........',
    '........kk.kk.........',
    '......................',
  ]),
];
