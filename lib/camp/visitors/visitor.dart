import '../../core/pixel_art.dart';
import '../../sound/sound_effects.dart';
import 'pose.dart';
import 'spot.dart';
import 'tap_move.dart';

/// How many visitors fit in the scene.
const maxAtCamp = 3;

/// An animal that comes to stay after a milestone, and has a move of its own for
/// when it is tapped.
///
/// To add one, extend this in a file of its own, list it in `all_visitors.dart`
/// and give its [name] a milestone in `game/progress.dart`.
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

  /// What it does when it is tapped.
  TapMove get move;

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

/// Steps a visitor is startled for before it makes its move.
const _startled = 4;

/// A visitor in the scene.
class VisitorAtSpot {
  const VisitorAtSpot(this.visitor, this.spot);

  final Visitor visitor;
  final Spot spot;

  /// Steps from the tap until it rests again.
  int get outing => _startled + visitor.move.steps(spot);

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
    return visitor.move.pose(sinceTap - _startled, spot);
  }
}
