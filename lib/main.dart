import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

import 'app.dart';
import 'data/file_doc_store.dart';
import 'data/providers.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final folder = await getApplicationSupportDirectory();
  final store = await FileDocStore.open(File('${folder.path}/habeat.json'));
  runApp(
    ProviderScope(
      overrides: [docStoreProvider.overrideWithValue(store)],
      child: const HabeatApp(),
    ),
  );
}
