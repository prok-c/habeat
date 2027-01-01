import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:habeat/account/firebase_config.dart';
import 'package:habeat/core/app_version.dart';

/// Run with `--flavor uat` too, as CI does.
void main() {
  test('only the real app reaches the database with people\'s records', () {
    expect(appName, isUat ? 'Habeat UAT' : 'Habeat');
    expect(firebaseProject?.options.projectId == 'habeat-mobile', !isUat);
  });

  test('Google finds the way back to the iPhone app', () {
    final id = iphoneProject.options.iosClientId!;
    expect(
      File('ios/Runner/Info.plist').readAsStringSync(),
      contains('<string>${id.split('.').reversed.join('.')}</string>'),
    );
  });
}
