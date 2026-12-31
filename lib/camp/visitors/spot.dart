import 'dart:math';

import '../../core/pixel_art.dart';
import '../scene/scene_layer.dart';

/// A place where a visitor can be. It has room for one 16 by 16 drawing. A
/// larger one stands on the same ground and reaches over its neighbors.
class Spot {
  const Spot({
    required this.x,
    required this.y,
    required this.leavesRight,
    this.floor = 66,
  });

  static const fireside = Spot(x: 78, y: 51, leavesRight: true);
  static const trees = Spot(x: 4, y: 48, leavesRight: false);
  static const meadow = Spot(x: 103, y: 53, leavesRight: true);

  /// The top of the home. Homes of another height have a spot of their own,
  /// which takes the place of this one.
  static const tentTop = Spot(x: 31, y: 31, leavesRight: false);
  static const rightTreetop = Spot(x: 96, y: 26, leavesRight: true);
  static const leftTreetop = Spot(x: 10, y: 26, leavesRight: false);

  static const values = [
    fireside,
    trees,
    meadow,
    tentTop,
    rightTreetop,
    leftTreetop,
  ];

  /// The top left corner, in the scene's pixels.
  final int x;
  final int y;

  /// The side of the scene that is the shorter way out.
  final bool leavesRight;

  /// The row on which something dropped from here comes to lie.
  final int floor;

  /// Where the top left corner of [art] goes, so that it stands on the ground
  /// and stays inside the scene.
  int left(PixelArt art) => min(x, sceneWidth - art.width);
  int top(PixelArt art) => y + 16 - art.height;
}
