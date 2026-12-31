import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/today.dart';
import '../data/doc_store.dart';
import 'combine.dart';

/// Whose account to sign in with.
enum SignInWay {
  google('Google'),
  apple('Apple');

  const SignInWay(this.label);

  final String label;
}

class Account {
  const Account({
    required this.uid,
    required this.email,
    this.way = SignInWay.google,
  });

  final String uid;
  final String email;
  final SignInWay way;
}

/// Google ended its prompt without an account. Either the person backed out, or
/// Google refused this build, for example because its signing fingerprint is
/// missing in Firebase. Google reports both the same way.
class GoogleStopped implements Exception {
  const GoogleStopped(this.reason);

  /// Google's own words, if it gave any.
  final String? reason;

  @override
  String toString() => 'GoogleStopped: $reason';
}

/// Signing in and the online copy that comes with it.
abstract interface class Cloud {
  /// Who is signed in on this phone, also when offline.
  Account? get account;

  /// The ways to sign in on this phone. Never empty.
  List<SignInWay> get ways;

  /// Throws [GoogleStopped] when Google's prompt ends without an account.
  Future<Account> signIn(SignInWay way);

  /// Also removes the records from this phone. They stay in the cloud.
  Future<void> signOut();

  /// Asks for the Google or Apple account again, as deleting an account needs.
  /// Throws [GoogleStopped] when that doesn't happen.
  Future<void> confirmIdentity();

  /// Deletes the signed-in account and its records, in the cloud and here.
  Future<void> deleteAccount();

  /// Whether every change has reached the cloud.
  Future<bool> isSynced();

  DocStore storeOf(Account account);

  /// Every record in the account, by path. Fails without a connection.
  Future<Map<String, Fields>> download(Account account);

  /// Whether the account has any records. Fails without a connection.
  Future<bool> hasRecords(Account account);

  /// Adds records to the account and waits until they arrive.
  Future<void> upload(Account account, Map<String, Fields> docs);
}

/// What signing in found.
typedef SignedIn = ({
  /// Whether the account already had records.
  bool hadCamp,

  /// Whether a routine on this phone and one in the account became one.
  bool combinedRoutines,
});

/// How long signing in waits for the cloud, which itself would wait forever.
const signInWait = Duration(seconds: 30);

/// How long deleting an account waits. It has more to do.
const deleteWait = Duration(minutes: 1);

/// Null in tests that don't need it.
final cloudProvider = Provider<Cloud?>((ref) => null);

/// The records of someone who isn't signed in. Set in `main`, or per test.
final localStoreProvider = Provider<LocalDocStore>(
  (ref) => throw UnimplementedError('localStoreProvider must be overridden'),
);

/// The signed-in account. It changes only once the phone's own records have
/// been moved to the cloud, so nothing disappears on signing in.
class AccountKeeper extends Notifier<Account?> {
  Cloud get _cloud => ref.read(cloudProvider)!;

  @override
  Account? build() {
    final account = ref.watch(cloudProvider)?.account;
    if (account != null) unawaited(_finishMove(account));
    return account;
  }

  /// If the app was closed while signing in, some records are still only here.
  Future<void> _finishMove(Account account) async {
    final local = ref.read(localStoreProvider);
    if (local.docs.isEmpty) return;
    try {
      await _moveUp(account, {...local.docs});
      if (ref.mounted && state?.uid == account.uid) await local.clear();
    } on Object catch (error) {
      // They stay on the phone, for the next time the app opens.
      debugPrint('Moving records to the cloud failed: $error');
    }
  }

  Future<SignedIn> _moveUp(Account account, Map<String, Fields> phone) async {
    final today = ref.read(todayProvider);
    final cloud = await _cloud.download(account);
    await _cloud.upload(
      account,
      combineRecords(cloud: cloud, phone: phone, today: today),
    );
    return (
      hadCamp: cloud.isNotEmpty,
      combinedRoutines: haveTwoRoutines(cloud, phone, today),
    );
  }

  /// Adds what is on this phone to what is in the account.
  Future<SignedIn> signIn([SignInWay way = SignInWay.google]) async {
    final local = ref.read(localStoreProvider);
    final account = await _cloud.signIn(way);
    final SignedIn found;
    try {
      // With nothing to add there is no need to wait for every record.
      found =
          await (local.docs.isEmpty
                  ? _cloud
                        .hasRecords(account)
                        .then((has) => (hadCamp: has, combinedRoutines: false))
                  : _moveUp(account, {...local.docs}))
              .timeout(signInWait);
    } on Object {
      await _cloud.signOut();
      rethrow;
    }
    await local.clear();
    state = account;
    return found;
  }

  Future<void> signOut() async {
    // Off the account first, so no screen reads it while it is being cleared.
    final account = state;
    state = null;
    try {
      await _cloud.signOut();
    } on Object {
      state = account;
      rethrow;
    }
  }

  /// After a failure the account is still there, though some records may be
  /// gone, and trying again finishes it.
  Future<void> deleteAccount() async {
    await _cloud.confirmIdentity();
    // Off the account first, so nothing writes to it while it is deleted.
    final account = state;
    state = null;
    try {
      await _cloud.deleteAccount().timeout(deleteWait);
    } on Object {
      state = account;
      rethrow;
    }
  }
}

final accountProvider = NotifierProvider<AccountKeeper, Account?>(
  AccountKeeper.new,
);
