import '../../core/pixel_art.dart';
import '../../sound/sound_effects.dart';
import 'pose.dart';
import 'spot.dart';
import 'tap_move.dart';
import 'visitor.dart';

/// Hovers and blinks after dark, and glows brighter.
class Firefly extends Visitor {
  const Firefly();

  @override
  String get name => 'firefly';

  @override
  List<Spot> get spots => const [
    Spot.rightTreetop,
    Spot.leftTreetop,
    Spot.meadow,
  ];

  @override
  PixelArt resting(int tick, {required bool isDark}) {
    final isLit = isDark && tick % 24 < 14;
    return (isLit ? _lit : _unlit)[tick ~/ 4 % 2];
  }

  @override
  SoundEffect get sound => SoundEffect.firefly;

  @override
  TapMove get move => StaysInSpot(24, (step, spot) {
    // Swells, holds, and dies down.
    final glow =
        _glows[switch (step) {
          < 8 => step ~/ 2,
          < 16 => 3 - step % 4 ~/ 2,
          _ => 3 - (step - 16) ~/ 2,
        }];
    return Pose(
      _lit[0],
      spot.x,
      spot.y,
      behind: Pose(
        glow,
        spot.x + 2 - glow.width ~/ 2,
        spot.y + 9 - glow.height ~/ 2,
      ),
    );
  });
}

const _wingsUp = [
  '................',
  '................',
  '................',
  '......CCC.......',
  '.....CccCCC.....',
  '.....CccCccC....',
  '......CcCccC.T..',
  '.......CCcC.T...',
];

const _wingsDown = [
  '................',
  '................',
  '................',
  '................',
  '................',
  '...CCCC.CCC.....',
  '...CcccCcccC.T..',
  '....CCCCCCC.T...',
];

const _litBody = [
  '.lllBBBBBBBrrr..',
  'lwwlBbBbBbBrrkr.',
  'lwwlbBbBbBbrrr..',
  '.lll.T..T..T....',
  '................',
  '................',
  '................',
  '................',
];

final _unlitBody = [
  for (final row in _litBody) row.replaceAll(RegExp('[lw]'), 'L'),
];

final _lit = [
  for (final wings in [_wingsUp, _wingsDown]) PixelArt([...wings, ..._litBody]),
];
final _unlit = [
  for (final wings in [_wingsUp, _wingsDown])
    PixelArt([...wings, ..._unlitBody]),
];

/// Discs of light, brighter inside, each larger than the one before.
final _glows = [
  for (final radius in [4, 7, 10, 13])
    PixelArt([
      for (var y = -radius; y <= radius; y++)
        [
          for (var x = -radius; x <= radius; x++)
            switch (x * x + y * y) {
              final far when far > radius * radius + radius => '.',
              final far when far * 3 > radius * radius => 'g',
              _ => 'G',
            },
        ].join(),
    ]),
];
