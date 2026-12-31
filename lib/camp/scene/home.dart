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

  /// As in a tall scene, which shows it from closer by. It stands on the same
  /// ground as in [paint], and can be larger.
  void paintClose(Canvas canvas, SceneMoment now) => paint(canvas, now);

  /// Where a visitor perches on it in a tall scene.
  Spot get closeRoof => roof;
}

class Tent extends Home {
  const Tent();

  @override
  Spot get roof => Spot.tentTop;

  @override
  Spot get closeRoof => const Spot(x: 31, y: 22, leavesRight: false);

  @override
  void paint(Canvas canvas, SceneMoment now) => _paint(canvas, now, 17);

  @override
  void paintClose(Canvas canvas, SceneMoment now) => _paint(canvas, now, 26);

  void _paint(Canvas canvas, SceneMoment now, int height) {
    final (cloth, inside, edge) = switch (now.time) {
      CampTime.dawn => (0xFFD8665A, 0xFF45263A, 0xFFA0464A),
      CampTime.day => (0xFFE36A58, 0xFF54303F, 0xFFB04A48),
      CampTime.dusk => (0xFFC9574A, 0xFF3A1F33, 0xFF8F3A3F),
      CampTime.night => (0xFF8F4048, 0xFF241528, 0xFF662E3A),
    };
    for (var row = 0; row < height; row++) {
      final y = 62 - height + row;
      dot(canvas, 38 - row, y, Color(cloth), row * 2 + 1);
      if (row > height ~/ 3) {
        final half = (row - height ~/ 3) ~/ 2;
        dot(canvas, 38 - half, y, Color(inside), half * 2 + 1);
      }
      dot(canvas, 38 + row - height ~/ 20, y, Color(edge), height ~/ 20 + 1);
    }
  }
}
