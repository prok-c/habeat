import '../../core/pixel_art.dart';
import '../../sound/sound_effects.dart';
import '../scene/tall_scene.dart';
import '../scene/terrain.dart';
import 'pose.dart';
import 'spot.dart';
import 'tap_move.dart';

/// How many visitors fit in a wide scene.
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

  /// What it is like, in a sentence or two.
  String get about;

  /// Where it can be, best first. With [maxAtCamp] of them there is always a
  /// free one, whoever else is there.
  List<Spot> get spots;

  /// How it looks in its spot, always in the same size: 16 by 16, unless
  /// another look makes it larger.
  PixelArt resting(int tick, {required bool isDark});

  /// What it says when it is tapped.
  SoundEffect get sound;

  /// What it does when it is tapped.
  TapMove get move;

  /// Its name for people.
  String get label => name[0].toUpperCase() + name.substring(1);
}

/// Gives each visitor the best spot that is still free. [roof] is the top of the
/// home, and [terrain] knows where the other spots are.
List<VisitorAtSpot> placeVisitors(
  Iterable<Visitor> visitors, {
  Spot roof = Spot.tentTop,
  Terrain terrain = const Forest(),
}) {
  final free = {...Spot.values};
  return [
    for (final visitor in visitors.take(maxAtCamp))
      VisitorAtSpot(visitor, switch (visitor.spots.firstWhere(
        (spot) => free.remove(spot),
      )) {
        Spot.tentTop => roof,
        final spot => terrain.spotFor(spot),
      }),
  ];
}

/// Gives each visitor its own place in a tall scene, the farthest one first. The
/// one without a place gets the [roof], as it is in the wide scene.
List<VisitorAtSpot> placeInTall(
  Iterable<Visitor> visitors, {
  required Spot roof,
  required TallScene scene,
}) {
  final (right, down) = scene.homeOffset;
  final onHome = Spot(
    x: roof.x + right,
    y: roof.y + down,
    leavesRight: roof.leavesRight,
  );
  return [
    for (final visitor in visitors)
      VisitorAtSpot(visitor, scene.places[visitor.name] ?? onHome),
  ]..sort((a, b) => a.spot.y.compareTo(b.spot.y));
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
      final art = visitor.resting(tick, isDark: isDark);
      return Pose(art, spot.left(art), spot.top(art));
    }
    if (sinceTap < _startled) {
      // Being tapped wakes one that sleeps by day.
      final up = sinceTap < 2;
      final art = visitor.resting(0, isDark: true);
      return Pose(
        art,
        spot.left(art),
        up ? spot.top(art) - 3 : spot.top(art),
        isStartled: up,
      );
    }
    return visitor.move.pose(sinceTap - _startled, spot);
  }
}
