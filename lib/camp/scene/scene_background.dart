import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../camp_look.dart';
import '../camp_time.dart';
import 'home.dart';
import 'scene_layer.dart';

/// What stands still in the scene: the landscape, and the home in front of it.
class SceneBackground extends ConsumerWidget {
  const SceneBackground(this.time, {super.key});

  final CampTime time;

  @override
  Widget build(BuildContext context, WidgetRef ref) => CustomPaint(
    foregroundPainter: _HomePainter(ref.watch(campLookProvider).home, time),
    child: Image(
      image: AssetImage('assets/sprites/scene_${time.name}.png'),
      gaplessPlayback: true,
      fit: BoxFit.fill,
      filterQuality: FilterQuality.none,
      excludeFromSemantics: true,
    ),
  );
}

class _HomePainter extends CustomPainter {
  const _HomePainter(this.home, this.time);

  final Home home;
  final CampTime time;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / sceneWidth, size.height / sceneHeight);
    home.paint(canvas, SceneMoment(0, time));
  }

  @override
  bool shouldRepaint(_HomePainter old) => home != old.home || time != old.time;
}
