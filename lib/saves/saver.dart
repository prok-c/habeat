import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/providers.dart';

const autosaveEvery = Duration(minutes: 1);

/// Saving takes a blink, so its message stays up long enough to read.
const _savingShownFor = Duration(milliseconds: 700);
const _savedShownFor = Duration(seconds: 2);

enum SaveStatus { idle, saving, saved, failed }

/// Saves every minute while the app is open, when it is left, and when asked.
class Saver extends Notifier<SaveStatus> {
  Timer? _autosave;
  Timer? _next;

  @override
  SaveStatus build() {
    final lifecycle = AppLifecycleListener(
      onPause: () {
        _autosave?.cancel();
        save();
      },
      onResume: _startAutosave,
    );
    ref.onDispose(() {
      lifecycle.dispose();
      _autosave?.cancel();
      _next?.cancel();
    });
    _startAutosave();
    return SaveStatus.idle;
  }

  void _startAutosave() {
    _autosave?.cancel();
    _autosave = Timer.periodic(autosaveEvery, (_) => save());
  }

  Future<void> save() async {
    if (state == SaveStatus.saving) return;
    _next?.cancel();
    state = SaveStatus.saving;
    var result = SaveStatus.saved;
    try {
      await ref.read(docStoreProvider).save();
    } on Exception catch (error) {
      debugPrint('Saving failed: $error');
      result = SaveStatus.failed;
    }
    if (!ref.mounted) return;
    _next = Timer(_savingShownFor, () {
      state = result;
      // A failure stays up until a save works.
      if (result == SaveStatus.failed) return;
      _next = Timer(_savedShownFor, () => state = SaveStatus.idle);
    });
  }
}

final saverProvider = NotifierProvider<Saver, SaveStatus>(Saver.new);
