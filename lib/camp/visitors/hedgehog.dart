import '../../core/pixel_art.dart';
import '../../sound/sound_effects.dart';
import 'pose.dart';
import 'spot.dart';
import 'tap_move.dart';
import 'visitor.dart';

/// Sniffs around, and curls into a ball.
class Hedgehog extends Visitor {
  const Hedgehog();

  @override
  String get name => 'hedgehog';

  @override
  String get about =>
      'Sniffs around under the trees. '
      'When you tap it, it curls into a ball.';

  @override
  List<Spot> get spots => const [Spot.trees, Spot.fireside, Spot.meadow];

  @override
  PixelArt resting(int tick, {required bool isDark}) => tick % 43 == 42
      ? _blinking
      : tick % 56 >= 48 && tick % 4 < 2
      ? _sniffing
      : _standing;

  @override
  SoundEffect get sound => SoundEffect.hedgehog;

  @override
  TapMove get move => StaysInSpot(28, (step, spot) {
    final art = switch (step) {
      < 2 || >= 24 => _tucked,
      _ => _ball,
    };
    // Rocks a little before it lies still.
    final rock = step >= 2 && step < 10 ? const [0, 1, 0, -1][step % 4] : 0;
    return Pose(art, spot.x + rock, spot.y);
  });
}

const _hedgehog = [
  '................',
  '................',
  '................',
  '................',
  '................',
  '................',
  '....T.T.T.......',
  '..T.TbTbTbT.....',
  '..TbTbTbTbTbT...',
  '.TbTbTbTbTbTt...',
  '.bTbTbTbTbTttt..',
  'TbTbTbTbTbtktt..',
  '.bTbTbTbTbtttttk',
  '.TbTbTbTbttttt..',
  '..tt.tt..tt.tt..',
  '................',
];

final _standing = PixelArt(_hedgehog);
final _blinking = PixelArt([..._hedgehog]..[11] = 'TbTbTbTbTbtTtt..');
final _sniffing = PixelArt([
  ..._hedgehog.take(11),
  'TbTbTbTbTbtktttk',
  '.bTbTbTbTbttttt.',
  ..._hedgehog.skip(13),
]);

/// Its nose under its spines, on the way into the ball and out of it.
final _tucked = PixelArt([
  ..._hedgehog.take(6),
  '....T.T.T.T.....',
  '..T.TbTbTbTb....',
  '..TbTbTbTbTbT...',
  '.TbTbTbTbTbTbT..',
  '.bTbTbTbTbTbTb..',
  'TbTbTbTbTbTbtt..',
  '.bTbTbTbTbTttk..',
  '.TbTbTbTbTtt....',
  '..tt.tt..tt.....',
  _hedgehog.last,
]);

final _ball = PixelArt([
  ..._hedgehog.take(5),
  '.....T.T.T......',
  '...T.bTbTb.T....',
  '...TbTbTbTbT....',
  '.TTbTbTbTbTbTT..',
  '..bTbTbTbTbTb...',
  '.TTbTbTbTbTbTT..',
  '..bTbTbTbTbTb...',
  '..TbTbttbTbTT...',
  '...TbTbTbTbT....',
  '....TbTbTbT.....',
  _hedgehog.last,
]);
