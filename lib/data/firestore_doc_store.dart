import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:collection/collection.dart';
import 'package:flutter/foundation.dart';

import 'doc_store.dart';

/// Keeps one person's records in Firestore, under `users/{uid}`.
///
/// Firestore has its own copy on the phone. Writes land there at once and sync
/// when there is a connection, so nothing here waits for the network.
class FirestoreDocStore implements DocStore {
  FirestoreDocStore(this._db, String uid)
    : _root = _db.collection('users').doc(uid);

  final FirebaseFirestore _db;
  final DocumentReference<Fields> _root;

  /// Every collection the app writes to.
  static const _collections = [
    'logs',
    'activities',
    'routines',
    'routineDays',
    'tasks',
    'focusDays',
    'profile',
    'timer',
  ];

  /// Collections inside records. Firestore doesn't delete these by itself.
  static const _nested = {'logs': 'days'};

  static const _maxBatch = 400;
  static const _syncWait = Duration(seconds: 3);

  DocumentReference<Fields> _doc(String path) => _db.doc('${_root.path}/$path');

  String _pathOf(DocumentSnapshot<Fields> doc) =>
      doc.reference.path.substring(_root.path.length + 1);

  @override
  Stream<List<Doc>> watch(String collection) => _db
      .collection('${_root.path}/$collection')
      .snapshots()
      .map(
        (snapshot) => [
          for (final doc in snapshot.docs) Doc(doc.id, doc.data()),
        ],
      );

  @override
  Future<void> merge(String path, Fields fields) async =>
      _send(_doc(path).set(fields, SetOptions(merge: true)));

  @override
  Future<void> delete(String path) async {
    final batch = _db.batch()..delete(_doc(path));
    final parts = path.split('/');
    if (_nested[parts.first] case final nested? when parts.length == 2) {
      // The score watches every day of every log, so the phone has them all.
      final children = await _doc(path)
          .collection(nested)
          .get(const GetOptions(source: Source.cache));
      for (final child in children.docs) {
        batch.delete(child.reference);
      }
    }
    _send(batch.commit());
  }

  @override
  Future<Map<String, Fields>> readAll() => _read(Source.serverAndCache);

  /// Every record, straight from the cloud. What is on this phone may not be
  /// all there is.
  Future<Map<String, Fields>> download() => _read(Source.server);

  Future<Map<String, Fields>> _read(Source source) async => {
    for (final doc in await _all(source)) _pathOf(doc): doc.data(),
  };

  Future<bool> hasRecords() async {
    final found = await Future.wait([
      for (final collection in _collections)
        _root
            .collection(collection)
            .limit(1)
            .get(const GetOptions(source: Source.server)),
    ]);
    return found.any((snapshot) => snapshot.docs.isNotEmpty);
  }

  /// Deletes everything, and waits until it is gone from the cloud. It asks
  /// the cloud what there is, because another phone may have added records.
  Future<void> deleteAll() async {
    await _inBatches(
      await _all(Source.server),
      (batch, doc) => batch.delete(doc.reference),
    );
  }

  /// Asking the cloud what there is comes first, so that nothing has changed
  /// yet when there is no connection. The new records arrive before the others
  /// go, so a failure midway leaves too much rather than too little.
  @override
  Future<void> putAll(
    Map<String, Fields> docs, {
    bool removeOthers = false,
  }) async {
    final old = await _all(Source.server);
    await _inBatches(
      docs.entries,
      (batch, doc) => batch.set(_doc(doc.key), doc.value),
    );
    if (!removeOthers) return;
    await _inBatches(
      old.where((doc) => !docs.containsKey(_pathOf(doc))),
      (batch, doc) => batch.delete(doc.reference),
    );
  }

  /// What is inside a record comes before the record itself, so that a
  /// deletion cut short can still find the rest.
  Future<List<QueryDocumentSnapshot<Fields>>> _all(Source source) async {
    final options = GetOptions(source: source);
    final found = <QueryDocumentSnapshot<Fields>>[];
    for (final collection in _collections) {
      final docs = (await _root.collection(collection).get(options)).docs;
      if (_nested[collection] case final nested?) {
        final inside = await Future.wait([
          for (final doc in docs) doc.reference.collection(nested).get(options),
        ]);
        found.addAll(inside.expand((snapshot) => snapshot.docs));
      }
      found.addAll(docs);
    }
    return found;
  }

  /// Waits a moment for changes to reach the cloud. Offline they are still
  /// safe on the phone, so running out of time isn't a failure.
  @override
  Future<void> save() =>
      _db.waitForPendingWrites().timeout(_syncWait, onTimeout: () {});

  /// Adds [docs] to what is already in the cloud, and waits until they arrive.
  Future<void> upload(Map<String, Fields> docs) async {
    await _inBatches(
      docs.entries,
      (batch, doc) =>
          batch.set(_doc(doc.key), doc.value, SetOptions(merge: true)),
    );
  }

  Future<void> _inBatches<T>(
    Iterable<T> items,
    void Function(WriteBatch batch, T item) add,
  ) async {
    for (final slice in items.slices(_maxBatch)) {
      final batch = _db.batch();
      for (final item in slice) {
        add(batch, item);
      }
      await batch.commit();
    }
  }

  void _send(Future<void> write) => unawaited(
    write.catchError((Object error) => debugPrint('Sync refused: $error')),
  );
}
