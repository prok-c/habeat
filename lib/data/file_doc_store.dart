import 'dart:convert';
import 'dart:io';

import 'doc_store.dart';

/// Keeps all records in one JSON file on the phone. Each [save] also refreshes
/// a spare copy, which is used if the main file can't be read.
class FileDocStore extends MemoryDocStore {
  FileDocStore._(this._file, super.docs);

  final File _file;
  Future<void> _lastWrite = Future.value();

  static File _spare(File file) => File('${file.path}.spare');

  static Future<FileDocStore> open(File file) async {
    final docs = await _read(file) ?? await _read(_spare(file)) ?? {};
    return FileDocStore._(file, docs);
  }

  /// The records in [file], or null when it is missing or damaged.
  static Future<Map<String, Fields>?> _read(File file) async {
    if (!await file.exists()) return null;
    try {
      return docsFromJson(jsonDecode(await file.readAsString()));
    } on Object catch (error) {
      if (error is! FormatException &&
          error is! TypeError &&
          error is! FileSystemException) {
        rethrow;
      }
      // Keep it for recovery instead of saving over it.
      final stamp = DateTime.now().millisecondsSinceEpoch;
      await file.rename('${file.path}.unreadable-$stamp');
      return null;
    }
  }

  @override
  Future<void> persist() => _write([_file]);

  @override
  Future<void> save() => _write([_file, _spare(_file)]);

  /// Writes one at a time, so an older version never lands on a newer one.
  Future<void> _write(List<File> files) {
    final json = jsonEncode(docs);
    return _lastWrite = _lastWrite.catchError((_) {}).then((_) async {
      for (final file in files) {
        await writeSafely(file, json);
      }
    });
  }
}

/// Writes a second file and swaps it in, so a crash midway leaves the previous
/// version intact.
Future<void> writeSafely(File file, String text) async {
  final temp = File('${file.path}.tmp');
  await temp.writeAsString(text, flush: true);
  await temp.rename(file.path);
}
