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
  static const meAtApple = Account(uid: 'me', email: '', way: SignInWay.apple);

  @override
  Account? account;

  @override
  List<SignInWay> ways = const [SignInWay.google];

  @override
  Future<void> signOut() async => account = null;

  /// Whether Google's prompt ends with an account.
  var confirms = true;

  @override
  Future<Account> signIn(SignInWay way) async {
    await confirmIdentity();
    return account = way == SignInWay.google ? me : meAtApple;
  }

  @override
  Future<void> confirmIdentity() async {
    if (!confirms) throw const GoogleStopped('[16] Account reauth failed.');
  }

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
  Future<Map<String, Fields>> download(Account account) async {
    if (silent) await Completer<void>().future;
    if (offline) throw Exception('No connection');
    return storeOf(account).download();
  }

  @override
  Future<bool> hasRecords(Account account) async {
    if (silent) await Completer<void>().future;
    if (offline) throw Exception('No connection');
    return storeOf(account).hasRecords();
  }

  @override
  Future<void> upload(Account account, Map<String, Fields> docs) async {
    if (silent) await Completer<void>().future;
    if (offline) throw Exception('No connection');
    await storeOf(account).upload(docs);
  }
}
