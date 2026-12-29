import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

import 'app.dart';
import 'data/file_doc_store.dart';
import 'data/providers.dart';
import 'focus/focus_alerts.dart';
import 'saves/save_repository.dart';
import 'saves/save_storage.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks([
      'Jersey 10',
    ], await rootBundle.loadString('assets/fonts/OFL.txt'));
  });
  final folder = await getApplicationSupportDirectory();
  final store = await FileDocStore.open(File('${folder.path}/habeat.json'));
  final saves = FileSaveStorage(Directory('${folder.path}/saves'));
  runApp(
    ProviderScope(
      overrides: [
        docStoreProvider.overrideWithValue(store),
        saveStorageProvider.overrideWithValue(saves),
        focusAlertsProvider.overrideWithValue(NotificationAlerts()),
      ],
      child: const HabeatApp(),
    ),
  );
}
