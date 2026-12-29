import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'doc_store.dart';

/// Set once in `main`, or per test.
final docStoreProvider = Provider<DocStore>(
  (ref) => throw UnimplementedError('docStoreProvider must be overridden'),
);
