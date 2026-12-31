import 'package:flutter/widgets.dart';

import '../../sound/sound_effects.dart';
import '../camp_time.dart';
import '../visitors/spot.dart';
import 'campfire.dart';
import 'scene_layer.dart';
import 'sky.dart';
import 'tall_scene.dart';

/// The place where the camp is. The home and the visitors are put into it.
abstract class Terrain {
  const Terrain();

  /// The top of the sky, which goes on under the status bar.
  Color skyColor(CampTime time);

  /// The picture under everything else.
  ImageProvider backdrop(CampTime time);

  /// What stands in front of what moves in the sky, if [backdrop] doesn't have it already.
  ImageProvider? land(CampTime time) => null;

  /// What moves in the sky, behind the home.
  List<SceneLayer> get sky => const [Stars(), Clouds(), Birds()];

  /// What moves in front of the home.
  List<SceneLayer> get ground => const [Campfire(), Fireflies()];

  /// What a tap on the sky sounds like.
  SoundEffect skySound(CampTime time) =>
      time == CampTime.day ? SoundEffect.birds : SoundEffect.star;

  /// Where a visitor that likes [spot] is. Not every place has treetops.
  Spot spotFor(Spot spot) => spot;

  /// The same place high enough to fill the camp page. Without one, the page has
  /// the wide scene at the top.
  TallScene? get tall => null;
}

/// The clearing between the pines.
class Forest extends Terrain {
  const Forest();

  @override
  Color skyColor(CampTime time) => time.sky;

  @override
  ImageProvider backdrop(CampTime time) =>
      AssetImage('assets/sprites/scene_${time.name}.png');

  @override
  TallScene get tall => const ForestClearing();
}
