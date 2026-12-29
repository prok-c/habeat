import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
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
    'focusDays',
    'profile',
    'timer',
  ];

  /// Collections inside records. Firestore doesn't delete these by itself.
  static const _nested = {'logs': 'days'};

  static const _maxBatch = 400;
  static const _syncWait = Duration(seconds: 3);

  DocumentReference<Fields> _doc(String path) => _db.doc('${_root.path}/$path');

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
  Future<Map<String, Fields>> readAll() async => {
    for (final doc in await _all(Source.serverAndCache))
      doc.reference.path.substring(_root.path.length + 1): doc.data(),
  };

  /// Deletes everything, and waits until it is gone from the cloud. It asks
  /// the cloud what there is, because another phone may have added records.
  Future<void> deleteAll() async {
    final docs = await _all(Source.server);
    for (var start = 0; start < docs.length; start += _maxBatch) {
      final batch = _db.batch();
      for (final doc in docs.skip(start).take(_maxBatch)) {
        batch.delete(doc.reference);
      }
      await batch.commit();
    }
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
    final entries = docs.entries.toList();
    for (var start = 0; start < entries.length; start += _maxBatch) {
      final batch = _db.batch();
      for (final MapEntry(key: path, value: fields)
          in entries.skip(start).take(_maxBatch)) {
        batch.set(_doc(path), fields, SetOptions(merge: true));
      }
      await batch.commit();
    }
  }

  void _send(Future<void> write) => unawaited(
    write.catchError((Object error) => debugPrint('Sync refused: $error')),
  );
}
