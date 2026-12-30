import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

import 'file_doc_store.dart';

/// Settings that stay on this phone. They aren't part of the records, because
/// one phone may be loud or awake where another should be quiet.
class JsonFile {
  JsonFile._(this._file, this.content);

  /// Forgets everything. For tests.
  JsonFile.none() : this._(null, null);

  final File? _file;

  /// As it was when the app opened. Null if there was nothing to read.
  final Object? content;
  Future<void> _last = Future.value();

  static Future<JsonFile> open(File file) async {
    Object? content;
    try {
      if (await file.exists()) content = jsonDecode(await file.readAsString());
    } on Exception catch (error) {
      debugPrint('${file.path} is unreadable: $error');
    }
    return JsonFile._(file, content);
  }

  /// One at a time, so an older choice never lands on a newer one.
  Future<void> save(Object content) => _last = _last.then((_) async {
    final file = _file;
    if (file == null) return;
    try {
      await writeSafely(file, jsonEncode(content));
    } on FileSystemException catch (error) {
      debugPrint('${file.path} not saved: $error');
    }
  });
}
