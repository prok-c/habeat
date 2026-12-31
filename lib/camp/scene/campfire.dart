import 'dart:ui';

import '../../core/pixel_art.dart';
import '../camp_time.dart';
import 'scene_layer.dart';

/// The fire, its sparks, and its light on the ground.
class Campfire implements SceneLayer {
  const Campfire({
    this.glow = const Color(0xFF7A6A30),
    this.core = const Color(0xFFB98A36),
  });

  /// Its light on the ground, and closer to the fire.
  final Color glow;
  final Color core;

  @override
  void paint(Canvas canvas, SceneMoment now) {
    final tick = now.tick;
    final flicker = tick ~/ 2;
    // Daylight hides the glow of the fire.
    if (now.time != CampTime.day) {
      _glow(canvas, 15 + flicker % 2, glow);
      _glow(canvas, 8 + flicker * 3 % 5 ~/ 2, core);
    }
    _frames[flicker % _frames.length].draw(canvas, 57, 51);
    if (tick > 0) {
      for (var i = 0; i < 3; i++) {
        final age = (tick + i * 7) % 21;
        if (age < 13) {
          dot(
            canvas,
            63 + i * 2 + (age ~/ 3 + i) % 3 - 1,
            50 - age,
            age < 7 ? const Color(0xFFFFD35C) : const Color(0xFFE8443A),
          );
        }
      }
    }
  }

  /// A flat oval of firelight on the ground.
  void _glow(Canvas canvas, int radius, Color color) {
    final height = radius ~/ 4;
    for (var y = -height; y <= height; y++) {
      final across = y.abs() / (height + 0.5);
      final half = (radius * (1 - across * across)).round();
      dot(canvas, 65 - half, 65 + y, color, half * 2 + 1);
    }
  }
}

/// Fireflies drift over the grass after dark.
class Fireflies implements SceneLayer {
  const Fireflies({this.places = _usual});

  final List<(int, int)> places;

  static const _usual = [(12, 55), (25, 64), (100, 60), (115, 55)];

  @override
  void paint(Canvas canvas, SceneMoment now) {
    if (!now.time.isDark) return;
    for (final (i, (x, y)) in places.indexed) {
      final phase = (now.tick + i * 17) % 56;
      if (phase > 26) continue;
      dot(
        canvas,
        x + phase ~/ 5,
        y - [0, 1, 2, 1, 0, 1][phase ~/ 5],
        phase % 8 < 5 ? const Color(0xFFE6F58A) : const Color(0xFF8FA84E),
      );
    }
  }
}

final _frames = [
  for (final flame in const [
    [
      '......r.........',
      '......rr........',
      '.....rrr..r.....',
      '.....roor.rr....',
      '....rroorrrr....',
      '....roooorrr....',
      '...rrooyoorr....',
      '...rooyyyoorr...',
      '...rooyyyyoor...',
      '...rooywwyoor...',
      '....rooywyor....',
    ],
    [
      '................',
      '.......r........',
      '......rr........',
      '.....rrrr.r.....',
      '.....roorrrr....',
      '....rrooorrr....',
      '....roooyorr....',
      '...rrooyyoorr...',
      '...rooyyyyoor...',
      '...rooywwyoor...',
      '....rooywyor....',
    ],
    [
      '.........r......',
      '........rr......',
      '.....r..rrr.....',
      '....rr.roor.....',
      '....rrrroorr....',
      '....rrroooor....',
      '....rrooyoorr...',
      '...rrooyyyoor...',
      '...rooyyyyoor...',
      '...rooywwyoor...',
      '....royywoor....',
    ],
    [
      '................',
      '........r.......',
      '........rr......',
      '.....r.rrrr.....',
      '....rrrroor.....',
      '....rrrooorr....',
      '....rroyooor....',
      '...rrooyyoorr...',
      '...rooyyyyoor...',
      '...rooywwyoor...',
      '....royywoor....',
    ],
  ])
    PixelArt([
      ...flame,
      '..bb.rooyor.bb..',
      '..BBbb.oo.bbBB..',
      '....bBBbbBBb....',
      '..bbBB.bb.BBbb..',
      '..bb........bb..',
    ]),
];
