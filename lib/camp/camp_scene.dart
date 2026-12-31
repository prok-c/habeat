import 'dart:async';
import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../sound/sound_effects.dart';
import 'camp_look.dart';
import 'camp_time.dart';
import 'scene/scene_background.dart';
import 'scene/scene_layer.dart';
import 'scene/sky.dart';
import 'scene/tall_scene.dart';
import 'visitors/visitor.dart';
import 'visitors/visitor_choice.dart';

/// The scene moves in steps, like an old game: 8 a second.
const _step = Duration(milliseconds: 125);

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
                time,
                height: sceneHeight,
                backgroundOf: (sky) => SceneBackground(time, sky: sky),
                sky: look.terrain.sky,
                ground: look.terrain.ground,
                skySound: look.terrain.skySound(time),
                visitors: visitors,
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
    required this.height,
    required this.backgroundOf,
    required this.sky,
    required this.ground,
    required this.skySound,
    required this.visitors,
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

  @override
  ConsumerState<_LiveScene> createState() => _LiveSceneState();
}

class _LiveSceneState extends ConsumerState<_LiveScene> {
  final _tick = ValueNotifier(0);
  final _taps = _Taps();
  Timer? _timer;
  late final _lifecycle = AppLifecycleListener(
    onHide: () => _timer?.cancel(),
    onShow: _run,
  );
  var _moving = false;

  @override
  void initState() {
    super.initState();
    _lifecycle;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Still under other screens, and for people who turn animations off.
    _moving =
        !MediaQuery.disableAnimationsOf(context) &&
        (ModalRoute.isCurrentOf(context) ?? true);
    _run();
  }

  void _run() {
    _timer?.cancel();
    if (_moving) _timer = Timer.periodic(_step, (_) => _tick.value++);
  }

  @override
  void dispose() {
    _timer?.cancel();
    _lifecycle.dispose();
    _tick.dispose();
    super.dispose();
  }

  void _tapVisitor(VisitorAtSpot placed) {
    final name = placed.visitor.name;
    final since = _tick.value - (_taps.visitors[name] ?? -placed.outing);
    if (!_moving || since < placed.outing) return;
    ref.read(soundsProvider).play(placed.visitor.sound);
    _taps.visitors[name] = _tick.value;
  }

  void _tapSky(Offset at) {
    if (!_moving) return;
    ref.read(soundsProvider).play(widget.skySound);
    _taps.sky
      ..removeWhere((tap) => _tick.value - tap.tick > skyTapSteps)
      ..add((tick: _tick.value, x: at.dx.floor(), y: at.dy.floor()));
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final pixel = constraints.maxWidth / sceneWidth;
      return Stack(
        fit: StackFit.expand,
        children: [
          widget.backgroundOf(
            RepaintBoundary(
              child: CustomPaint(painter: _SkyPainter(widget, _tick, _taps)),
            ),
          ),
          RepaintBoundary(
            child: CustomPaint(painter: _GroundPainter(widget, _tick, _taps)),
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
  _GroundPainter(super._camp, super._tick, super._taps);

  @override
  List<SceneLayer> get _layers => _camp.ground;

  @override
  void paint(Canvas canvas, Size size) {
    super.paint(canvas, size);
    final tick = _tick.value;
    for (final placed in _camp.visitors) {
      final tapped = _taps.visitors[placed.visitor.name];
      placed
          .pose(
            tick,
            tapped == null ? null : tick - tapped,
            isDark: _camp.time.isDark,
          )
          .draw(canvas);
    }
  }
}
