import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/doc_store.dart';

class Account {
  const Account({required this.uid, required this.email});

  final String uid;
  final String email;
}

/// Signing in and the online copy that comes with it.
abstract interface class Cloud {
  /// Who is signed in on this phone, also when offline.
  Account? get account;

  /// Null when the person backs out.
  Future<Account?> signIn();

  /// Also removes the records from this phone. They stay in the cloud.
  Future<void> signOut();

  /// Asks for the Google account again, as deleting an account needs. False
  /// when the person backs out.
  Future<bool> confirmIdentity();

  /// Deletes the signed-in account and its records, in the cloud and here.
  Future<void> deleteAccount();

  /// Whether every change has reached the cloud.
  Future<bool> isSynced();

  DocStore storeOf(Account account);

  /// Adds records to the account and waits until they arrive.
  Future<void> upload(Account account, Map<String, Fields> docs);
}

/// How long signing in waits for the cloud, which itself would wait forever.
const uploadWait = Duration(seconds: 20);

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
      await _cloud.upload(account, {...local.docs});
      if (ref.mounted && state?.uid == account.uid) await local.clear();
    } on Object catch (error) {
      // They stay on the phone, for the next time the app opens.
      debugPrint('Moving records to the cloud failed: $error');
    }
  }

  /// False when the person backs out.
  Future<bool> signIn() async {
    final local = ref.read(localStoreProvider);
    final account = await _cloud.signIn();
    if (account == null) return false;
    try {
      await _cloud.upload(account, {...local.docs}).timeout(uploadWait);
    } on Object {
      await _cloud.signOut();
      rethrow;
    }
    await local.clear();
    state = account;
    return true;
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

  /// False when the person backs out. After a failure the account is still
  /// there, though some records may be gone, and trying again finishes it.
  Future<bool> deleteAccount() async {
    if (!await _cloud.confirmIdentity()) return false;
    // Off the account first, so nothing writes to it while it is deleted.
    final account = state;
    state = null;
    try {
      await _cloud.deleteAccount().timeout(deleteWait);
    } on Object {
      state = account;
      rethrow;
    }
    return true;
  }
}

final accountProvider = NotifierProvider<AccountKeeper, Account?>(
  AccountKeeper.new,
);
