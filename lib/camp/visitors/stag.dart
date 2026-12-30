import '../../core/pixel_art.dart';
import '../../sound/sound_effects.dart';
import 'spot.dart';
import 'tap_move.dart';
import 'visitor.dart';

/// Stands at the edge of the camp, listens, and leaps away.
class Stag extends Visitor {
  const Stag();

  @override
  String get name => 'stag';

  @override
  String get about =>
      'Stands at the edge of the camp and listens. '
      'When you tap it, it leaps away for a while.';

  @override
  List<Spot> get spots => const [Spot.trees, Spot.meadow, Spot.fireside];

  @override
  PixelArt resting(int tick, {required bool isDark}) => tick % 45 == 44
      ? _blinking
      : tick % 70 >= 66
      ? _listening
      : _standing;

  @override
  SoundEffect get sound => SoundEffect.stag;

  @override
  TapMove get move =>
      LeavesCamp(_leaping, facesRight: false, stride: 4, bounce: 3);
}

const _stag = [
  '.T..T....T..T...',
  '.TT.T....T.TT...',
  '..TTT....TTT....',
  '....TT..TT......',
  '.....BBBB.......',
  '...BBBBBBBB.....',
  '....BkBBkB......',
  '....BBBBBB......',
  '.....BttB.......',
  '.....BkkB.......',
  '.....BBBB.......',
  '....BBBBBBBB....',
  '....BwwBBBBBB...',
  '....BwwBBBBBw...',
  '....B.B...B.B...',
  '....b.b...b.b...',
];

final _standing = PixelArt(_stag);
final _blinking = PixelArt([..._stag]..[6] = '....BbBBbB......');

/// Flicks an ear.
final _listening = PixelArt([
  ..._stag.take(4),
  '...B.BBBB.......',
  '....BBBBBBB.....',
  ..._stag.skip(6),
]);

/// Leaping to the left, its legs together and then stretched.
final _leaping = [
  PixelArt([
    ..._stag.take(13),
    '....BBBBBBBBw...',
    '.....BB.BB......',
    '......b.b.......',
  ]),
  PixelArt([
    ..._stag.take(13),
    '....BBBBBBBBw...',
    '..BB......BB....',
    '.b..........b...',
  ]),
];
