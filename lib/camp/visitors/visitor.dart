import 'dart:ui';

import '../../core/pixel_art.dart';
import '../../sound/sound_effects.dart';
import '../scene/scene_layer.dart';
import 'spot.dart';

/// How many visitors fit in the scene.
const maxAtCamp = 3;

/// An animal that comes to stay after a long enough streak, and leaves for a
/// moment when it is tapped.
///
/// To add one, extend this in a file of its own, list it in `all_visitors.dart`
/// and give its [name] a number of days in `game/progress.dart`.
abstract class Visitor {
  const Visitor();

  /// As in the game's `visitors`.
  String get name;

  /// Where it can be, best first. With [maxAtCamp] of them there is always a
  /// free one, whoever else is there.
  List<Spot> get spots;

  /// How it looks in its spot: 16 by 16.
  PixelArt resting(int tick, {required bool isDark});

  /// What it says when it is tapped.
  SoundEffect get sound;

  /// Its two steps when it runs or flies.
  List<PixelArt> get moving;

  /// Whether [moving] is drawn going to the right.
  bool get facesRight;

  /// Pixels it moves with each step, sideways and up.
  int get stride;
  int get climb => 0;

  /// How much higher every second step is.
  int get bounce => 0;

  /// Its name for people.
  String get label => name[0].toUpperCase() + name.substring(1);
}

/// Gives each visitor the best spot that is still free.
List<VisitorAtSpot> placeVisitors(Iterable<Visitor> visitors) {
  final free = {...Spot.values};
  return [
    for (final visitor in visitors.take(maxAtCamp))
      VisitorAtSpot(
        visitor,
        visitor.spots.firstWhere((spot) => free.remove(spot)),
      ),
  ];
}

/// Steps a visitor is startled for before it leaves.
const _startled = 4;

/// Steps it stays out of sight.
const _away = 16;

/// A visitor in the scene.
class VisitorAtSpot {
  const VisitorAtSpot(this.visitor, this.spot);

  final Visitor visitor;
  final Spot spot;

  int get _movingX => spot.x + (16 - visitor.moving.first.width) ~/ 2;

  /// Steps it takes to leave the scene.
  int get _steps {
    final distance = spot.leavesRight
        ? sceneWidth - _movingX
        : _movingX + visitor.moving.first.width;
    return (distance / visitor.stride).ceil();
  }

  /// Steps from the tap until it is back in its spot.
  int get outing => _startled + _steps + _away + _steps;

  /// How it looks at [tick]. Null [sinceTap] is a visitor nobody has tapped.
  Pose pose(int tick, int? sinceTap, {bool isDark = true}) {
    if (sinceTap == null || sinceTap >= outing) {
      return Pose(visitor.resting(tick, isDark: isDark), spot.x, spot.y);
    }
    if (sinceTap < _startled) {
      // Being tapped wakes one that sleeps by day.
      final up = sinceTap < 2;
      return Pose(
        visitor.resting(0, isDark: true),
        spot.x,
        up ? spot.y - 3 : spot.y,
        isStartled: up,
      );
    }
    final out = sinceTap - _startled;
    if (out < _steps) return _moving(out, toRight: spot.leavesRight);
    final back = outing - sinceTap;
    if (back <= _steps) return _moving(back, toRight: !spot.leavesRight);
    return const Pose(null, 0, 0);
  }

  Pose _moving(int distance, {required bool toRight}) {
    final art = visitor.moving[distance % 2];
    final side = spot.leavesRight ? 1 : -1;
    return Pose(
      art,
      _movingX + distance * visitor.stride * side,
      // Its feet stay on the same line, however tall the drawing is.
      spot.y +
          16 -
          art.height -
          distance * visitor.climb -
          distance % 2 * visitor.bounce,
      flipped: toRight != visitor.facesRight,
    );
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

  /// Null while the visitor is out of sight.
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

/// Pops up over a visitor when it is startled.
final surprise = PixelArt(const ['yy', 'yy', 'yy', '..', 'yy']);
