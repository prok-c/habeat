import 'dart:async';
import 'dart:math';

typedef Fields = Map<String, Object?>;

class Doc {
  const Doc(this.id, this.fields);

  final String id;
  final Fields fields;
}

/// The one boundary between the app and wherever data is kept.
///
/// It copies the parts of Firestore the app needs: records live at paths such
/// as `logs/abc/days/2027-01-04`, and [merge] only touches the fields it is
/// given. Adding cloud sync means adding one more class that implements this.
abstract interface class DocStore {
  /// Emits every record directly inside [collection], now and on each change.
  Stream<List<Doc>> watch(String collection);

  /// Creates the record or updates the given fields. Nested maps are merged.
  Future<void> merge(String path, Fields fields);

  /// Deletes the record and everything stored under it.
  Future<void> delete(String path);

  /// Every record, by path.
  Future<Map<String, Fields>> readAll();

  /// Stores many records at once, each instead of what was at its path. With
  /// [removeOthers] every other record is deleted. In the cloud this needs a
  /// connection, and waits until it is done.
  Future<void> putAll(Map<String, Fields> docs, {bool removeOthers = false});

  /// Makes sure everything is safely stored. Changes are already stored as
  /// they are made, so this is a second line of defense.
  Future<void> save();
}

String newId() {
  const chars =
      'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789';
  final random = Random.secure();
  return List.generate(20, (_) => chars[random.nextInt(chars.length)]).join();
}

/// A store on this phone only, which can hand over its records.
abstract interface class LocalDocStore implements DocStore {
  Map<String, Fields> get docs;
  Future<void> clear();
}

class MemoryDocStore implements LocalDocStore {
  MemoryDocStore([Map<String, Fields>? docs]) : docs = docs ?? {};

  @override
  final Map<String, Fields> docs;

  /// The path that changed.
  final _changes = StreamController<String>.broadcast(sync: true);

  @override
  Stream<List<Doc>> watch(String collection) {
    final prefix = '$collection/';
    bool inside(String path) =>
        path.startsWith(prefix) && !path.substring(prefix.length).contains('/');
    List<Doc> read() => [
      for (final MapEntry(key: path, value: fields) in docs.entries)
        if (inside(path))
          Doc(path.substring(prefix.length), Map.unmodifiable(fields)),
    ];

    StreamSubscription<String>? changes;
    late final StreamController<List<Doc>> out;
    out = StreamController(
      onListen: () {
        out.add(read());
        changes = _changes.stream.where(inside).listen((_) => out.add(read()));
      },
      onCancel: () => changes?.cancel(),
    );
    return out.stream;
  }

  @override
  Future<Map<String, Fields>> readAll() async => {...docs};

  @override
  Future<void> merge(String path, Fields fields) async {
    docs[path] = mergeFields(docs[path] ?? const {}, fields);
    _changes.add(path);
    await persist();
  }

  @override
  Future<void> delete(String path) async {
    docs.removeWhere((key, _) => key == path || key.startsWith('$path/'));
    _changes.add(path);
    await persist();
  }

  @override
  Future<void> putAll(
    Map<String, Fields> docs, {
    bool removeOthers = false,
  }) async {
    final changed = {...docs.keys, if (removeOthers) ...this.docs.keys};
    if (removeOthers) this.docs.clear();
    this.docs.addAll(docs);
    // One path stands for its whole collection.
    ({
      for (final path in changed)
        path.substring(0, path.lastIndexOf('/')): path,
    }).values.forEach(_changes.add);
    await persist();
  }

  @override
  Future<void> clear() async {
    docs.clear();
    await save();
  }

  @override
  Future<void> save() => persist();

  /// Called after every change, for stores that outlive the app.
  Future<void> persist() async {}
}

/// [old] with the fields of [update] over it, also inside maps.
Fields mergeFields(Fields old, Fields update) => {
  ...old,
  for (final MapEntry(:key, :value) in update.entries)
    key: value is Map && old[key] is Map
        ? mergeFields(
            (old[key]! as Map).cast<String, Object?>(),
            value.cast<String, Object?>(),
          )
        : value,
};

/// Reads records back from decoded JSON. Throws a [TypeError] on other data.
Map<String, Fields> docsFromJson(Object? json) => {
  for (final MapEntry(:key, :value) in (json as Map).entries)
    key as String: (value as Map).cast<String, Object?>(),
};
