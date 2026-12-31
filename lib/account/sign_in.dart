import 'dart:async';

import 'package:firebase_core/firebase_core.dart' show FirebaseException;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../routine/routine_screen.dart';
import 'account.dart';

/// Signs in and says how it went. Null when it didn't work out.
Future<SignedIn?> signIn(
  BuildContext context,
  WidgetRef ref,
  SignInWay way, {
  bool isReturning = false,
}) async {
  final messenger = ScaffoldMessenger.of(context);
  final navigator = Navigator.of(context);
  void say(String text, {SnackBarAction? action}) => messenger
    ..clearSnackBars()
    ..showSnackBar(
      SnackBar(
        content: Text(text),
        action: action,
        persist: false,
        duration: Duration(seconds: action == null ? 4 : 10),
      ),
    );

  final SignedIn found;
  try {
    found = await ref.read(accountProvider.notifier).signIn(way);
  } on Exception catch (error) {
    debugPrint('Signing in failed: $error');
    say(
      "Couldn't sign in. Everything is still on this phone.${reasonOf(error)}",
    );
    return null;
  }
  if (found.combinedRoutines) {
    say(
      '${isReturning ? 'Welcome back! ' : ''}Your routines are combined.',
      action: SnackBarAction(
        label: 'Check',
        onPressed: () => navigator.push(
          MaterialPageRoute<void>(builder: (_) => const RoutineScreen()),
        ),
      ),
    );
  } else if (isReturning) {
    say(
      found.hadCamp
          ? 'Welcome back!'
          : 'That account has no camp yet, so this is a new one.',
    );
  }
  return found;
}

/// Why something with the account failed, to go after the message, or nothing
/// when it isn't known.
String reasonOf(Exception error) => switch (error) {
  FirebaseException(code: 'user-mismatch') => ' (that was a different account)',
  FirebaseException(code: 'account-exists-with-different-credential') =>
    ' (this email already has a camp, signed in the other way)',
  FirebaseException(:final code) => ' ($code)',
  GoogleStopped(reason: final reason?) => ' (Google: $reason)',
  TimeoutException() => ' (no answer from the cloud)',
  _ => '',
};
