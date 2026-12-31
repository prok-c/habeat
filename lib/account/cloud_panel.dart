import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/pixel.dart';
import '../core/theme.dart';
import '../data/trial.dart';
import 'account.dart';
import 'sign_in.dart';
import 'sign_in_button.dart';
import 'start_fresh.dart';

/// Signing in and out, and starting over. Only the last when there is no
/// [Cloud], and empty during a test, which has records of its own.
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
      messenger
        ..clearSnackBars()
        ..showSnackBar(SnackBar(content: Text('$failed${reasonOf(error)}')));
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

  Future<void> _deleteAccount() async {
    final messenger = ScaffoldMessenger.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete your account?'),
        content: Text(
          'This deletes your account and all your logs, routines, streaks and '
          "XP, online and on this phone. It can't be undone. To keep a copy, "
          'export your records first.\n\n'
          "${ref.read(accountProvider)!.way.label} will ask you to confirm it's "
          'you.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete forever'),
          ),
        ],
      ),
    );
    if (!(confirmed ?? false)) return;
    await ref.read(accountProvider.notifier).deleteAccount();
    messenger
      ..clearSnackBars()
      ..showSnackBar(
        const SnackBar(
          content: Text('Your account and its records are deleted.'),
        ),
      );
  }

  Future<void> _signIn(SignInWay way) async {
    setState(() => _busy = true);
    await signIn(context, ref, way);
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _startFresh() async {
    final messenger = ScaffoldMessenger.of(context);
    if (!await startFresh(context, ref)) return;
    messenger
      ..clearSnackBars()
      ..showSnackBar(
        const SnackBar(content: Text('All clear. Your camp starts fresh.')),
      );
  }

  @override
  Widget build(BuildContext context) {
    if (ref.watch(trialProvider) != null) return const SizedBox.shrink();
    final startFresh = TextButton(
      onPressed: _busy
          ? null
          : () => _run(
              _startFresh,
              "Couldn't finish starting fresh. Check your connection and try "
              'again.',
            ),
      child: const Text('Start fresh'),
    );
    final cloud = ref.watch(cloudProvider);
    if (cloud == null) {
      return Padding(
        padding: const EdgeInsets.only(top: 20),
        child: startFresh,
      );
    }
    final account = ref.watch(accountProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionTitle('Cloud save'),
        Text(
          account == null
              ? 'Sign in to keep your camp when you change phones.'
              : account.email.isEmpty
              ? 'Saving to your ${account.way.label} account'
              : 'Saving to ${account.email}',
          style: quietStyle,
        ),
        const SizedBox(height: 12),
        if (account != null || _busy)
          FilledButton(
            onPressed: _busy
                ? null
                : () => _run(_signOut, "Couldn't sign out. Please try again."),
            child: Text(_busy ? 'One moment...' : 'Sign out'),
          )
        else ...[
          for (final (index, way) in cloud.ways.indexed) ...[
            if (index > 0) const SizedBox(height: 8),
            SignInButton(way, onPressed: () => _signIn(way)),
          ],
          if (cloud.ways.length > 1) ...[
            const SizedBox(height: 8),
            const Text(sameWayNote, style: quietStyle),
          ],
        ],
        const SizedBox(height: 8),
        Wrap(
          alignment: WrapAlignment.spaceEvenly,
          children: [
            startFresh,
            if (account != null)
              TextButton(
                style: TextButton.styleFrom(foregroundColor: AppColors.danger),
                onPressed: _busy
                    ? null
                    : () => _run(
                        _deleteAccount,
                        "Couldn't finish deleting your account. Please try "
                        'again.',
                      ),
                child: const Text('Delete account'),
              ),
          ],
        ),
      ],
    );
  }
}
