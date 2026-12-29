import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

import 'account/account.dart';
import 'account/firebase_cloud.dart';
import 'account/firebase_config.dart';
import 'app.dart';
import 'data/file_doc_store.dart';
import 'focus/focus_alerts.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks([
      'Jersey 10',
    ], await rootBundle.loadString('assets/fonts/OFL.txt'));
  });
  final folder = await getApplicationSupportDirectory();
  final store = await FileDocStore.open(File('${folder.path}/habeat.json'));
  final options = firebaseOptions;
  final cloud = options == null
      ? null
      : await FirebaseCloud.start(
          options,
          serverClientId: googleServerClientId,
        );
  runApp(
    ProviderScope(
      overrides: [
        localStoreProvider.overrideWithValue(store),
        cloudProvider.overrideWithValue(cloud),
        focusAlertsProvider.overrideWithValue(NotificationAlerts()),
      ],
      child: const HabeatApp(),
    ),
  );
}
