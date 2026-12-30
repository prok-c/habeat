import 'dart:ui';

import '../camp_time.dart';
import '../visitors/spot.dart';
import 'scene_layer.dart';

/// Where the person lives at camp. It stands to the left of the fire, in front
/// of the background.
abstract class Home implements SceneLayer {
  const Home();

  /// Where a visitor perches on it.
  Spot get roof;
}

class Tent extends Home {
  const Tent();

  @override
  Spot get roof => Spot.tentTop;

  @override
  void paint(Canvas canvas, SceneMoment now) {
    final (cloth, inside, edge) = switch (now.time) {
      CampTime.dawn => (0xFFD8665A, 0xFF45263A, 0xFFA0464A),
      CampTime.day => (0xFFE36A58, 0xFF54303F, 0xFFB04A48),
      CampTime.dusk => (0xFFC9574A, 0xFF3A1F33, 0xFF8F3A3F),
      CampTime.night => (0xFF8F4048, 0xFF241528, 0xFF662E3A),
    };
    for (var row = 0; row < 17; row++) {
      final y = 45 + row;
      dot(canvas, 38 - row, y, Color(cloth), row * 2 + 1);
      if (row > 5) {
        final half = (row - 5) ~/ 2;
        dot(canvas, 38 - half, y, Color(inside), half * 2 + 1);
      }
      dot(canvas, 38 + row, y, Color(edge));
    }
  }
}
