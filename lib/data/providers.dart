import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../account/account.dart';
import 'doc_store.dart';

/// The signed-in person's records, or the ones on this phone.
final docStoreProvider = Provider<DocStore>((ref) {
  final account = ref.watch(accountProvider);
  final cloud = ref.watch(cloudProvider);
  return account == null || cloud == null
      ? ref.watch(localStoreProvider)
      : cloud.storeOf(account);
});
