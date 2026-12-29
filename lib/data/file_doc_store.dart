import 'dart:convert';
import 'dart:io';

import 'doc_store.dart';

/// Keeps all records in one JSON file on the phone.
class FileDocStore extends MemoryDocStore {
  FileDocStore._(this._file, super.docs);

  final File _file;
  Future<void> _lastSave = Future.value();

  static Future<FileDocStore> open(File file) async {
    final docs = <String, Fields>{};
    if (await file.exists()) {
      try {
        docs.addAll(docsFromJson(jsonDecode(await file.readAsString())));
      } on Object catch (error) {
        // Keep an unreadable file for recovery instead of saving over it.
        if (error is! FormatException && error is! TypeError) rethrow;
        docs.clear();
        final stamp = DateTime.now().millisecondsSinceEpoch;
        await file.rename('${file.path}.unreadable-$stamp');
      }
    }
    return FileDocStore._(file, docs);
  }

  /// Saves one at a time, so an older version never lands on a newer one.
  @override
  Future<void> persist() {
    final json = jsonEncode(docs);
    return _lastSave = _lastSave
        .catchError((_) {})
        .then((_) => writeSafely(_file, json));
  }
}

/// Writes a second file and swaps it in, so a crash midway leaves the previous
/// version intact.
Future<void> writeSafely(File file, String text) async {
  final temp = File('${file.path}.tmp');
  await temp.writeAsString(text, flush: true);
  await temp.rename(file.path);
}
