import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'doc_store.dart';

/// Test data that stands in for the person's own records, or null when it
/// doesn't. It is only in memory, so it never mixes with the real records, on
/// the phone or in the cloud, and is gone once the app closes.
class Trial extends Notifier<DocStore?> {
  @override
  DocStore? build() => null;

  void start(Map<String, Fields> docs) => state = MemoryDocStore({...docs});

  void stop() => state = null;
}

final trialProvider = NotifierProvider<Trial, DocStore?>(Trial.new);
