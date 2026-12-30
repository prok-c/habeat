import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../camp_look.dart';
import '../camp_time.dart';
import 'home.dart';
import 'scene_layer.dart';

/// What stands still in the scene: the terrain, and the home in front of it.
class SceneBackground extends ConsumerWidget {
  const SceneBackground(this.time, {super.key, this.sky});

  final CampTime time;

  /// Shown in the sky, behind the land and the home.
  final Widget? sky;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final look = ref.watch(campLookProvider);
    final land = look.terrain.land(time);
    return Stack(
      fit: StackFit.expand,
      children: [
        _Picture(look.terrain.backdrop(time)),
        ?sky,
        if (land != null) _Picture(land),
        CustomPaint(painter: _HomePainter(look.home, time)),
      ],
    );
  }
}

class _Picture extends StatelessWidget {
  const _Picture(this.image);

  final ImageProvider image;

  @override
  Widget build(BuildContext context) => Image(
    image: image,
    gaplessPlayback: true,
    fit: BoxFit.fill,
    filterQuality: FilterQuality.none,
    excludeFromSemantics: true,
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
