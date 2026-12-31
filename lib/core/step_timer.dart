import 'dart:async';

import 'package:flutter/widgets.dart';

/// Moves a drawing in steps, like an old game: 8 a second.
///
/// It stands still under other screens, while the app is hidden, and for people
/// who turn animations off.
mixin StepTimer<T extends StatefulWidget> on State<T> {
  final tick = ValueNotifier(0);
  Timer? _timer;
  late final AppLifecycleListener _lifecycle;
  var _moving = false;

  bool get isMoving => _moving;

  /// Called at each step, before [tick] goes on.
  void onStep() {}

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(
      onHide: () => _timer?.cancel(),
      onShow: _run,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _moving =
        !MediaQuery.disableAnimationsOf(context) &&
        (ModalRoute.isCurrentOf(context) ?? true);
    _run();
  }

  void _run() {
    _timer?.cancel();
    if (!_moving) return;
    _timer = Timer.periodic(const Duration(milliseconds: 125), (_) {
      onStep();
      tick.value++;
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _lifecycle.dispose();
    tick.dispose();
    super.dispose();
  }
}
