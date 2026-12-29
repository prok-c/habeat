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

@immutable
class SoundSettings {
  const SoundSettings({
    this.effects = const SoundLevel(isOn: true, volume: 7),
    // Off until asked for, so the app never surprises a quiet room.
    this.music = const SoundLevel(isOn: false, volume: 6),
  });

  factory SoundSettings.fromJson(Object? json) {
    const usual = SoundSettings();
    if (json is! Map) return usual;
    return SoundSettings(
      effects: SoundLevel.fromJson(json['effects'], usual.effects),
      music: SoundLevel.fromJson(json['music'], usual.music),
    );
  }

  final SoundLevel effects;
  final SoundLevel music;

  Map<String, Object> toJson() => {
    'effects': effects.toJson(),
    'music': music.toJson(),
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

  void setEffects(SoundLevel effects) =>
      _set(SoundSettings(effects: effects, music: state.music));

  void setMusic(SoundLevel music) =>
      _set(SoundSettings(effects: state.effects, music: music));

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
