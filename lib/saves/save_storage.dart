import 'dart:io';

import '../data/file_doc_store.dart';

/// Where saves are kept, apart from the records they are copies of.
abstract interface class SaveStorage {
  /// The text of every save, by id.
  Future<Map<String, String>> readAll();
  Future<void> write(String id, String text);
  Future<void> delete(String id);
}

class MemorySaveStorage implements SaveStorage {
  final saves = <String, String>{};

  @override
  Future<Map<String, String>> readAll() async => {...saves};

  @override
  Future<void> write(String id, String text) async => saves[id] = text;

  @override
  Future<void> delete(String id) async => saves.remove(id);
}

/// One JSON file per save.
class FileSaveStorage implements SaveStorage {
  const FileSaveStorage(this._folder);

  final Directory _folder;
  static const _extension = '.json';

  File _file(String id) => File('${_folder.path}/$id$_extension');

  @override
  Future<Map<String, String>> readAll() async {
    if (!await _folder.exists()) return {};
    final saves = <String, String>{};
    await for (final file in _folder.list()) {
      final name = file.uri.pathSegments.last;
      if (file is! File || !name.endsWith(_extension)) continue;
      try {
        saves[name.substring(0, name.length - _extension.length)] = await file
            .readAsString();
      } on FileSystemException {
        // One damaged file shouldn't hide the other saves.
      }
    }
    return saves;
  }

  @override
  Future<void> write(String id, String text) async {
    await _folder.create(recursive: true);
    await writeSafely(_file(id), text);
  }

  @override
  Future<void> delete(String id) async {
    final file = _file(id);
    if (await file.exists()) await file.delete();
  }
}
