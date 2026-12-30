import 'dart:ui';

import '../../core/pixel_art.dart';

/// A drawing and its place in the scene.
class Pose {
  const Pose(
    this.art,
    this.x,
    this.y, {
    this.isStartled = false,
    this.flipped = false,
    this.behind,
  });

  /// Null while the visitor is out of sight.
  final PixelArt? art;
  final int x;
  final int y;
  final bool isStartled;
  final bool flipped;

  /// Something that goes with it, such as an acorn it dropped.
  final Pose? behind;

  void draw(Canvas canvas) {
    behind?.draw(canvas);
    art?.draw(canvas, x, y, flipped: flipped);
    if (isStartled) surprise.draw(canvas, x + 8, y - 7);
  }
}

/// Pops up over a visitor when it is startled.
final surprise = PixelArt(const ['yy', 'yy', 'yy', '..', 'yy']);
