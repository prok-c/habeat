import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../account/account.dart';
import 'doc_store.dart';
import 'trial.dart';

/// Test data while it is being tried out, otherwise the signed-in person's
/// records, or the ones on this phone.
final docStoreProvider = Provider<DocStore>((ref) {
  if (ref.watch(trialProvider) case final trial?) return trial;
  final account = ref.watch(accountProvider);
  final cloud = ref.watch(cloudProvider);
  return account == null || cloud == null
      ? ref.watch(localStoreProvider)
      : cloud.storeOf(account);
});
