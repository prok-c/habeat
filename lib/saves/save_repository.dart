import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/dates.dart';
import '../data/doc_store.dart';
import '../data/providers.dart';
import '../focus/focus_models.dart';
import '../game/progress.dart';
import 'save_storage.dart';

const manualSlots = ['slot-1', 'slot-2', 'slot-3'];
const keptAutosaves = 7;
const maxSaveNameLength = 24;

/// Made just before a save is loaded, so loading can be undone.
const beforeLoadId = 'before-load';

/// A copy of all records at one moment.
class Save {
  const Save({
    required this.id,
    required this.name,
    required this.savedAt,
    required this.level,
    required this.fire,
    required this.docs,
  });

  factory Save.fromJson(String id, String text) {
    final json = jsonDecode(text) as Map;
    return Save(
      id: id,
      name: json['name'] as String,
      savedAt: DateTime.parse(json['savedAt'] as String),
      level: json['level'] as int,
      fire: json['fire'] as int,
      docs: docsFromJson(json['docs']),
    );
  }

  final String id;
  final String name;
  final DateTime savedAt;
  final int level;
  final int fire;
  final Map<String, Fields> docs;

  String toJson() => jsonEncode({
    'name': name,
    'savedAt': savedAt.toIso8601String(),
    'level': level,
    'fire': fire,
    'docs': docs,
  });
}

class SaveRepository {
  const SaveRepository(this._store, this._storage);

  final DocStore _store;
  final SaveStorage _storage;

  /// Every readable save, newest first.
  Future<List<Save>> list() async {
    final saves = <Save>[];
    for (final MapEntry(key: id, value: text)
        in (await _storage.readAll()).entries) {
      try {
        saves.add(Save.fromJson(id, text));
      } on Object catch (error) {
        if (error is! FormatException && error is! TypeError) rethrow;
      }
    }
    return saves..sort((a, b) => b.savedAt.compareTo(a.savedAt));
  }

  Future<void> save(String id, String name, Progress progress) async =>
      _storage.write(
        id,
        Save(
          id: id,
          name: name,
          savedAt: DateTime.now(),
          level: progress.level,
          fire: progress.fire.current,
          // A running timer belongs to the present, so it is never saved.
          docs: await _store.readAll()
            ..remove(timerPath),
        ).toJson(),
      );

  /// Saves once a day, the first time the app is open, and keeps a week.
  Future<void> autosave(DateTime today, Progress progress) async {
    final id = 'auto-${dateKey(today)}';
    final autosaves =
        (await _storage.readAll()).keys
            .where((id) => id.startsWith('auto-'))
            .toList()
          ..sort();
    if (autosaves.contains(id) || (await _store.readAll()).isEmpty) return;
    await save(id, 'Autosave', progress);
    autosaves.add(id);
    for (final old in autosaves.reversed.skip(keptAutosaves)) {
      await _storage.delete(old);
    }
  }

  /// Puts everything back to how it was in [save]. The present is kept as a
  /// save of its own first.
  Future<void> load(Save save, Progress current) async {
    await this.save(beforeLoadId, 'Before last load', current);
    final timer = (await _store.readAll())[timerPath];
    await _store.replaceAll({...save.docs, timerPath: ?timer});
  }
}

final saveStorageProvider = Provider<SaveStorage>(
  (ref) => throw UnimplementedError('saveStorageProvider must be overridden'),
);

final saveRepositoryProvider = Provider(
  (ref) => SaveRepository(
    ref.watch(docStoreProvider),
    ref.watch(saveStorageProvider),
  ),
);

/// Invalidate after saving, to show the new list.
final savesProvider = FutureProvider(
  (ref) => ref.watch(saveRepositoryProvider).list(),
);
