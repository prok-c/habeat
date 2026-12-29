import 'package:firebase_core/firebase_core.dart';

/// The Firebase project's public identifiers, from its `google-services.json`.
/// They are not secrets: the database rules are what protects the records.
/// While this is null the app runs without sign-in.
const FirebaseOptions? firebaseOptions = null;

/// The "web client" ID in the same file.
const googleServerClientId = '';
