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
import 'package:habeat/sound/sound_effects.dart';
import 'package:habeat/sound/sound_player.dart';
import 'package:habeat/sound/sound_settings.dart';
import 'package:material_ui/material_ui.dart';

class _FakePlayer implements SoundPlayer {
  final played = <SoundEffect>[];
  Song? song;
  double musicLoudness = 0;

  @override
  void play(SoundEffect effect, double loudness) => played.add(effect);

  @override
  void setMusic(Song? song, double loudness) {
    this.song = song;
    musicLoudness = loudness;
  }
}

class _NoAlerts implements FocusAlerts {
  @override
  Future<bool> allow() async => true;

  @override
  Future<bool> areOnTime() async => true;

  @override
  Future<void> askToBeOnTime() async {}

  @override
  Future<void> schedule(List<FocusAlert> alerts) async {}
}

void main() {
  test('every sound the code names is in the app', () async {
    for (final path in [
      for (final effect in SoundEffect.values) effect.path,
      for (final song in Song.values) song.path,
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

    test('are still there when the app is reopened', () async {
      final file = File('${folder.path}/sound.json');
      final sound = await SoundFile.open(file);
      expect(sound.settings.effects.isOn, isTrue);
      expect(sound.settings.music.isOn, isFalse);
      await sound.save(
        const SoundSettings(
          effects: SoundLevel(isOn: false, volume: 3),
          music: SoundLevel(isOn: true, volume: 9),
        ),
      );
      final again = (await SoundFile.open(file)).settings;
      expect((again.effects.isOn, again.effects.volume), (false, 3));
      expect((again.music.isOn, again.music.volume), (true, 9));
    });

    test('start over when the file is damaged', () async {
      final file = File('${folder.path}/sound.json');
      for (final text in ['{', '[]', '{"music": {"on": 1, "volume": "x"}}']) {
        file.writeAsStringSync(text);
        final settings = (await SoundFile.open(file)).settings;
        expect(settings.music.isOn, isFalse, reason: text);
        expect(settings.effects.isOn, isTrue, reason: text);
      }
      file.writeAsStringSync('{"music": {"on": true, "volume": 99}}');
      expect((await SoundFile.open(file)).settings.music.loudness, 1);
    });
  });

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
    expect(player.song, isNull);

    await tester.ensureVisible(find.text('Gym'));
    await tester.tap(find.text('Gym'));
    await tester.pumpAndSettle();
    expect(player.played, [SoundEffect.tick, SoundEffect.fire]);
    await tester.tap(find.text('Gym'));
    await tester.pumpAndSettle();
    expect(player.played.last, SoundEffect.untick);

    await tester.tap(find.text('Camp'));
    await tester.pumpAndSettle();
    expect(player.played.last, SoundEffect.tap);
    await tester.tap(find.byKey(const ValueKey('sky')));
    expect(player.played.last, SoundEffect.star);

    await tester.tap(find.byTooltip('Profile and settings'));
    await tester.pumpAndSettle();
    expect(find.byType(Slider), findsOneWidget);
    await tester.tap(find.byType(Switch).last);
    await tester.pumpAndSettle();
    expect(player.song, Song.night);
    final before = player.musicLoudness;
    await tester.drag(find.byType(Slider).last, const Offset(200, 0));
    await tester.pumpAndSettle();
    expect(player.musicLoudness, greaterThan(before));

    // Leaving the app stops the music, and coming back starts it again.
    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    expect(player.song, isNull);
    for (final state in [
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await tester.pumpAndSettle();
    expect(player.song, Song.night);

    await tester.tap(find.byType(Switch).first);
    await tester.pumpAndSettle();
    player.played.clear();
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Routine'));
    await tester.pumpAndSettle();
    expect(player.played, isEmpty);
  });
}
