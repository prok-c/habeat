import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:habeat/account/account.dart';
import 'package:habeat/app.dart';
import 'package:habeat/camp/camp_time.dart';
import 'package:habeat/core/today.dart';
import 'package:habeat/data/doc_store.dart';
import 'package:habeat/focus/focus_alerts.dart';
import 'package:habeat/data/json_file.dart';
import 'package:habeat/focus/focus_models.dart';
import 'package:habeat/focus/focus_repository.dart';
import 'package:habeat/guide/guide_seen.dart';
import 'package:habeat/sound/playing_notice.dart';
import 'package:habeat/sound/sound_effects.dart';
import 'package:habeat/sound/sound_player.dart';
import 'package:habeat/sound/sound_settings.dart';
import 'package:material_ui/material_ui.dart';

class _FakePlayer implements SoundPlayer {
  final played = <SoundEffect>[];
  Track? track;
  double loudness = 0;

  @override
  void play(SoundEffect effect, double loudness) => played.add(effect);

  @override
  void setBackground(Track? track, double loudness) {
    this.track = track;
    this.loudness = loudness;
  }
}

class _FakeNotice implements PlayingNotice {
  String? sound;

  @override
  void show(String sound) => this.sound = sound;

  @override
  void hide() => sound = null;
}

class _NoAlerts implements FocusAlerts {
  @override
  Future<bool> allow() async => true;

  @override
  Future<bool> areOnTime() async => true;

  @override
  Future<void> askToBeOnTime() async {}

  @override
  Future<void> follow(FocusRun? run, {String? quest}) async {}

  @override
  Future<List<FocusTap>> takeTaps() async => [];

  @override
  Stream<void> get tapped => const Stream.empty();
}

void main() {
  test('every sound the code names is in the app', () async {
    for (final path in [
      for (final effect in SoundEffect.values) effect.path,
      for (final track in Track.values) track.path,
    ]) {
      expect(
        (await rootBundle.load('assets/$path')).lengthInBytes,
        greaterThan(0),
      );
    }
    const raw = 'android/app/src/main/res/raw';
    final keep = File('$raw/keep.xml').readAsStringSync();
    for (final kind in FocusAlertKind.values) {
      expect(File('$raw/${kind.id}.ogg').existsSync(), isTrue);
      // The release build drops what only Dart names, unless it is listed.
      expect(keep, contains('@raw/${kind.id}'));
    }
  });

  group('the settings', () {
    late Directory folder;
    setUp(() => folder = Directory.systemTemp.createTempSync('sound'));
    tearDown(() => folder.deleteSync(recursive: true));

    Future<SoundSettings> read(File file) async =>
        SoundSettings.fromJson((await JsonFile.open(file)).content);

    test('are still there when the app is reopened', () async {
      final file = File('${folder.path}/sound.json');
      final usual = await read(file);
      expect(usual.effects.isOn, isTrue);
      expect(usual.background, Background.off);
      await (await JsonFile.open(file)).save(
        const SoundSettings(
          effects: SoundLevel(isOn: false, volume: 3),
          background: Background.brown,
          backgroundVolume: 9,
        ),
      );
      final again = await read(file);
      expect((again.effects.isOn, again.effects.volume), (false, 3));
      expect(again.background, Background.brown);
      expect(again.backgroundVolume, 9);
    });

    test('start over when the file is damaged', () async {
      final file = File('${folder.path}/sound.json');
      for (final text in ['{', '[]', '{"music": {"on": 1, "volume": "x"}}']) {
        file.writeAsStringSync(text);
        final settings = await read(file);
        expect(settings.background, Background.off, reason: text);
        expect(settings.effects.isOn, isTrue, reason: text);
      }
      file.writeAsStringSync('{"music": {"on": true, "volume": 99}}');
      expect((await read(file)).backgroundLoudness, 1);
    });

    test('keep the music of people who had it on before', () async {
      final file = File('${folder.path}/sound.json');
      Future<SoundSettings> reopen(String text) {
        file.writeAsStringSync(text);
        return read(file);
      }

      final on = await reopen('{"music": {"on": true, "volume": 4}}');
      expect((on.background, on.backgroundVolume), (Background.music, 4));
      final off = await reopen('{"music": {"on": false, "volume": 4}}');
      expect((off.background, off.backgroundVolume), (Background.off, 4));
      // A sound that only a newer version has.
      final newer = await reopen('{"background": "rain"}');
      expect(newer.background, Background.off);
    });
  });

  /// Goes to another app, or turns the screen off.
  void leave(WidgetTester tester) {
    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
  }

  void comeBack(WidgetTester tester) {
    for (final state in [
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
  }

  testWidgets('sounds and music follow what the person does and sets', (
    tester,
  ) async {
    tester.view
      ..physicalSize = const Size(393, 852)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final player = _FakePlayer();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          localStoreProvider.overrideWithValue(
            MemoryDocStore({
              'activities/gym': {'name': 'Gym'},
              'routines/2027-01-01': {
                'days': {
                  '1': ['gym'],
                },
              },
            }),
          ),
          cloudProvider.overrideWithValue(null),
          todayProvider.overrideWithValue(DateTime(2027, 1, 4)),
          campTimeProvider.overrideWithValue(CampTime.night),
          focusAlertsProvider.overrideWithValue(_NoAlerts()),
          soundPlayerProvider.overrideWithValue(player),
        ],
        child: const HabeatApp(),
      ),
    );
    await tester.pumpAndSettle();
    expect(player.played, isEmpty);
    expect(player.track, isNull);

    await tester.ensureVisible(find.text('Gym'));
    await tester.tap(find.text('Gym'));
    await tester.pumpAndSettle();
    // The first quest brings a scarf.
    expect(player.played, [SoundEffect.tick, SoundEffect.visitor]);
    await tester.tap(find.text('Gym'));
    await tester.pumpAndSettle();
    expect(player.played.last, SoundEffect.untick);

    await tester.tap(find.text('Camp'));
    await tester.pumpAndSettle();
    expect(player.played.last, SoundEffect.tap);
    await tester.tapAt(
      tester.getTopRight(find.byKey(const ValueKey('sky'))) +
          const Offset(-120, 160),
    );
    expect(player.played.last, SoundEffect.star);

    await tester.tap(find.byTooltip('Profile and settings'));
    await tester.pumpAndSettle();
    expect(find.byType(Slider), findsOneWidget);
    await tester.tap(find.text('Music'));
    await tester.pumpAndSettle();
    expect(player.track, Track.night);
    final before = player.loudness;
    await tester.drag(find.byType(Slider).last, const Offset(200, 0));
    await tester.pumpAndSettle();
    expect(player.loudness, greaterThan(before));

    // Leaving the app stops the music, and coming back starts it again.
    leave(tester);
    expect(player.track, isNull);
    comeBack(tester);
    await tester.pumpAndSettle();
    expect(player.track, Track.night);

    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    player.played.clear();
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Routine'));
    await tester.pumpAndSettle();
    expect(player.played, isEmpty);
  });

  testWidgets('a background sound lasts through focus and rests in the break', (
    tester,
  ) async {
    tester.view
      ..physicalSize = const Size(393, 1400)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final player = _FakePlayer();
    final notice = _FakeNotice();
    var now = DateTime(2027, 1, 4, 9);
    Future<void> pass(Duration time) async {
      now = now.add(time);
      await tester.pump(time);
      await tester.pump();
    }

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          localStoreProvider.overrideWithValue(MemoryDocStore({})),
          cloudProvider.overrideWithValue(null),
          guideSeenProvider.overrideWithValue(GuideSeen.already()),
          todayProvider.overrideWithValue(DateTime(2027, 1, 4)),
          campTimeProvider.overrideWithValue(CampTime.day),
          focusAlertsProvider.overrideWithValue(_NoAlerts()),
          soundPlayerProvider.overrideWithValue(player),
          playingNoticeProvider.overrideWithValue(notice),
          nowProvider.overrideWithValue(() => now),
        ],
        child: const HabeatApp(),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pomodoro'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Campfire'));
    await tester.pumpAndSettle();
    expect(player.track, Track.campfire);
    expect(notice.sound, isNull);

    await tester.tap(find.text('Start'));
    await pass(const Duration(seconds: 1));
    expect(notice.sound, 'Campfire');

    // It can be changed without leaving the timer.
    await tester.tap(find.text('Brown'));
    await pass(const Duration(seconds: 1));
    expect(player.track, Track.brown);
    expect(notice.sound, 'Brown noise');

    // The screen goes off.
    leave(tester);
    await pass(const Duration(minutes: 10));
    expect(player.track, Track.brown);
    expect(notice.sound, 'Brown noise');

    // The break starts by itself, without a frame being drawn, and is quiet
    // with the app open too.
    now = now.add(const Duration(minutes: 15));
    await tester.binding.delayed(const Duration(minutes: 15));
    expect(player.track, isNull);
    expect(notice.sound, isNull);
    comeBack(tester);
    await pass(const Duration(seconds: 1));
    expect(player.track, isNull);

    // Once it is over, the sound is back for as long as the app is open.
    await pass(const Duration(minutes: 5));
    expect(player.track, Track.brown);
    expect(notice.sound, isNull);

    // A paused session doesn't hold the phone awake.
    await tester.tap(find.text('Start'));
    await pass(const Duration(seconds: 1));
    expect(notice.sound, 'Brown noise');
    await tester.tap(find.text('Pause'));
    await pass(const Duration(seconds: 1));
    expect(notice.sound, isNull);
    leave(tester);
    await pass(const Duration(seconds: 1));
    expect(player.track, isNull);
    comeBack(tester);
    await tester.tap(find.text('Give up'));
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text('Give up').last);
    await tester.pumpAndSettle();
  });

  test('Android is told that sound can play with the screen off', () {
    final manifest = File('android/app/src/main/AndroidManifest.xml')
        .readAsStringSync();
    expect(manifest, contains('FOREGROUND_SERVICE_MEDIA_PLAYBACK'));
    expect(manifest, contains('foregroundServiceType="mediaPlayback"'));
  });
}
