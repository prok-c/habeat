import 'package:flutter/widgets.dart';

import '../camp_time.dart';
import '../visitors/spot.dart';
import 'campfire.dart';
import 'scene_layer.dart';
import 'sky.dart';

/// A place drawn high enough to fill a phone. Whoever looks at it looks down
/// into it: what is lower in the scene is nearer.
abstract class TallScene {
  const TallScene();

  /// In the scene's pixels. It is as wide as every scene.
  int get height;

  /// How much has to be in view. Less sky shows on a phone that isn't as high,
  /// and on a higher one there is more of it.
  int get leastHeight;

  /// The picture under everything else.
  ImageProvider backdrop(CampTime time);

  /// What moves in the sky, behind the home.
  List<SceneLayer> get sky;

  /// What moves on the ground, behind the visitors.
  List<SceneLayer> get ground;

  /// How far the home is from its place in the wide scene.
  (int, int) get homeOffset;

  /// Where each visitor is, by name. There is room for all of them. One without
  /// a place of its own perches on the home.
  Map<String, Spot> get places;
}

/// The forest's clearing, with a pond that has room for more.
class ForestClearing extends TallScene {
  const ForestClearing();

  @override
  int get height => 216;

  @override
  int get leastHeight => 150;

  @override
  ImageProvider backdrop(CampTime time) =>
      AssetImage('assets/sprites/clearing_${time.name}.png');

  @override
  List<SceneLayer> get sky => const [
    Stars(places: _stars),
    Moved(Clouds(), 0, 10),
    Moved(Birds(), 0, 10),
  ];

  @override
  List<SceneLayer> get ground => const [
    Moved(Campfire(), 15, 71),
    Fireflies(places: _fireflies),
  ];

  @override
  (int, int) get homeOffset => (2, 65);

  @override
  Map<String, Spot> get places => const {
    'stag': Spot(x: 98, y: 89, leavesRight: true),
    'squirrel': Spot(x: 6, y: 96, leavesRight: false, floor: 116),
    'fox': Spot(x: 101, y: 132, leavesRight: true),
    'cat': Spot(x: 43, y: 138, leavesRight: false),
    'hedgehog': Spot(x: 10, y: 154, leavesRight: false),
    'elephant': Spot(x: 90, y: 162, leavesRight: true),
    'rabbit': Spot(x: 62, y: 182, leavesRight: true),
  };

  static const _stars = [
    (8, 24), (17, 31), (23, 12), (29, 38), (36, 27), (41, 8), (47, 33), //
    (52, 21), (58, 40), (63, 14), (69, 29), (79, 23), (85, 44),
    (88, 11), (93, 30), (113, 26), (118, 39), (122, 17), (126, 32), (12, 45),
    (34, 47), (55, 48), (110, 9), (5, 38), (77, 6),
  ];

  static const _fireflies = [
    (20, 118), (70, 106), (110, 120), (34, 164), (76, 178), (106, 150), //
    (54, 204),
  ];
}
