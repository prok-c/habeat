import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Tells the phone, and the person, that the app plays on with the screen off.
abstract interface class PlayingNotice {
  /// [sound] is what plays, until [end]. Has to be called with the app open.
  void show(String sound, DateTime end);

  void hide();
}

class NoNotice implements PlayingNotice {
  const NoNotice();

  @override
  void show(String sound, DateTime end) {}

  @override
  void hide() {}
}

/// An Android foreground service, with the quiet notification that belongs to
/// it. The service only holds the app awake: the player does the playing.
class AndroidPlayingNotice implements PlayingNotice {
  final _plugin = FlutterLocalNotificationsPlugin();

  /// Apart from the timer's alerts, which are 1 and 2.
  static const _id = 3;

  (String, DateTime)? _shown;
  Future<void> _last = Future.value();

  AndroidFlutterLocalNotificationsPlugin? get _android => _plugin
      .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >();

  @override
  void show(String sound, DateTime end) {
    if (_shown == (sound, end)) return;
    _shown = (sound, end);
    _next(
      () async => _android?.startForegroundService(
        id: _id,
        title: 'Focus time',
        body: '$sound is playing',
        // If Android ends the app, the sound is gone, so the notice stays gone.
        startType: AndroidServiceStartType.startNotSticky,
        foregroundServiceTypes: {
          AndroidServiceForegroundType.foregroundServiceTypeMediaPlayback,
        },
        notificationDetails: AndroidNotificationDetails(
          'focus_sound',
          'Sound during focus',
          channelDescription: 'Shown while a background sound plays',
          icon: 'ic_stat_fire',
          importance: Importance.low,
          priority: Priority.low,
          category: AndroidNotificationCategory.transport,
          visibility: NotificationVisibility.public,
          playSound: false,
          enableVibration: false,
          ongoing: true,
          autoCancel: false,
          onlyAlertOnce: true,
          when: end.millisecondsSinceEpoch,
          usesChronometer: true,
          chronometerCountDown: true,
        ),
      ),
    );
  }

  @override
  void hide() {
    if (_shown == null) return;
    _shown = null;
    _next(() async => _android?.stopForegroundService());
  }

  /// One at a time, so that quick changes end up in the right order.
  void _next(Future<void> Function() step) => _last = _last.then((_) async {
    try {
      await step();
    } on PlatformException catch (error) {
      // The sound still plays while the app is open.
      debugPrint('Playing notice failed: $error');
    }
  });
}

/// None unless the app sets one, so tests need no phone.
final playingNoticeProvider = Provider<PlayingNotice>(
  (ref) => const NoNotice(),
);
