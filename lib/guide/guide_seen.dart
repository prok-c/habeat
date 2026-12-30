import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Remembers on this phone that the guide has been shown.
class GuideSeen {
  GuideSeen._(this._file, this.value);

  /// Never shows the guide by itself. For tests.
  GuideSeen.already() : this._(null, true);

  final File? _file;
  bool value;

  static Future<GuideSeen> open(File file) async =>
      GuideSeen._(file, await file.exists());

  Future<void> remember() async {
    value = true;
    try {
      await _file?.create();
    } on FileSystemException catch (error) {
      // It is shown once more, which does no harm.
      debugPrint('The guide will show again: $error');
    }
  }
}

final guideSeenProvider = Provider((ref) => GuideSeen.already());
