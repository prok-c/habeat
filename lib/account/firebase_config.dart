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

/// The same project for iPhone. Null until the iPhone app is registered in it.
/// Its `iosClientId` also goes into `ios/Runner/Info.plist`, turned around.
const FirebaseProject? _iphone = null;

/// Null until UAT has a Firebase project of its own. Never put production here:
/// testing must not be able to reach people's records.
const FirebaseProject? _uat = null;

/// Null when this app has no cloud. It then keeps everything on the phone.
final FirebaseProject? firebaseProject = isUat
    ? _uat
    : Platform.isIOS
    ? _iphone
    : _production;
