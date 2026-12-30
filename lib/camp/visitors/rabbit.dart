import '../../core/pixel_art.dart';
import '../../sound/sound_effects.dart';
import 'spot.dart';
import 'tap_move.dart';
import 'visitor.dart';

/// Nibbles on the grass, and hops away.
class Rabbit extends Visitor {
  const Rabbit();

  @override
  String get name => 'rabbit';

  @override
  String get about =>
      'Nibbles on the grass and listens for every sound. '
      'When you tap it, it hops away for a while.';

  @override
  List<Spot> get spots => const [Spot.meadow, Spot.fireside, Spot.trees];

  @override
  PixelArt resting(int tick, {required bool isDark}) => tick % 37 == 36
      ? _blinking
      : tick % 60 >= 50 && tick % 4 < 2
      ? _listening
      : _sitting;

  @override
  SoundEffect get sound => SoundEffect.rabbit;

  @override
  TapMove get move =>
      LeavesCamp(_hopping, facesRight: true, stride: 3, bounce: 4);
}

const _rabbit = [
  '................',
  '........cc..cc..',
  '........cp..cp..',
  '........cp..cp..',
  '........cp.ccp..',
  '........cccccc..',
  '.......cccccccc.',
  '.......ccckccck.',
  '.......cccccccc.',
  '....cccccccppc..',
  '...ccccccccccc..',
  '..cccccccccccc..',
  '.wCcccCCcccccc..',
  'wwCccCcccccCcc..',
  '.wCCCCCCC..CC...',
  '................',
];

final _sitting = PixelArt(_rabbit);
final _blinking = PixelArt([..._rabbit]..[7] = '.......cccCcccC.');

/// Folds an ear.
final _listening = PixelArt([
  _rabbit.first,
  '............cc..',
  '............cp..',
  '......ccc...cp..',
  '......cppccccp..',
  ..._rabbit.skip(5),
]);

/// Hopping to the right, stretched and then with its legs together.
final _hopping = [
  PixelArt([
    ..._hop,
    '..ccc......ccc....',
    '.CC.........CC....',
    '..................',
  ]),
  PixelArt([
    ..._hop,
    '....ccc..cc.......',
    '.....CCCCC........',
    '..................',
  ]),
];

const _hop = [
  '.......ccc........',
  '.......cpccc......',
  '.........cpcccc...',
  '...........cccccc.',
  '....cccccccccckcc.',
  '..cccccccccccccccp',
  '.wcccccccccccccc..',
  'wwcccccccccccc....',
  '.wccccCCccccc.....',
];
