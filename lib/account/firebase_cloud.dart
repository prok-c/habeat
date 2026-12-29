import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../data/doc_store.dart';
import '../data/firestore_doc_store.dart';
import 'account.dart';
import 'firebase_config.dart';

class FirebaseCloud implements Cloud {
  FirebaseCloud._();

  static Future<FirebaseCloud> start() async {
    await Firebase.initializeApp(options: firebaseOptions);
    return FirebaseCloud._().._keepEverything();
  }

  /// Set up on first use, so a problem with it can't stop the app from opening.
  late final Future<GoogleSignIn> _google = GoogleSignIn.instance
      .initialize(serverClientId: googleServerClientId)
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
  Future<Account?> signIn() async {
    final GoogleSignInAccount google;
    try {
      google = await (await _google).authenticate();
    } on GoogleSignInException catch (error) {
      if (error.code == GoogleSignInExceptionCode.canceled) return null;
      rethrow;
    }
    await _auth.signInWithCredential(
      GoogleAuthProvider.credential(idToken: google.authentication.idToken),
    );
    return account;
  }

  @override
  Future<void> signOut() async {
    await _auth.signOut();
    await (await _google).signOut();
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
