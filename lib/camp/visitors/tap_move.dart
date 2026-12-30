import '../../core/pixel_art.dart';
import '../scene/scene_layer.dart';
import 'pose.dart';
import 'spot.dart';

/// What a visitor does when it is tapped.
abstract interface class TapMove {
  /// How many steps it takes, 8 a second.
  int steps(Spot spot);

  /// How it looks at a step, counted from 0.
  Pose pose(int step, Spot spot);
}

/// Runs or flies out of the scene, and comes back after a while.
class LeavesCamp implements TapMove {
  const LeavesCamp(
    this.moving, {
    required this.facesRight,
    required this.stride,
    this.climb = 0,
    this.bounce = 0,
  });

  /// Its two steps when it runs or flies.
  final List<PixelArt> moving;

  /// Whether [moving] is drawn going to the right.
  final bool facesRight;

  /// Pixels it moves with each step, sideways and up.
  final int stride;
  final int climb;

  /// How much higher every second step is.
  final int bounce;

  /// Steps it stays out of sight.
  static const _away = 16;

  int _x(Spot spot) => spot.x + (16 - moving.first.width) ~/ 2;

  /// Steps it takes to leave the scene.
  int _way(Spot spot) {
    final distance = spot.leavesRight
        ? sceneWidth - _x(spot)
        : _x(spot) + moving.first.width;
    return (distance / stride).ceil();
  }

  @override
  int steps(Spot spot) => _way(spot) * 2 + _away;

  @override
  Pose pose(int step, Spot spot) {
    final way = _way(spot);
    if (step < way) return _moving(step, spot, toRight: spot.leavesRight);
    final back = steps(spot) - step;
    if (back <= way) return _moving(back, spot, toRight: !spot.leavesRight);
    return const Pose(null, 0, 0);
  }

  Pose _moving(int distance, Spot spot, {required bool toRight}) {
    final art = moving[distance % 2];
    final side = spot.leavesRight ? 1 : -1;
    return Pose(
      art,
      _x(spot) + distance * stride * side,
      // Its feet stay on the same line, however tall the drawing is.
      spot.y + 16 - art.height - distance * climb - distance % 2 * bounce,
      flipped: toRight != facesRight,
    );
  }
}

/// Does something in its own spot.
class StaysInSpot implements TapMove {
  const StaysInSpot(this._steps, this._pose);

  final int _steps;
  final Pose Function(int step, Spot spot) _pose;

  @override
  int steps(Spot spot) => _steps;

  @override
  Pose pose(int step, Spot spot) => _pose(step, spot);
}
