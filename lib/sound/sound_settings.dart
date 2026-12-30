import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/file_doc_store.dart';

/// Whether a kind of sound is on, and how loud. The volume is kept while it is
/// off, so turning it back on sounds the same as before.
@immutable
class SoundLevel {
  const SoundLevel({required this.isOn, required this.volume});

  /// Anything missing or odd in [json] is taken from [usual].
  factory SoundLevel.fromJson(Object? json, SoundLevel usual) {
    if (json is! Map) return usual;
    final (isOn, volume) = (json['on'], json['volume']);
    return SoundLevel(
      isOn: isOn is bool ? isOn : usual.isOn,
      volume: volume is int ? volume.clamp(0, maxVolume) : usual.volume,
    );
  }

  static const maxVolume = 10;

  final bool isOn;

  /// From 0 to [maxVolume].
  final int volume;

  /// From 0 to 1. Squared, because ears hear the steps as even that way.
  double get loudness => isOn ? (volume / maxVolume) * (volume / maxVolume) : 0;

  SoundLevel copyWith({bool? isOn, int? volume}) =>
      SoundLevel(isOn: isOn ?? this.isOn, volume: volume ?? this.volume);

  Map<String, Object> toJson() => {'on': isOn, 'volume': volume};
}

/// What plays in the background, one at a time.
enum Background {
  off('Off'),
  music('Music'),
  campfire('Campfire'),

  // Steady noise, from deep to bright.
  darkBrown('Dark brown', isNoise: true),
  brown('Brown', isNoise: true),
  lightBrown('Light brown', isNoise: true);

  const Background(this.label, {this.isNoise = false});

  final String label;
  final bool isNoise;

  /// Clear on its own, away from the other choices.
  String get fullName => isNoise ? '$label noise' : label;
}

@immutable
class SoundSettings {
  const SoundSettings({
    this.effects = const SoundLevel(isOn: true, volume: 7),
    // Off until asked for, so the app never surprises a quiet room.
    this.background = Background.off,
    this.backgroundVolume = 6,
  });

  factory SoundSettings.fromJson(Object? json) {
    const usual = SoundSettings();
    if (json is! Map) return usual;
    // Before there was a choice, there was only music, on or off.
    final music = SoundLevel.fromJson(
      json['music'],
      SoundLevel(isOn: false, volume: usual.backgroundVolume),
    );
    return SoundSettings(
      effects: SoundLevel.fromJson(json['effects'], usual.effects),
      background:
          Background.values.asNameMap()[json['background']] ??
          (music.isOn ? Background.music : usual.background),
      backgroundVolume: music.volume,
    );
  }

  final SoundLevel effects;
  final Background background;

  /// From 0 to [SoundLevel.maxVolume], shared by every background sound.
  final int backgroundVolume;

  double get backgroundLoudness => SoundLevel(
    isOn: background != Background.off,
    volume: backgroundVolume,
  ).loudness;

  SoundSettings copyWith({
    SoundLevel? effects,
    Background? background,
    int? backgroundVolume,
  }) => SoundSettings(
    effects: effects ?? this.effects,
    background: background ?? this.background,
    backgroundVolume: backgroundVolume ?? this.backgroundVolume,
  );

  Map<String, Object> toJson() => {
    'effects': effects.toJson(),
    'background': background.name,
    // Named and shaped as in older versions, so their files still work.
    'music': SoundLevel(
      isOn: background == Background.music,
      volume: backgroundVolume,
    ).toJson(),
  };
}

/// Keeps the settings on this phone. They aren't part of the records, because
/// one phone may be loud where another should be quiet.
class SoundFile {
  SoundFile._(this._file, this.settings);

  /// Forgets everything. For tests.
  SoundFile.none() : this._(null, const SoundSettings());

  final File? _file;

  /// As they were when the app opened.
  final SoundSettings settings;
  Future<void> _last = Future.value();

  static Future<SoundFile> open(File file) async {
    Object? json;
    try {
      if (await file.exists()) json = jsonDecode(await file.readAsString());
    } on Exception catch (error) {
      debugPrint('Sound settings unreadable: $error');
    }
    return SoundFile._(file, SoundSettings.fromJson(json));
  }

  /// One at a time, so an older choice never lands on a newer one.
  Future<void> save(SoundSettings settings) => _last = _last.then((_) async {
    final file = _file;
    if (file == null) return;
    try {
      await writeSafely(file, jsonEncode(settings.toJson()));
    } on FileSystemException catch (error) {
      debugPrint('Sound settings not saved: $error');
    }
  });
}

class SoundSettingsNotifier extends Notifier<SoundSettings> {
  @override
  SoundSettings build() => ref.watch(soundFileProvider).settings;

  void setEffects(SoundLevel effects) => _set(state.copyWith(effects: effects));

  void setBackground(Background background) =>
      _set(state.copyWith(background: background));

  void setBackgroundVolume(int volume) =>
      _set(state.copyWith(backgroundVolume: volume));

  void _set(SoundSettings settings) {
    state = settings;
    ref.read(soundFileProvider).save(settings);
  }
}

final soundFileProvider = Provider((ref) => SoundFile.none());

final soundSettingsProvider =
    NotifierProvider<SoundSettingsNotifier, SoundSettings>(
      SoundSettingsNotifier.new,
    );
