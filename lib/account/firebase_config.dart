import 'dart:io';

import 'package:firebase_core/firebase_core.dart';

import '../core/app_version.dart';

/// A Firebase project's public identifiers, from its `google-services.json`, or
/// `GoogleService-Info.plist` for iPhone.
/// They are not secrets: the database rules are what protects the records.
class FirebaseProject {
  const FirebaseProject({
    required this.options,
    required this.googleServerClientId,
  });

  final FirebaseOptions options;

  /// The "web client" ID in the same file, the `oauth_client` of type 3.
  final String googleServerClientId;
}

const _production = FirebaseProject(
  options: FirebaseOptions(
    apiKey: 'AIzaSyD2VXk11_PPsrW8iMgZwVpUTqcFyvAlzIY',
    appId: '1:67901106178:android:cf2aa94f8e51c502ee5f1b',
    messagingSenderId: '67901106178',
    projectId: 'habeat-mobile',
    storageBucket: 'habeat-mobile.firebasestorage.app',
  ),
  googleServerClientId:
      '67901106178-72qsvearb95acge3vkr0an15e141q4r2.apps.googleusercontent.com',
);

/// The same project for iPhone. `iosClientId` is also in
/// `ios/Runner/Info.plist`, turned around, so that Google can lead back here.
const iphoneProject = FirebaseProject(
  options: FirebaseOptions(
    apiKey: 'AIzaSyDb2d4EUCTuPveOGXOdrvDqlKvNwF09L4E',
    appId: '1:67901106178:ios:fbb977b5b95a2754ee5f1b',
    messagingSenderId: '67901106178',
    projectId: 'habeat-mobile',
    storageBucket: 'habeat-mobile.firebasestorage.app',
    iosBundleId: 'io.github.prokc.habeat',
    iosClientId:
        '67901106178-814thso2udrbbtt19jttf65qmnc1mjq1.apps.googleusercontent.com',
  ),
  googleServerClientId:
      '67901106178-72qsvearb95acge3vkr0an15e141q4r2.apps.googleusercontent.com',
);

/// Null until UAT has a Firebase project of its own. Never put production here:
/// testing must not be able to reach people's records.
const FirebaseProject? _uat = null;

/// Null when this app has no cloud. It then keeps everything on the phone.
final FirebaseProject? firebaseProject = isUat
    ? _uat
    : Platform.isIOS
    ? iphoneProject
    : _production;
