import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../data/doc_store.dart';
import '../data/firestore_doc_store.dart';
import 'account.dart';
import 'firebase_config.dart';

class FirebaseCloud implements Cloud {
  FirebaseCloud._(this._project);

  static Future<FirebaseCloud> start(FirebaseProject project) async {
    await Firebase.initializeApp(options: project.options);
    return FirebaseCloud._(project).._keepEverything();
  }

  final FirebaseProject _project;

  /// Set up on first use, so a problem with it can't stop the app from opening.
  late final Future<GoogleSignIn> _google = GoogleSignIn.instance
      .initialize(serverClientId: _project.googleServerClientId)
      .then((_) => GoogleSignIn.instance);

  FirebaseAuth get _auth => FirebaseAuth.instance;
  FirebaseFirestore get _db => FirebaseFirestore.instance;

  /// Firestore otherwise drops old records from the phone past 100 MB.
  void _keepEverything() => _db.settings = const Settings(
    persistenceEnabled: true,
    cacheSizeBytes: Settings.CACHE_SIZE_UNLIMITED,
  );

  @override
  Account? get account => switch (_auth.currentUser) {
    final user? => Account(uid: user.uid, email: user.email ?? ''),
    null => null,
  };

  @override
  Future<Account> signIn() async {
    await _auth.signInWithCredential(await _askGoogle());
    return account!;
  }

  Future<AuthCredential> _askGoogle() async {
    final google = await _google;
    try {
      // A sign-in left over from before can make Google refuse the next one
      // with "Account reauth failed".
      await google.signOut();
    } on Exception catch (error) {
      debugPrint('Clearing the last Google sign-in failed: $error');
    }
    try {
      final person = await google.authenticate();
      return GoogleAuthProvider.credential(
        idToken: person.authentication.idToken,
      );
    } on GoogleSignInException catch (error) {
      // "Canceled" often means a wrong setup, so it must not pass in silence.
      throw GoogleStopped(error.description ?? error.code.name);
    }
  }

  @override
  Future<void> confirmIdentity() async {
    final credential = await _askGoogle();
    // Fails for any other account than the one signed in.
    await _auth.currentUser!.reauthenticateWithCredential(credential);
  }

  @override
  Future<void> deleteAccount() async {
    final user = _auth.currentUser!;
    // Records first: without the account nobody could reach them any more.
    await FirestoreDocStore(_db, user.uid).deleteAll();
    await user.delete();
    try {
      await (await _google).disconnect();
      await _forgetRecords();
    } on Exception catch (error) {
      // The account is gone, so this can't count as a failure.
      debugPrint('Cleaning up after deleting failed: $error');
    }
  }

  @override
  Future<void> signOut() async {
    await _auth.signOut();
    await (await _google).signOut();
    await _forgetRecords();
  }

  /// Removes Firestore's own copy from the phone.
  Future<void> _forgetRecords() async {
    await _db.terminate();
    await _db.clearPersistence();
    _keepEverything();
  }

  @override
  Future<bool> isSynced() => _db
      .waitForPendingWrites()
      .then((_) => true)
      .timeout(const Duration(seconds: 3), onTimeout: () => false);

  @override
  DocStore storeOf(Account account) => FirestoreDocStore(_db, account.uid);

  @override
  Future<void> upload(Account account, Map<String, Fields> docs) =>
      FirestoreDocStore(_db, account.uid).upload(docs);
}
