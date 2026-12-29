import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../game/progress_provider.dart';
import 'camp_art.dart';
import 'camp_time.dart';

/// The size of the scene in its own pixels.
const _scene = Size(130, 72);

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
    final arrived = {...?ref.watch(progressProvider)?.arrivedVisitors};
    return ColoredBox(
      color: time.sky,
      child: SafeArea(
        bottom: false,
        child: Stack(
          children: [
            AspectRatio(
              aspectRatio: _scene.aspectRatio,
              child: _LiveScene(
                time,
                hasOwl: arrived.contains('owl'),
                hasStag: arrived.contains('stag'),
              ),
            ),
            Positioned(left: 20, right: 20, top: 12, child: child),
          ],
        ),
      ),
    );
  }
}

class _LiveScene extends StatefulWidget {
  const _LiveScene(this.time, {required this.hasOwl, required this.hasStag});

  final CampTime time;
  final bool hasOwl;
  final bool hasStag;

  @override
  State<_LiveScene> createState() => _LiveSceneState();
}

class _LiveSceneState extends State<_LiveScene> {
  final _tick = ValueNotifier(0);
  int? _startledAt;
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

  void _startle() {
    final since = _startledAt;
    if (!_moving || since != null && _tick.value - since < FoxPose.outing) {
      return;
    }
    _startledAt = _tick.value;
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final pixel = constraints.maxWidth / _scene.width;
      return Stack(
        fit: StackFit.expand,
        children: [
          Image(
            image: AssetImage('assets/sprites/scene_${widget.time.name}.png'),
            gaplessPlayback: true,
            fit: BoxFit.fill,
            filterQuality: FilterQuality.none,
            excludeFromSemantics: true,
          ),
          RepaintBoundary(
            child: CustomPaint(
              painter: _ScenePainter(widget, _tick, () => _startledAt),
            ),
          ),
          Positioned(
            left: (FoxPose.home - 1) * pixel,
            top: (FoxPose.ground - 17) * pixel,
            width: 18 * pixel,
            height: 18 * pixel,
            child: Semantics(
              button: true,
              label: 'Fox',
              child: GestureDetector(
                key: const ValueKey('fox'),
                behavior: HitTestBehavior.opaque,
                onTap: _startle,
              ),
            ),
          ),
        ],
      );
    },
  );
}

/// What the fox is doing, in steps since it was tapped.
@immutable
class FoxPose {
  const FoxPose(this.art, this.x, {this.lift = 0, this.flipped = false});

  /// Null [sinceTap] is a fox nobody has tapped yet.
  factory FoxPose.at(int tick, int? sinceTap) {
    if (sinceTap == null || sinceTap >= outing) {
      return FoxPose(
        tick % 34 == 33
            ? foxBlinking
            : tick % 48 >= 40 && tick % 4 < 2
            ? foxWagging
            : foxSitting,
        home,
      );
    }
    if (sinceTap < _startled) {
      return FoxPose(foxSitting, home, lift: sinceTap < 2 ? 3 : 0);
    }
    final running = foxRunning[sinceTap % 2];
    final out = sinceTap - _startled;
    if (out < _run) return FoxPose(running, home + out * _stride);
    final back = outing - sinceTap;
    if (back <= _run) {
      return FoxPose(running, home + back * _stride, flipped: true);
    }
    return const FoxPose(null, 0);
  }

  static const home = 78;
  static const ground = 67;
  static const _startled = 4;
  static const _stride = 5;

  /// Steps it takes to leave the scene.
  static const _run = 11;
  static const _away = 16;

  /// Steps from the tap until it sits by the fire again.
  static const outing = _startled + _run + _away + _run;

  /// Null while it is out of sight.
  final PixelArt? art;
  final int x;
  final int lift;
  final bool flipped;

  bool get isStartled => lift > 0;
}

class _ScenePainter extends CustomPainter {
  _ScenePainter(this._camp, this._tick, this._startledAt)
    : super(repaint: _tick);

  final _LiveScene _camp;
  final ValueNotifier<int> _tick;
  final int? Function() _startledAt;

  static const _stars = [
    (54, 14), (54, 16), (55, 22), (57, 14), (59, 21), (60, 18), (61, 22), //
    (65, 17), (69, 25), (72, 18), (74, 20), (79, 14), (79, 25), (89, 15),
    (110, 19), (112, 16), (115, 20), (117, 14), (119, 26), (122, 20),
    (128, 23), (12, 17), (21, 24), (30, 15), (38, 21), (45, 26), (6, 26),
  ];
  static const _fireflies = [(12, 55), (25, 64), (100, 60), (115, 55)];

  static const _bright = Color(0xFFFFF1D6);
  static const _dim = Color(0xFFB9A9CF);
  static const _faint = Color(0xFF7A6796);

  final _paint = Paint()..isAntiAlias = false;

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..clipRect(Offset.zero & size)
      ..scale(size.width / _scene.width, size.height / _scene.height);
    final tick = _tick.value;
    void dot(int x, int y, Color color, [int width = 1]) => canvas.drawRect(
      Rect.fromLTWH(x + 0.0, y + 0.0, width + 0.0, 1),
      _paint..color = color,
    );

    if (_camp.time.isDark) {
      _drawStars(dot, tick);
    } else {
      _drawClouds(canvas, tick);
    }

    final flicker = tick ~/ 2;
    // Daylight hides the glow of the fire.
    if (_camp.time != CampTime.day) {
      _glow(dot, 15 + flicker % 2, const Color(0xFF7A6A30));
      _glow(dot, 8 + flicker * 3 % 5 ~/ 2, const Color(0xFFB98A36));
    }
    // The owl sits on top of the tent, and sleeps by day.
    if (_camp.hasOwl) {
      final awake = _camp.time.isDark && tick % 41 < 40;
      (awake ? owlAwake : owlAsleep).draw(canvas, 31, 31);
    }
    if (_camp.hasStag) {
      final stag = tick % 45 == 44
          ? stagBlinking
          : tick % 70 >= 66
          ? stagListening
          : stagStanding;
      stag.draw(canvas, 4, 48);
    }
    fireFrames[flicker % fireFrames.length].draw(canvas, 57, 51);
    if (tick > 0) {
      for (var i = 0; i < 3; i++) {
        final age = (tick + i * 7) % 21;
        if (age < 13) {
          dot(
            63 + i * 2 + (age ~/ 3 + i) % 3 - 1,
            50 - age,
            age < 7 ? const Color(0xFFFFD35C) : const Color(0xFFE8443A),
          );
        }
      }
    }

    for (final (i, (x, y)) in _fireflies.indexed) {
      if (!_camp.time.isDark) break;
      final phase = (tick + i * 17) % 56;
      if (phase > 26) continue;
      dot(
        x + phase ~/ 5,
        y - [0, 1, 2, 1, 0, 1][phase ~/ 5],
        phase % 8 < 5 ? const Color(0xFFE6F58A) : const Color(0xFF8FA84E),
      );
    }

    final startledAt = _startledAt();
    final fox = FoxPose.at(tick, startledAt == null ? null : tick - startledAt);
    final art = fox.art;
    if (art == null) return;
    art.draw(
      canvas,
      fox.x,
      FoxPose.ground - art.rows.length - fox.lift,
      flipped: fox.flipped,
    );
    if (fox.isStartled) surprise.draw(canvas, fox.x + 9, 41);
  }

  void _drawStars(
    void Function(int x, int y, Color color, [int width]) dot,
    int tick,
  ) {
    for (final (i, (x, y)) in _stars.indexed) {
      // Each star keeps its own time, so they never blink together.
      final phase = (tick + i * 13) % (24 + i % 5 * 6);
      dot(
        x,
        y,
        phase < 3
            ? _faint
            : phase < 6 || i % 3 == 0
            ? _dim
            : _bright,
      );
    }

    // A shooting star every 15 seconds or so.
    final shot = tick % 120 - 60;
    if (shot >= 0 && shot < 9) {
      final from = 14 + tick ~/ 120 * 23 % 50;
      for (var tail = 0; tail < 4 && tail <= shot; tail++) {
        dot(
          from + (shot - tail) * 3,
          15 + shot - tail,
          [_bright, _dim, _dim, _faint][tail],
          2,
        );
      }
    }
  }

  /// Clouds cross the sky in a few minutes.
  void _drawClouds(Canvas canvas, int tick) {
    for (final (i, (x, y)) in const [(20, 24), (76, 29), (128, 22)].indexed) {
      final cloud = clouds[i % clouds.length];
      cloud.draw(canvas, (x + tick ~/ 12) % 160 - 20, y);
    }
  }

  /// A flat oval of firelight on the grass.
  void _glow(
    void Function(int x, int y, Color color, [int width]) dot,
    int radius,
    Color color,
  ) {
    final height = radius ~/ 4;
    for (var y = -height; y <= height; y++) {
      final across = y.abs() / (height + 0.5);
      final half = (radius * (1 - across * across)).round();
      dot(65 - half, 65 + y, color, half * 2 + 1);
    }
  }

  @override
  bool shouldRepaint(_ScenePainter old) => _camp != old._camp;
}
