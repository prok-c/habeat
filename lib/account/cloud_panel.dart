import 'dart:async';

import 'package:firebase_core/firebase_core.dart' show FirebaseException;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/pixel.dart';
import '../core/theme.dart';
import 'account.dart';

/// Signing in and out. Empty when there is no [Cloud].
class CloudPanel extends ConsumerStatefulWidget {
  const CloudPanel({super.key});

  @override
  ConsumerState<CloudPanel> createState() => _CloudPanelState();
}

class _CloudPanelState extends ConsumerState<CloudPanel> {
  var _busy = false;

  Future<void> _run(Future<void> Function() action, String failed) async {
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    try {
      await action();
    } on Exception catch (error) {
      debugPrint('$failed $error');
      final reason = switch (error) {
        FirebaseException(:final code) => ' ($code)',
        TimeoutException() => ' (no answer from the cloud)',
        _ => '',
      };
      messenger
        ..clearSnackBars()
        ..showSnackBar(SnackBar(content: Text('$failed$reason')));
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _signOut() async {
    final synced = await ref.read(cloudProvider)!.isSynced();
    if (!mounted) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Sign out?'),
        content: Text(
          synced
              ? 'Your records are safe in the cloud. They leave this phone '
                    'until you sign in again.'
              : 'Some changes have not reached the cloud yet. Signing out now '
                    'loses them.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(synced ? 'Sign out' : 'Sign out anyway'),
          ),
        ],
      ),
    );
    if (confirmed ?? false) {
      await ref.read(accountProvider.notifier).signOut();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (ref.watch(cloudProvider) == null) return const SizedBox.shrink();
    final account = ref.watch(accountProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionTitle('Cloud save'),
        Text(
          account == null
              ? 'Sign in to keep your camp when you change phones.'
              : 'Saving to ${account.email}',
          style: quietStyle,
        ),
        const SizedBox(height: 12),
        FilledButton(
          onPressed: _busy
              ? null
              : () => account == null
                    ? _run(
                        ref.read(accountProvider.notifier).signIn,
                        "Couldn't sign in. Everything is still on this phone.",
                      )
                    : _run(_signOut, "Couldn't sign out. Please try again."),
          child: Text(
            _busy
                ? 'One moment...'
                : account == null
                ? 'Sign in with Google'
                : 'Sign out',
          ),
        ),
      ],
    );
  }
}
