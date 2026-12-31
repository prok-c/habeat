/// What the camper does when it gets to a place.
enum PlaceMove {
  looksAround,
  sitsByFire,
  splashes,
  smellsFlowers,

  /// Only when the visitor of that place is at camp.
  greets,
}

/// A place the camper walks to.
class CampPlace {
  const CampPlace(
    this.x,
    this.y,
    this.next, {
    this.move = PlaceMove.looksAround,
    this.visitor,
    this.facesRight = true,
    this.isStop = true,
  });

  /// Where its feet are, in the scene's pixels.
  final int x;
  final int y;

  /// The places it can go from here.
  final List<String> next;

  final PlaceMove move;
  final String? visitor;
  final bool facesRight;

  /// Whether it goes there for the place itself, and not only passes by.
  final bool isStop;
}

/// Where the camper can walk in a scene.
class CampWays {
  const CampWays(this.places, {required this.roof});

  /// Only the front of a home whose door is there, for a scene without ways.
  CampWays.atDoor(int x, int y, {required int roof})
    : this({door: CampPlace(x, y, const [])}, roof: roof);

  /// The place in front of the home. Every scene has it.
  static const door = 'door';
  static const fire = 'fire';

  final Map<String, CampPlace> places;

  /// The row above the home, where its dreams rise from.
  final int roof;

  /// The places on the shortest way between two.
  List<String> way(String from, String to) {
    final ways = [
      [from],
    ];
    final seen = {from};
    while (ways.isNotEmpty) {
      final way = ways.removeAt(0);
      if (way.last == to) return way.sublist(1);
      for (final next in places[way.last]!.next) {
        if (seen.add(next)) ways.add([...way, next]);
      }
    }
    return const [];
  }
}

/// Between the tent and the fire of every wide scene.
const wideWays = CampWays({
  'door': CampPlace(38, 65, ['bush', 'fire']),
  'bush': CampPlace(27, 69, ['door']),
  'fire': CampPlace(49, 68, ['door'], move: PlaceMove.sitsByFire),
}, roof: 42);
