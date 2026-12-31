import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../camp_look.dart';
import '../camp_time.dart';
import 'home.dart';
import 'scene_layer.dart';
import 'tall_scene.dart';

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

/// The same for a tall scene.
class TallBackground extends StatelessWidget {
  const TallBackground(
    this.scene,
    this.time, {
    super.key,
    required this.home,
    required this.sky,
  });

  final TallScene scene;
  final CampTime time;
  final Home home;
  final Widget sky;

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      _Picture(scene.backdrop(time)),
      sky,
      CustomPaint(painter: _HomePainter(home, time, scene)),
    ],
  );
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
  const _HomePainter(this.home, this.time, [this.tall]);

  final Home home;
  final CampTime time;
  final TallScene? tall;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(
      size.width / sceneWidth,
      size.height / (tall?.height ?? sceneHeight),
    );
    final now = SceneMoment(0, time);
    if (tall?.homeOffset case (final right, final down)?) {
      canvas.translate(right + 0.0, down + 0.0);
      home.paintClose(canvas, now);
    } else {
      home.paint(canvas, now);
    }
  }

  @override
  bool shouldRepaint(_HomePainter old) =>
      home != old.home || time != old.time || tall != old.tall;
}
