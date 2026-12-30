import 'dart:async';

import 'package:habeat/focus/focus_alerts.dart';
import 'package:habeat/focus/focus_models.dart';

/// Remembers what the timer would show and ring.
class FakeAlerts implements FocusAlerts {
  FakeAlerts(this._now);

  final DateTime Function() _now;
  List<FocusAlert> upcoming = [];
  String? quest;
  List<FocusTap> taps = [];
  final _tapped = StreamController<void>.broadcast();

  void tap(FocusTap tap) {
    taps.add(tap);
    _tapped.add(null);
  }

  var isAllowed = true;
  var onTime = true;

  @override
  Future<bool> allow() async => isAllowed;

  @override
  Future<bool> areOnTime() async => onTime;

  @override
  Future<void> askToBeOnTime() async => onTime = true;

  @override
  Future<void> follow(FocusRun? run, {String? quest}) async {
    upcoming = FocusAlert.of(run, _now());
    this.quest = quest;
  }

  @override
  Future<List<FocusTap>> takeTaps() async {
    final taken = taps;
    taps = [];
    return taken;
  }

  @override
  Stream<void> get tapped => _tapped.stream;
}
