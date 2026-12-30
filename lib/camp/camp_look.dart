import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'scene/home.dart';
import 'scene/terrain.dart';
import 'visitors/visitor.dart';

/// How the camp looks. Another one can take its place through
/// [campLookProvider].
class CampLook {
  const CampLook();

  Terrain get terrain => const Forest();

  Home get home => const Tent();

  /// How [visitor] looks at this camp. It keeps its name and its spots.
  Visitor lookOf(Visitor visitor) => visitor;

  /// Shown in the window about [visitor] once it has arrived.
  Widget? detailsOf(Visitor visitor) => null;

  /// Shown on the camp page below the visitors.
  Widget? get panel => null;
}

final campLookProvider = Provider<CampLook>((ref) => const CampLook());
