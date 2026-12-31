import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/step_timer.dart';
import '../me/camper_art.dart';
import '../me/camper_repository.dart';
import '../sound/sound_effects.dart';
import 'camp_look.dart';
import 'camp_time.dart';
import 'camper_walk.dart';
import 'scene/camp_ways.dart';
import 'scene/home.dart';
import 'scene/scene_background.dart';
import 'scene/scene_layer.dart';
import 'scene/sky.dart';
import 'scene/tall_scene.dart';
import 'visitors/visitor.dart';
import 'visitors/visitor_choice.dart';

/// The campsite at the top of a screen, reaching under the status bar.
class CampScene extends ConsumerWidget {
  const CampScene({super.key, required this.child});

  /// Shown over the sky.
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final time = ref.watch(campTimeProvider);
    final look = ref.watch(campLookProvider);
    // More can be at camp than fit here. The latest to arrive go first.
    final here = ref.watch(atCampProvider);
    final visitors = placeVisitors(
      here.skip(max(0, here.length - maxAtCamp)),
      roof: look.home.roof,
      terrain: look.terrain,
    );
    return ColoredBox(
      color: look.terrain.skyColor(time),
      child: SafeArea(
        bottom: false,
        child: Stack(
          children: [
            AspectRatio(
              aspectRatio: sceneWidth / sceneHeight,
              child: _LiveScene(
                key: ValueKey(look.terrain.runtimeType),
                time,
                height: sceneHeight,
                backgroundOf: (sky) => SceneBackground(time, sky: sky),
                sky: look.terrain.sky,
                ground: look.terrain.ground,
                skySound: look.terrain.skySound(time),
                visitors: visitors,
                home: look.home,
                ways: wideWays,
              ),
            ),
            Positioned(left: 20, right: 20, top: 12, child: child),
          ],
        ),
      ),
    );
  }
}

/// A tall scene, as wide as there is room. It stands on the bottom of its box,
/// so a lower box shows less of the sky, and a higher one more.
class TallCampScene extends ConsumerWidget {
  const TallCampScene(this.scene, {super.key});

  final TallScene scene;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final time = ref.watch(campTimeProvider);
    final look = ref.watch(campLookProvider);
    return ColoredBox(
      color: look.terrain.skyColor(time),
      child: ClipRect(
        child: OverflowBox(
          alignment: Alignment.bottomCenter,
          maxHeight: double.infinity,
          child: AspectRatio(
            aspectRatio: sceneWidth / scene.height,
            child: _LiveScene(
              key: ValueKey(scene.runtimeType),
              time,
              height: scene.height,
              backgroundOf: (sky) =>
                  TallBackground(scene, time, home: look.home, sky: sky),
              sky: scene.sky,
              ground: scene.ground,
              skySound: look.terrain.skySound(time),
              visitors: placeInTall(
                ref.watch(atCampProvider),
                roof: look.home.closeRoof,
                scene: scene,
              ),
              home: look.home,
              homeOffset: scene.homeOffset,
              ways: scene.ways,
            ),
          ),
        ),
      ),
    );
  }
}

class _LiveScene extends ConsumerStatefulWidget {
  const _LiveScene(
    this.time, {
    super.key,
    required this.height,
    required this.backgroundOf,
    required this.sky,
    required this.ground,
    required this.skySound,
    required this.visitors,
    required this.home,
    required this.ways,
    this.homeOffset,
  });

  final CampTime time;

  /// In the scene's pixels.
  final int height;

  /// What stands still, with what moves in the sky somewhere in it.
  final Widget Function(Widget sky) backgroundOf;
  final List<SceneLayer> sky;
  final List<SceneLayer> ground;
  final SoundEffect skySound;
  final List<VisitorAtSpot> visitors;
  final Home home;

  /// Where the camper walks.
  final CampWays ways;

  /// Only in a tall scene, where the home is seen from closer by.
  final (int, int)? homeOffset;

  /// Around the home, in the scene's pixels.
  Rect get homeArea {
    final (right, down) = homeOffset ?? (0, 0);
    final height = homeOffset == null ? 17.0 : 26.0;
    return Rect.fromLTRB(
      38 - height,
      62 - height,
      39 + height,
      64,
    ).shift(Offset(right + 0.0, down + 0.0));
  }

  @override
  ConsumerState<_LiveScene> createState() => _LiveSceneState();
}

class _LiveSceneState extends ConsumerState<_LiveScene> with StepTimer {
  final _taps = _Taps();
  late CamperWalk _walk = _newWalk();

  CamperWalk _newWalk() => CamperWalk(widget.ways, isAsleep: _isNight);

  bool get _isNight => widget.time == CampTime.night;

  @override
  void initState() {
    super.initState();
    ref.listenManual(questsDoneProvider, (before, now) {
      if (isMoving && before != null && now != null && now > before) {
        _walk.cheer();
      }
    });
  }

  @override
  void didUpdateWidget(_LiveScene old) {
    super.didUpdateWidget(old);
    // It can't be seen getting there.
    if (!isMoving && old.time != widget.time) _walk = _newWalk();
  }

  @override
  void onStep() => _walk.step(
    isNight: _isNight,
    visitors: {for (final placed in widget.visitors) placed.visitor.name},
  );

  /// Whether the tap was for the camper.
  bool _tapCamper(Offset at) {
    if (!isMoving || !_walk.isHit(at)) return false;
    ref.read(soundsProvider).play(SoundEffect.tap);
    _walk.tap();
    return true;
  }

  void _tapHome(Offset at) {
    if (!isMoving || _tapCamper(at)) return;
    ref.read(soundsProvider).play(SoundEffect.tap);
    _walk.knock();
  }

  void _tapVisitor(VisitorAtSpot placed) {
    final name = placed.visitor.name;
    final since = tick.value - (_taps.visitors[name] ?? -placed.outing);
    if (!isMoving || since < placed.outing) return;
    ref.read(soundsProvider).play(placed.visitor.sound);
    _taps.visitors[name] = tick.value;
  }

  void _tapSky(Offset at) {
    if (!isMoving || _tapCamper(at)) return;
    ref.read(soundsProvider).play(widget.skySound);
    _taps.sky
      ..removeWhere((tap) => tick.value - tap.tick > skyTapSteps)
      ..add((tick: tick.value, x: at.dx.floor(), y: at.dy.floor()));
  }

  @override
  Widget build(BuildContext context) {
    final camper = ref.watch(camperArtProvider);
    return LayoutBuilder(
      builder: (context, constraints) {
        final pixel = constraints.maxWidth / sceneWidth;
        return Stack(
          fit: StackFit.expand,
          children: [
            widget.backgroundOf(
              RepaintBoundary(
                child: CustomPaint(painter: _SkyPainter(widget, tick, _taps)),
              ),
            ),
            RepaintBoundary(
              child: CustomPaint(
                painter: _GroundPainter(widget, tick, _taps, _walk, camper),
              ),
            ),
            Semantics(
              button: true,
              label: 'Sky',
              child: GestureDetector(
                key: const ValueKey('sky'),
                behavior: HitTestBehavior.opaque,
                onTapUp: (tap) => _tapSky(tap.localPosition / pixel),
              ),
            ),
            if (camper != null)
              Positioned.fromRect(
                rect: Rect.fromPoints(
                  widget.homeArea.topLeft * pixel,
                  widget.homeArea.bottomRight * pixel,
                ),
                child: Semantics(
                  button: true,
                  label: 'Home',
                  child: GestureDetector(
                    key: const ValueKey('home'),
                    behavior: HitTestBehavior.opaque,
                    onTapUp: (tap) => _tapHome(
                      widget.homeArea.topLeft + tap.localPosition / pixel,
                    ),
                  ),
                ),
              ),
            for (final placed in widget.visitors)
              Positioned.fromRect(
                rect: _tapArea(placed, pixel),
                child: Semantics(
                  button: true,
                  label: placed.visitor.label,
                  child: GestureDetector(
                    key: ValueKey('visitor-${placed.visitor.name}'),
                    behavior: HitTestBehavior.opaque,
                    onTap: () => _tapVisitor(placed),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

/// A visitor in its spot and one pixel around it.
Rect _tapArea(VisitorAtSpot placed, double pixel) {
  final art = placed.visitor.resting(0, isDark: true);
  return Rect.fromLTWH(
    (placed.spot.left(art) - 1) * pixel,
    (placed.spot.top(art) - 1) * pixel,
    (art.width + 2) * pixel,
    (art.height + 2) * pixel,
  );
}

/// What was tapped, and at which step.
class _Taps {
  final visitors = <String, int>{};
  final sky = <SkyTap>[];
}

abstract class _ScenePainter extends CustomPainter {
  _ScenePainter(this._camp, this._tick, this._taps) : super(repaint: _tick);

  final _LiveScene _camp;
  final ValueNotifier<int> _tick;
  final _Taps _taps;

  List<SceneLayer> get _layers;

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..clipRect(Offset.zero & size)
      ..scale(size.width / sceneWidth, size.height / _camp.height);
    final now = SceneMoment(_tick.value, _camp.time, skyTaps: _taps.sky);
    for (final layer in _layers) {
      layer.paint(canvas, now);
    }
  }

  @override
  bool shouldRepaint(_ScenePainter old) => _camp != old._camp;
}

/// Behind the home.
class _SkyPainter extends _ScenePainter {
  _SkyPainter(super._camp, super._tick, super._taps);

  @override
  List<SceneLayer> get _layers => _camp.sky;
}

/// In front of the home, with the visitors.
class _GroundPainter extends _ScenePainter {
  _GroundPainter(
    super._camp,
    super._tick,
    super._taps,
    this._walk,
    this._camper,
  );

  final CamperWalk _walk;

  /// Null until the records are loaded.
  final CamperArt? _camper;

  @override
  List<SceneLayer> get _layers => _camp.ground;

  @override
  void paint(Canvas canvas, Size size) {
    super.paint(canvas, size);
    var isCamperDue = _camper != null;
    if (isCamperDue && _walk.isAsleep) _paintLight(canvas);
    for (final placed in _camp.visitors) {
      // Whoever is lower in the scene is nearer.
      if (isCamperDue && placed.spot.y + 16 > _walk.y) {
        _paintCamper(canvas);
        isCamperDue = false;
      }
      final tapped = _taps.visitors[placed.visitor.name];
      placed
          .pose(
            _tick.value,
            tapped == null ? null : _tick.value - tapped,
            isDark: _camp.time.isDark,
          )
          .draw(canvas);
    }
    if (isCamperDue) _paintCamper(canvas);
  }

  void _paintCamper(Canvas canvas) =>
      _walk.paint(canvas, _tick.value, _camper!, isDark: _camp.time.isDark);

  void _paintLight(Canvas canvas) {
    final (right, down) = _camp.homeOffset ?? (0, 0);
    canvas
      ..save()
      ..translate(right + 0.0, down + 0.0);
    _camp.home.paintLight(
      canvas,
      SceneMoment(_tick.value, _camp.time),
      isClose: _camp.homeOffset != null,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_GroundPainter old) =>
      super.shouldRepaint(old) || _camper != old._camper || _walk != old._walk;
}
