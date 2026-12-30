import 'dart:ui';

import '../../core/pixel_art.dart';
import 'scene_layer.dart';

/// Steps until whatever a tap sent across the sky is gone.
const skyTapSteps = 70;

/// Twinkling stars, and shooting stars after dark.
class Stars implements SceneLayer {
  const Stars({this.places = _usual});

  /// Where they twinkle. Shooting stars come without any too.
  final List<(int, int)> places;

  static const _usual = [
    (54, 14), (54, 16), (55, 22), (57, 14), (59, 21), (60, 18), (61, 22), //
    (65, 17), (69, 25), (72, 18), (74, 20), (79, 14), (79, 25), (89, 15),
    (110, 19), (112, 16), (115, 20), (117, 14), (119, 26), (122, 20),
    (128, 23), (12, 17), (21, 24), (30, 15), (38, 21), (45, 26), (6, 26),
  ];

  static const _bright = Color(0xFFFFF1D6);
  static const _dim = Color(0xFFB9A9CF);
  static const _faint = Color(0xFF7A6796);

  @override
  void paint(Canvas canvas, SceneMoment now) {
    if (!now.time.isDark) return;
    final tick = now.tick;
    for (final (i, (x, y)) in places.indexed) {
      // Each star keeps its own time, so they never blink together.
      final phase = (tick + i * 13) % (24 + i % 5 * 6);
      dot(
        canvas,
        x,
        y,
        phase < 3
            ? _faint
            : phase < 6 || i % 3 == 0
            ? _dim
            : _bright,
      );
    }

    // One shoots by itself every 15 seconds or so, and one for each tap.
    _shootingStar(canvas, 14 + tick ~/ 120 * 23 % 50, 15, tick % 120 - 60);
    for (final tap in now.skyTaps) {
      _shootingStar(canvas, tap.x, tap.y.clamp(4, 28), tick - tap.tick);
    }
  }

  /// Falls away from the nearest side of the sky.
  void _shootingStar(Canvas canvas, int x, int y, int age) {
    if (age < 0 || age >= 12) return;
    final direction = x < sceneWidth / 2 ? 1 : -1;
    for (var tail = 0; tail < 5 && tail <= age; tail++) {
      final at = age - tail;
      dot(
        canvas,
        x + at * 3 * direction,
        y + at,
        [_bright, _bright, _dim, _dim, _faint][tail],
        2,
      );
    }
  }
}

/// Clouds cross the daytime sky in a few minutes.
class Clouds implements SceneLayer {
  const Clouds();

  @override
  void paint(Canvas canvas, SceneMoment now) {
    if (now.time.isDark) return;
    for (final (i, (x, y)) in const [(20, 24), (76, 29), (128, 22)].indexed) {
      final cloud = _clouds[i % _clouds.length];
      cloud.draw(canvas, (x + now.tick ~/ 12) % 160 - 20, y);
    }
  }
}

/// By day there are no stars to shoot, so a tap sends up three birds.
class Birds implements SceneLayer {
  const Birds();

  @override
  void paint(Canvas canvas, SceneMoment now) {
    if (now.time.isDark) return;
    for (final tap in now.skyTaps) {
      final age = now.tick - tap.tick;
      final direction = tap.x < sceneWidth / 2 ? 1 : -1;
      for (final (i, (x, y)) in const [(0, 0), (-7, 3), (-8, -4)].indexed) {
        _bird[(age + i) ~/ 2 % 2].draw(
          canvas,
          tap.x - 2 + (x + age * 2) * direction,
          tap.y.clamp(12, 34) + y - age ~/ 4,
        );
      }
    }
  }
}

final _bird = [
  PixelArt(const ['k...k', '.k.k.', '..k..']),
  PixelArt(const ['.....', '.kkk.', 'k...k']),
];

final _clouds = [
  PixelArt(const [
    '......cccc..........',
    '...cccccccccc.......',
    '.cccccccccccccccc...',
    'cccccccccccccccccccc',
    '..CCCCCCCCCCCCCCC...',
  ]),
  PixelArt(const [
    '....ccccc.....',
    '.cccccccccccc.',
    'cccccccccccccc',
    '..CCCCCCCCC...',
  ]),
];
