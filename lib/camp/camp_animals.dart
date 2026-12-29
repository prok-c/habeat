import 'dart:ui';

import 'camp_art.dart';

/// Steps an animal is startled for before it leaves.
const _startled = 4;

/// Steps it stays out of sight.
const _away = 16;

/// The animals at the campsite. Each arrives with a streak, named as in the
/// game's `visitors`, and leaves for a moment when tapped.
enum Animal {
  /// Sits on top of the tent and flies off to the left.
  owl(x: 31, y: 31, strideX: -4, strideY: -1, steps: 13),

  /// Stands by the trees and leaps behind them.
  stag(x: 4, y: 48, strideX: -4, strideY: 0, steps: 5),

  /// Sits by the fire and runs off to the right.
  fox(x: 78, y: 51, strideX: 5, strideY: 0, steps: 11);

  const Animal({
    required this.x,
    required this.y,
    required this.strideX,
    required this.strideY,
    required this.steps,
  });

  /// Where it stays, in the scene's pixels. Every resting drawing is 16 wide
  /// and 16 high.
  final int x;
  final int y;
  final int strideX;
  final int strideY;

  /// Steps it takes to leave the scene.
  final int steps;

  /// Steps from the tap until it is back in its place.
  int get outing => _startled + steps + _away + steps;

  /// How it looks at [tick]. Null [sinceTap] is an animal nobody has tapped.
  Pose pose(int tick, int? sinceTap, {bool isDark = true}) {
    if (sinceTap == null || sinceTap >= outing) {
      return Pose(_resting(tick, isDark), x, y);
    }
    if (sinceTap < _startled) {
      // Being tapped wakes a sleeping owl.
      final up = sinceTap < 2;
      return Pose(_resting(0, true), x, up ? y - 3 : y, isStartled: up);
    }
    final out = sinceTap - _startled;
    if (out < steps) return _moving(out);
    final back = outing - sinceTap;
    if (back <= steps) return _moving(back, returning: true);
    return const Pose(null, 0, 0);
  }

  PixelArt _resting(int tick, bool isDark) => switch (this) {
    owl => isDark && tick % 41 < 40 ? owlAwake : owlAsleep,
    stag =>
      tick % 45 == 44
          ? stagBlinking
          : tick % 70 >= 66
          ? stagListening
          : stagStanding,
    fox =>
      tick % 34 == 33
          ? foxBlinking
          : tick % 48 >= 40 && tick % 4 < 2
          ? foxWagging
          : foxSitting,
  };

  Pose _moving(int distance, {bool returning = false}) {
    final frame = distance % 2;
    final atX = x + distance * strideX;
    final atY = y + distance * strideY;
    return switch (this) {
      // Its wings reach 5 pixels further to each side.
      owl => Pose(owlFlying[frame], atX - 5, atY),
      stag => Pose(
        stagLeaping[frame],
        atX,
        atY - frame * 3,
        flipped: returning,
      ),
      // Running, it is lower than when it sits.
      fox => Pose(foxRunning[frame], atX, atY + 4, flipped: returning),
    };
  }
}

/// A drawing and its place in the scene.
class Pose {
  const Pose(
    this.art,
    this.x,
    this.y, {
    this.isStartled = false,
    this.flipped = false,
  });

  /// Null while the animal is out of sight.
  final PixelArt? art;
  final int x;
  final int y;
  final bool isStartled;
  final bool flipped;

  void draw(Canvas canvas) {
    art?.draw(canvas, x, y, flipped: flipped);
    if (isStartled) surprise.draw(canvas, x + 8, y - 7);
  }
}
