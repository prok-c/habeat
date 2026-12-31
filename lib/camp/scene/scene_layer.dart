import 'dart:ui';

import '../camp_time.dart';

/// The size of the scene in its own pixels.
const sceneWidth = 130;
const sceneHeight = 72;

/// The scene at one moment. Layers draw only from this, so they keep no state.
class SceneMoment {
  const SceneMoment(this.tick, this.time, {this.skyTaps = const []});

  /// Steps since the scene started, 8 a second.
  final int tick;
  final CampTime time;

  /// Where the sky was tapped, and at which step.
  final List<SkyTap> skyTaps;
}

typedef SkyTap = ({int tick, int x, int y});

/// One part of the scene, such as the stars or the fire. Later layers cover
/// earlier ones.
abstract interface class SceneLayer {
  void paint(Canvas canvas, SceneMoment now);
}

/// Another layer in another place. Taps stay where they were.
class Moved implements SceneLayer {
  const Moved(this.layer, this.x, this.y);

  final SceneLayer layer;
  final int x;
  final int y;

  @override
  void paint(Canvas canvas, SceneMoment now) {
    canvas
      ..save()
      ..translate(x + 0.0, y + 0.0);
    layer.paint(canvas, now);
    canvas.restore();
  }
}

final _paint = Paint()..isAntiAlias = false;

/// A row of [width] pixels.
void dot(Canvas canvas, int x, int y, Color color, [int width = 1]) =>
    canvas.drawRect(
      Rect.fromLTWH(x + 0.0, y + 0.0, width + 0.0, 1),
      _paint..color = color,
    );
