import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/theme.dart';
import '../data/providers.dart';
import '../export/export_panel.dart';
import 'account.dart';

/// Asks first, then deletes every record. The account stays. False when the
/// person backs out.
Future<bool> startFresh(BuildContext context, WidgetRef ref) async {
  final isSignedIn = ref.read(accountProvider) != null;
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (_) => _StartFreshDialog(isSignedIn: isSignedIn),
  );
  if (!(confirmed ?? false)) return false;
  final store = ref.read(docStoreProvider);
  await store.putAll(const {}, removeOthers: true).timeout(deleteWait);
  // On the phone there is a spare copy, which a save clears too.
  if (!isSignedIn) await store.save();
  return true;
}

class _StartFreshDialog extends ConsumerStatefulWidget {
  const _StartFreshDialog({required this.isSignedIn});

  final bool isSignedIn;

  @override
  ConsumerState<_StartFreshDialog> createState() => _StartFreshDialogState();
}

class _StartFreshDialogState extends ConsumerState<_StartFreshDialog> {
  var _busy = false;
  String? _exportFailed;

  Future<void> _export() async {
    setState(() {
      _busy = true;
      _exportFailed = null;
    });
    final worked = await exportRecords(ref);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _exportFailed = worked ? null : exportFailed;
    });
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Start fresh?'),
    scrollable: true,
    content: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          widget.isSignedIn
              ? 'This deletes all your logs, routines, tasks, streaks and XP, '
                    'online and on this phone. You stay signed in.'
              : 'This deletes all your logs, routines, tasks, streaks and XP '
                    'from this phone.',
        ),
        const SizedBox(height: 14),
        const Text(
          "It can't be undone.",
          style: TextStyle(color: AppColors.danger),
        ),
        const SizedBox(height: 20),
        FilledButton(
          onPressed: _busy ? null : _export,
          child: Text(_busy ? 'One moment...' : 'Export a copy first'),
        ),
        if (_exportFailed case final failed?) Text(failed, style: quietStyle),
        const SizedBox(height: 8),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
          onPressed: _busy ? null : () => Navigator.pop(context, true),
          child: const Text(
            'Delete it all and start fresh',
            textAlign: TextAlign.center,
          ),
        ),
        const SizedBox(height: 8),
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Cancel'),
        ),
      ],
    ),
  );
}
