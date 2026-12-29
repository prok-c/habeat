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
        final json = jsonDecode(await file.readAsString()) as Map;
        for (final MapEntry(:key, :value) in json.entries) {
          docs[key as String] = (value as Map).cast<String, Object?>();
        }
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

  /// Saves one at a time. Each save writes a second file and swaps it in, so a
  /// crash midway leaves the previous version intact.
  @override
  Future<void> persist() {
    final json = jsonEncode(docs);
    return _lastSave = _lastSave.catchError((_) {}).then((_) async {
      final temp = File('${_file.path}.tmp');
      await temp.writeAsString(json, flush: true);
      await temp.rename(_file.path);
    });
  }
}
