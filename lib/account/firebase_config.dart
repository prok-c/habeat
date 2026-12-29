import 'package:firebase_core/firebase_core.dart';

/// The Firebase project's public identifiers, from its `google-services.json`.
/// They are not secrets: the database rules are what protects the records.
const firebaseOptions = FirebaseOptions(
  apiKey: 'AIzaSyD2VXk11_PPsrW8iMgZwVpUTqcFyvAlzIY',
  appId: '1:67901106178:android:cf2aa94f8e51c502ee5f1b',
  messagingSenderId: '67901106178',
  projectId: 'habeat-mobile',
  storageBucket: 'habeat-mobile.firebasestorage.app',
);

/// The "web client" ID in the same file, the `oauth_client` of type 3.
const googleServerClientId =
    '67901106178-72qsvearb95acge3vkr0an15e141q4r2.apps.googleusercontent.com';
