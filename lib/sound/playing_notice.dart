import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/phone.dart';

/// Tells the phone, and the person, that the app plays on with the screen off.
abstract interface class PlayingNotice {
  /// [sound] is what plays. Has to be called with the app open.
  void show(String sound);

  void hide();
}

class NoNotice implements PlayingNotice {
  const NoNotice();

  @override
  void show(String sound) {}

  @override
  void hide() {}
}

/// An Android foreground service, which shows the timer's notification. The
/// service only holds the app awake: the player does the playing.
class AndroidPlayingNotice implements PlayingNotice {
  AndroidPlayingNotice(this._phone);

  final Phone _phone;
  String? _shown;

  @override
  void show(String sound) {
    if (_shown == sound) return;
    _shown = sound;
    _call('holdSound', sound);
  }

  @override
  void hide() {
    if (_shown == null) return;
    _shown = null;
    _call('releaseSound');
  }

  Future<void> _call(String method, [String? sound]) async {
    try {
      await _phone.call<void>(method, sound);
    } on PlatformException catch (error) {
      // The sound still plays while the app is open.
      debugPrint('Playing notice failed: $error');
    }
  }
}

/// None unless the app sets one, so tests need no phone.
final playingNoticeProvider = Provider<PlayingNotice>(
  (ref) => const NoNotice(),
);
