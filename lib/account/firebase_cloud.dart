import 'dart:io';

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

  /// Apple wants its own sign-in beside any other, and only iPhones have it
  /// built in.
  @override
  List<SignInWay> get ways => [
    if (Platform.isIOS) SignInWay.apple,
    SignInWay.google,
  ];

  static Future<FirebaseCloud> start(FirebaseProject project) async {
    await Firebase.initializeApp(options: project.options);
    return FirebaseCloud._(project).._keepEverything();
  }

  final FirebaseProject _project;

  /// Set up on first use, so a problem with it can't stop the app from opening.
  late final Future<GoogleSignIn> _google = GoogleSignIn.instance
      .initialize(
        clientId: _project.options.iosClientId,
        serverClientId: _project.googleServerClientId,
      )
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
    final user? => Account(
      uid: user.uid,
      email: user.email ?? '',
      way: _wayOf(user),
    ),
    null => null,
  };

  static SignInWay _wayOf(User user) =>
      user.providerData.every((one) => one.providerId == _apple.providerId)
      ? SignInWay.apple
      : SignInWay.google;

  static final _apple = AppleAuthProvider()..addScope('email');

  /// Lets Habeat undo the sign-in at Apple. It works for five minutes.
  String? _appleCode;

  @override
  Future<Account> signIn(SignInWay way) async {
    switch (way) {
      case SignInWay.google:
        await _auth.signInWithCredential(await _askGoogle());
      case SignInWay.apple:
        await _auth.signInWithProvider(_apple);
    }
    return account!;
  }

  Future<AuthCredential> _askGoogle() async {
    try {
      final google = await (await _google).authenticate();
      return GoogleAuthProvider.credential(
        idToken: google.authentication.idToken,
      );
    } on GoogleSignInException catch (error) {
      // "Canceled" often means a wrong setup, so it must not pass in silence.
      throw GoogleStopped(error.description ?? error.code.name);
    }
  }

  @override
  Future<void> confirmIdentity() async {
    final user = _auth.currentUser!;
    // Both fail for any other account than the one signed in.
    switch (_wayOf(user)) {
      case SignInWay.google:
        await user.reauthenticateWithCredential(await _askGoogle());
      case SignInWay.apple:
        final confirmed = await user.reauthenticateWithProvider(_apple);
        _appleCode = confirmed.additionalUserInfo?.authorizationCode;
    }
  }

  @override
  Future<void> deleteAccount() async {
    final user = _auth.currentUser!;
    // Records first: without the account nobody could reach them any more.
    await FirestoreDocStore(_db, user.uid).deleteAll();
    final way = _wayOf(user);
    if (way == SignInWay.apple) await _revokeApple();
    await user.delete();
    try {
      if (way == SignInWay.google) await (await _google).disconnect();
      await _forgetRecords();
    } on Exception catch (error) {
      // The account is gone, so this can't count as a failure.
      debugPrint('Cleaning up after deleting failed: $error');
    }
  }

  /// Takes Habeat off the list of apps in the person's Apple account, as Apple
  /// asks of apps that delete accounts.
  Future<void> _revokeApple() async {
    final code = _appleCode;
    _appleCode = null;
    if (code == null) return;
    try {
      await _auth.revokeTokenWithAuthorizationCode(code);
    } on Exception catch (error) {
      // It mustn't keep anybody from deleting their account.
      debugPrint('Revoking the sign-in at Apple failed: $error');
    }
  }

  @override
  Future<void> signOut() async {
    final way = account?.way;
    await _auth.signOut();
    if (way == SignInWay.google) await (await _google).signOut();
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
  Future<Map<String, Fields>> download(Account account) =>
      FirestoreDocStore(_db, account.uid).download();

  @override
  Future<bool> hasRecords(Account account) =>
      FirestoreDocStore(_db, account.uid).hasRecords();

  @override
  Future<void> upload(Account account, Map<String, Fields> docs) =>
      FirestoreDocStore(_db, account.uid).upload(docs);
}
