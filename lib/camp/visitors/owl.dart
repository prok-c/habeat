import '../../core/pixel_art.dart';
import '../../sound/sound_effects.dart';
import 'spot.dart';
import 'visitor.dart';

/// Perches up high, sleeps by day, and flies off.
class Owl extends Visitor {
  const Owl();

  @override
  String get name => 'owl';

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
  List<PixelArt> get moving => _flying;

  @override
  bool get facesRight => false;

  @override
  int get stride => 4;

  @override
  int get climb => 1;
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
