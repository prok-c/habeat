import '../../core/pixel_art.dart';
import '../../sound/sound_effects.dart';
import 'pose.dart';
import 'spot.dart';
import 'tap_move.dart';
import 'visitor.dart';

/// A small one. Flaps its ear, and sprays water over itself.
class Elephant extends Visitor {
  const Elephant();

  @override
  String get name => 'elephant';

  @override
  String get about =>
      'A small one with big ears. '
      'When you tap it, it sprays water over itself.';

  @override
  List<Spot> get spots => const [Spot.meadow, Spot.trees, Spot.fireside];

  @override
  PixelArt resting(int tick, {required bool isDark}) => tick % 47 == 46
      ? _blinking
      : tick % 64 >= 52 && tick % 6 < 3
      ? _flapping
      : _standing;

  @override
  SoundEffect get sound => SoundEffect.elephant;

  @override
  TapMove get move => StaysInSpot(
    _sprays.length,
    (step, spot) => Pose(
      _trunkUp,
      spot.x,
      spot.y,
      behind: Pose(_sprays[step], spot.x, spot.y - _sprayAbove),
    ),
  );
}

const _elephant = [
  '................',
  '................',
  '................',
  '........eeee....',
  '..eeee.eeeeeee..',
  '.eeeeeeEEeeeeee.',
  '.ekeeEeeeEeeeee.',
  'eeeeeEeppEeeeeee',
  'eeeeeEeppEeeeeeE',
  'ee.weEeeeEeeeeeE',
  'ee.wweEEEeeeeeeE',
  'ee..eeeeeeeeeee.',
  'eee.eee.eeeeee..',
  '.e..eee...eee...',
  '....CCC...CCC...',
  '................',
];

final _standing = PixelArt(_elephant);
final _blinking = PixelArt([..._elephant]..[6] = '.eEeeEeeeEeeeee.');

/// Its ear folded forward.
final _flapping = PixelArt([
  ..._elephant.take(5),
  '.eeeeeEEeeeeeee.',
  '.ekeEpeeEeeeeee.',
  'eeeeEppeEeeeeeee',
  'eeeeEppeEeeeeeeE',
  'ee.wEpeeEeeeeeeE',
  'ee.wwEEEeeeeeeeE',
  ..._elephant.skip(11),
]);

final _trunkUp = PixelArt(const [
  'ee..............',
  'ee..............',
  'ee..............',
  'eee.....eeee....',
  '.eeeee.eeeeeee..',
  '..eeeeeEEeeeeee.',
  '..ekeEeeeEeeeee.',
  '...eeEeppEeeeeee',
  '...peEeppEeeeeeE',
  '..wweEeeeEeeeeeE',
  '....eeEEEeeeeeeE',
  '....eeeeeeeeeee.',
  '....eee.eeeeee..',
  '....eee...eee...',
  '....CCC...CCC...',
  '................',
]);

/// How far the water rises above the elephant's spot.
const _sprayAbove = 14;

/// Drops that leave the trunk one after the other, and fall in an arc.
final _sprays = [
  for (var step = 0; step < 32; step++)
    () {
      final rows = [
        for (var y = 0; y < _sprayAbove + 16; y++) List.filled(24, '.'),
      ];
      for (var drop = 0; drop < 40; drop++) {
        final age = step - 2 - drop ~/ 2;
        if (age < 0) continue;
        final x = 1 + age * (2 + drop % 5) ~/ 3;
        final y = _sprayAbove - age * (4 + drop % 3) ~/ 2 + age * age ~/ 4;
        if (x < 24 && y >= 0 && y < rows.length) {
          rows[y][x] = drop % 3 == 0 ? 'c' : 'q';
        }
      }
      return PixelArt([for (final row in rows) row.join()]);
    }(),
];
