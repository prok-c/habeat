import 'dart:math';
import 'dart:ui';

import '../core/pixel_art.dart';
import '../me/camper_art.dart';
import 'scene/camp_ways.dart';
import 'scene/scene_layer.dart';
import 'visitors/pose.dart';

enum _Act { none, waves, cheers, sits, splashes, looks }

/// Where the camper is and what it is doing, one step after another.
///
/// By day it wanders about the camp. At night it sleeps in its home, and comes
/// out for a while when somebody taps it.
class CamperWalk {
  CamperWalk(this.ways, {this._isAsleep = false, Random? random})
    : _random = random ?? Random();

  /// Steps it stays up after being woken at night.
  static const _staysUp = 70;

  final CampWays ways;
  final Random _random;

  late Offset _feet = _spot(CampWays.door);
  var _at = CampWays.door;
  var _way = <String>[];
  var _view = CamperView.front;
  var _toLeft = false;
  var _isRunning = false;

  /// It says hello when the camp opens.
  var _act = _Act.waves;
  var _wait = 20;

  bool _isAsleep;
  var _awakeFor = 0;
  final _marks = <_Mark>[];

  bool get isAsleep => _isAsleep;

  /// Where its feet are.
  int get x => _feet.dx.round();
  int get y => _feet.dy.round();

  Offset _spot(String name) {
    final place = ways.places[name]!;
    return Offset(place.x + 0.0, place.y + 0.0);
  }

  bool isHit(Offset at) =>
      !_isAsleep && Rect.fromLTRB(-10, -22, 10, 3).shift(_feet).contains(at);

  void step({required bool isNight, Set<String> visitors = const {}}) {
    _marks.removeWhere((mark) => ++mark.age > 14);
    if (_isAsleep) {
      if (!isNight) _getUp();
      return;
    }
    if (_awakeFor > 0) _awakeFor--;
    if (_way.isNotEmpty) return _walk(visitors);
    if (_wait > 0) {
      _wait--;
      return;
    }
    _act = _Act.none;
    if (isNight && _awakeFor == 0) {
      _at == CampWays.door ? _isAsleep = true : _goTo(CampWays.door);
      return;
    }
    final stops = [
      for (final MapEntry(key: name, value: place) in ways.places.entries)
        if (place.isStop && name != _at) name,
    ];
    if (stops.isEmpty) {
      // It has nowhere to go, but can still say hello.
      _wait = 40 + _random.nextInt(40);
      if (_random.nextInt(3) == 0) _act = _Act.waves;
      return;
    }
    _goTo(stops[_random.nextInt(stops.length)]);
  }

  /// It waves back, or comes running out of its home.
  void tap() {
    if (_isAsleep) return wake();
    _stop();
    _act = _Act.waves;
    _wait = 18;
    _mark(_heart, 0, -24);
  }

  /// A tap on the home calls it back, or wakes it.
  void knock() => _isAsleep ? wake() : _goTo(CampWays.door);

  void wake() {
    _isAsleep = false;
    _awakeFor = _staysUp;
    _mark(surprise, 0, -26);
    if (ways.places.containsKey(CampWays.fire)) {
      _isRunning = true;
      _goTo(CampWays.fire);
    } else {
      _act = _Act.waves;
      _wait = _staysUp;
    }
  }

  /// A quest is done.
  void cheer() {
    if (_isAsleep) wake();
    _stop();
    _act = _Act.cheers;
    _wait = 22;
    _mark(_star, -12, -24);
    _mark(_star, 0, -28);
    _mark(_star, 12, -24);
  }

  void _getUp() {
    _isAsleep = false;
    _act = _Act.waves;
    _wait = 12;
  }

  void _goTo(String place) {
    _act = _Act.none;
    _wait = 0;
    // It may have stopped between two places.
    _way = [if (_feet != _spot(_at)) _at, ...ways.way(_at, place)];
  }

  /// Stops where it is, and goes on from the nearer end of its way.
  void _stop() {
    double distance(String place) => (_spot(place) - _feet).distance;
    if (_way.isNotEmpty && distance(_way.first) < distance(_at)) {
      _at = _way.first;
    }
    _way = [];
    _isRunning = false;
    _view = CamperView.front;
  }

  void _walk(Set<String> visitors) {
    final left = _spot(_way.first) - _feet;
    final pace = _isRunning ? 3.0 : 1.0;
    if (left.distance <= pace) {
      _at = _way.removeAt(0);
      _feet = _spot(_at);
      if (_way.isEmpty) _arrive(visitors);
      return;
    }
    _view = left.dx.abs() * 1.1 >= left.dy.abs()
        ? CamperView.side
        : left.dy > 0
        ? CamperView.front
        : CamperView.back;
    _toLeft = left.dx < 0;
    _feet += left / left.distance * pace;
  }

  void _arrive(Set<String> visitors) {
    _isRunning = false;
    _view = CamperView.front;
    _wait = 14 + _random.nextInt(14);
    final place = ways.places[_at]!;
    final act = switch (place.move) {
      PlaceMove.sitsByFire => _Act.sits,
      PlaceMove.splashes => _Act.splashes,
      PlaceMove.smellsFlowers => _Act.looks,
      PlaceMove.greets when visitors.contains(place.visitor) => _Act.looks,
      _ => _Act.none,
    };
    if (act == _Act.none) return;
    _act = act;
    _view = CamperView.side;
    _toLeft = !place.facesRight;
    _wait = act == _Act.sits ? 52 : 26;
    if (act == _Act.looks) _mark(_heart, _toLeft ? -9 : 9, -20);
  }

  void _mark(PixelArt art, int x, int y) => _marks.add(_Mark(art, x, y));

  void paint(Canvas canvas, int tick, CamperArt art, {required bool isDark}) {
    if (_isAsleep) return _paintDream(canvas, tick);
    final isWalking = _way.isNotEmpty;
    final cheers = _act == _Act.cheers;
    final hop = cheers ? const [0, 3, 5, 3][tick % 4] : 0;
    final drawing = art.draw(
      _view,
      step: isWalking ? 1 + (_isRunning ? tick : tick ~/ 2) % 2 : 0,
      pose: isWalking
          ? CamperPose.standing
          : switch (_act) {
              _Act.sits => CamperPose.sitting,
              _Act.waves || _Act.cheers => CamperPose.waving,
              _ when tick % 30 == 29 => CamperPose.blinking,
              _ => CamperPose.standing,
            },
      withLantern: isDark && art.camper.hasLantern,
    );
    drawing.draw(
      canvas,
      x - CamperArt.width ~/ 2,
      y - CamperArt.height - hop + 1,
      flipped: _view == CamperView.side && _toLeft,
    );
    if (!isWalking) {
      if (_act == _Act.sits) _paintMarshmallow(canvas, tick);
      if (_act == _Act.splashes) _paintSplash(canvas, tick);
    }
    for (final mark in _marks) {
      mark.art.draw(canvas, x + mark.x - 2, y + mark.y - mark.age ~/ 2);
    }
  }

  void _paintMarshmallow(Canvas canvas, int tick) {
    final (side, back) = _toLeft ? (-1, -1) : (1, 0);
    for (var i = 0; i < 7; i++) {
      dot(canvas, x + side * (5 + i) + back, y - 6 - i, _stick);
    }
    final color = tick % 40 < 24 ? _marshmallow : _toasted;
    for (var row = 0; row < 3; row++) {
      dot(canvas, x + (_toLeft ? -14 : 11), y - 15 + row, color, 3);
    }
  }

  void _paintSplash(Canvas canvas, int tick) {
    if (tick % 6 >= 3) return;
    for (final (right, up) in const [(10, 3), (13, 5), (15, 2)]) {
      dot(
        canvas,
        x + (_toLeft ? -right : right),
        y - up - tick % 3,
        const Color(0xFF89E0FF),
      );
    }
  }

  /// Small letters z rise from the home.
  void _paintDream(Canvas canvas, int tick) {
    for (var i = 0; i < 3; i++) {
      final age = (tick + i * 11) % 33;
      if (age >= 26) continue;
      final size = age > 13 ? 5 : 3;
      final left = (x + 5 + age / 3 + sin(age / 4) * 2).round();
      final top = (ways.roof - age * 0.8).round();
      dot(canvas, left, top, _dream, size);
      dot(canvas, left, top + size - 1, _dream, size);
      for (var row = 1; row < size - 1; row++) {
        dot(canvas, left + size - 1 - row, top + row, _dream);
      }
    }
  }
}

/// Something that rises from the camper for a moment, such as a heart.
class _Mark {
  _Mark(this.art, this.x, this.y);

  final PixelArt art;
  final int x;
  final int y;
  var age = 0;
}

const _dream = Color(0xFFFFF1D6);
const _stick = Color(0xFFC9A26B);
const _marshmallow = Color(0xFFFFF1D6);
const _toasted = Color(0xFFE0A860);

final _heart = PixelArt(const ['.p.p.', 'ppppp', 'ppppp', '.ppp.', '..p..']);
final _star = PixelArt(const ['..y..', '.yyy.', 'yyyyy', '.yyy.', '..y..']);
