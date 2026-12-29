import 'dart:async';

import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:habeat/account/account.dart';
import 'package:habeat/data/doc_store.dart';
import 'package:habeat/data/firestore_doc_store.dart';

class FakeCloud implements Cloud {
  final db = FakeFirebaseFirestore();
  var offline = false;

  /// Never answers, like Firestore without a database.
  var silent = false;

  static const me = Account(uid: 'me', email: 'me@example.com');

  @override
  Account? account;

  @override
  Future<Account?> signIn() async => account = me;

  @override
  Future<void> signOut() async => account = null;

  /// Whether the person goes through with the Google prompt.
  var confirms = true;

  @override
  Future<bool> confirmIdentity() async => confirms;

  @override
  Future<void> deleteAccount() async {
    if (silent) await Completer<void>().future;
    if (offline) throw Exception('No connection');
    await storeOf(account!).deleteAll();
    account = null;
  }

  @override
  Future<bool> isSynced() async => true;

  @override
  FirestoreDocStore storeOf(Account account) =>
      FirestoreDocStore(db, account.uid);

  @override
  Future<void> upload(Account account, Map<String, Fields> docs) async {
    if (silent) await Completer<void>().future;
    if (offline) throw Exception('No connection');
    await storeOf(account).upload(docs);
  }
}
