import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Tests use the real font, so that text takes the space it does on a phone.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  TestWidgetsFlutterBinding.ensureInitialized();
  final font = await File('assets/fonts/Jersey10-Regular.ttf').readAsBytes();
  final loader = FontLoader('Jersey10')
    ..addFont(Future.value(ByteData.sublistView(font)));
  await loader.load();
  await testMain();
}
