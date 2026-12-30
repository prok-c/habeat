import '../../core/pixel_art.dart';
import '../../sound/sound_effects.dart';
import 'spot.dart';
import 'tap_move.dart';
import 'visitor.dart';

/// Perches up high, sleeps by day, and flies off.
class Owl extends Visitor {
  const Owl();

  @override
  String get name => 'owl';

  @override
  String get about =>
      'Perches up high, awake by night and asleep by day. '
      'When you tap it, it flies off for a while.';

  @override
  List<Spot> get spots => const [
    Spot.tentTop,
    Spot.rightTreetop,
    Spot.leftTreetop,
  ];

  @override
  PixelArt resting(int tick, {required bool isDark}) =>
      isDark && tick % 41 < 40 ? _awake : _asleep;

  @override
  SoundEffect get sound => SoundEffect.owl;

  @override
  TapMove get move =>
      LeavesCamp(_flying, facesRight: false, stride: 4, climb: 1);
}

const _owl = [
  '................',
  '...b......b.....',
  '...bb....bb.....',
  '...bBBBBBBb.....',
  '..bBwwBBwwBb....',
  '..bwyywwyywb....',
  '..bwykwwykwb....',
  '..bBwwoowwBb....',
  '..bBBBooBBBb....',
  '..bBtBtBtBBb....',
  '..bbBtBtBtbb....',
  '..bbtBtBtBbb....',
  '...bbBtBtbb.....',
  '....bbbbbb......',
  '.....o..o.......',
  '................',
];

final _awake = PixelArt(_owl);
final _asleep = PixelArt([
  ..._owl.take(5),
  '..bBBBBBBBBb....',
  '..bBkkBBkkBb....',
  ..._owl.skip(7),
]);

/// Its wings up, then down.
final _flying = [
  PixelArt(const [
    '........................',
    'bb......b......b......bb',
    'bBb.....bb....bb.....bBb',
    'bBBb....bBBBBBBb....bBBb',
    'bBBBb..bBwwBBwwBb..bBBBb',
    '.bBBBb.bwyywwyywb.bBBBb.',
    '.bBtBBbbwykwwykwbbBBtBb.',
    '..bBtBBbBwwoowwBbBBtBb..',
    '...bBBBbBBBooBBBbBBBb...',
    '.....bbbBtBtBtBBbbb.....',
    '.......bbBtBtBtbb.......',
    '.......bbtBtBtBbb.......',
    '........bbBtBtbb........',
    '.........bbbbbb.........',
    '..........o..o..........',
    '........................',
  ]),
  PixelArt(const [
    '........................',
    '........b......b........',
    '........bb....bb........',
    '........bBBBBBBb........',
    '.....bbbBwwBBwwBbbb.....',
    '...bbBBbwyywwyywbBBbb...',
    '..bBBBBbwykwwykwbBBBBb..',
    '.bBBtBBbBwwoowwBbBBtBBb.',
    '.bBtBBbbBBBooBBBbbBBtBb.',
    'bBBBb..bBtBtBtBBb..bBBBb',
    'bBBb...bbBtBtBtbb...bBBb',
    'bBb....bbtBtBtBbb....bBb',
    'bb......bbBtBtbb......bb',
    '.........bbbbbb.........',
    '..........o..o..........',
    '........................',
  ]),
];
