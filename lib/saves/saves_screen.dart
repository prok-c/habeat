import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/dates.dart';
import '../core/pixel.dart';
import '../core/theme.dart';
import '../game/progress_provider.dart';
import 'save_repository.dart';

class SavesScreen extends ConsumerWidget {
  const SavesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final saves = ref.watch(savesProvider).value;
    final manual = {
      for (final save in saves ?? const <Save>[])
        if (manualSlots.contains(save.id)) save.id: save,
    };
    final automatic = [
      for (final save in saves ?? const <Save>[])
        if (!manualSlots.contains(save.id)) save,
    ];
    return Scaffold(
      appBar: AppBar(title: const Text('Save')),
      body: saves == null
          ? const Center(child: CircularProgressIndicator())
          : SafeArea(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                children: [
                  const Center(child: Sprite('fire', size: 96)),
                  const SizedBox(height: 12),
                  FilledButton(
                    onPressed: () => _askToSave(context, manual),
                    child: const Text('Save now'),
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Every change also saves by itself',
                    textAlign: TextAlign.center,
                    style: quietStyle,
                  ),
                  const SectionTitle('Your saves'),
                  for (final slot in manualSlots)
                    if (manual[slot] case final save?)
                      _SaveRow(save)
                    else
                      _EmptySlot(
                        onSave: () => _askToSave(context, manual, slot: slot),
                      ),
                  const SectionTitle('Autosaves', trailing: 'One a day'),
                  if (automatic.isEmpty)
                    const Text(
                      'The first one is made the next time you open the app '
                      'with something in it.',
                      style: quietStyle,
                    ),
                  for (final save in automatic) _SaveRow(save),
                ],
              ),
            ),
    );
  }

  void _askToSave(
    BuildContext context,
    Map<String, Save> manual, {
    String? slot,
  }) => showDialog<void>(
    context: context,
    builder: (_) => _SaveDialog(manual: manual, slot: slot),
  );
}

class _Row extends StatelessWidget {
  const _Row({
    required this.title,
    required this.subtitle,
    required this.action,
    required this.onAction,
  });

  final String title;
  final String subtitle;
  final String action;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Panel(
      padding: const EdgeInsets.fromLTRB(16, 10, 12, 10),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title),
                Text(subtitle, style: quietStyle),
              ],
            ),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.emptyDay,
              foregroundColor: AppColors.text,
              minimumSize: const Size(48, 48),
            ),
            onPressed: onAction,
            child: Text(action),
          ),
        ],
      ),
    ),
  );
}

class _EmptySlot extends StatelessWidget {
  const _EmptySlot({required this.onSave});

  final VoidCallback onSave;

  @override
  Widget build(BuildContext context) => _Row(
    title: 'Empty slot',
    subtitle: 'Save here any time',
    action: 'Save',
    onAction: onSave,
  );
}

class _SaveRow extends ConsumerWidget {
  const _SaveRow(this.save);

  final Save save;

  @override
  Widget build(BuildContext context, WidgetRef ref) => _Row(
    title: save.name,
    subtitle:
        '${save.savedAt.day} ${monthNames[save.savedAt.month - 1]}, '
        '${_time(save.savedAt)}, LV ${save.level}',
    action: 'Load',
    onAction: () => _confirmLoad(context, ref),
  );

  Future<void> _confirmLoad(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Load ${save.name}?'),
        content: Text(
          'Everything goes back to ${longDate(save.savedAt)} at '
          '${_time(save.savedAt)}. What you have now is saved first, as '
          '"Before last load".',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Load'),
          ),
        ],
      ),
    );
    final progress = ref.read(progressProvider);
    if (confirmed != true || progress == null || !context.mounted) return;
    await _attempt(
      context,
      ref,
      () => ref.read(saveRepositoryProvider).load(save, progress),
      done: 'Loaded ${save.name}',
      failed: "Couldn't load it. Please try again.",
    );
  }
}

String _time(DateTime time) =>
    '${time.hour}:${time.minute.toString().padLeft(2, '0')}';

Future<void> _attempt(
  BuildContext context,
  WidgetRef ref,
  Future<void> Function() action, {
  required String done,
  required String failed,
}) async {
  final messenger = ScaffoldMessenger.of(context);
  var message = done;
  try {
    await action();
  } on Exception catch (error) {
    debugPrint('$failed $error');
    message = failed;
  }
  if (context.mounted) ref.invalidate(savesProvider);
  messenger
    ..clearSnackBars()
    ..showSnackBar(SnackBar(content: Text(message)));
}

/// Asks for a name and, when every slot is taken, which save to replace.
class _SaveDialog extends ConsumerStatefulWidget {
  const _SaveDialog({required this.manual, this.slot});

  final Map<String, Save> manual;
  final String? slot;

  @override
  ConsumerState<_SaveDialog> createState() => _SaveDialogState();
}

class _SaveDialogState extends ConsumerState<_SaveDialog> {
  final _name = TextEditingController();
  late final _isFull = manualSlots.every(widget.manual.containsKey);
  late String _slot =
      widget.slot ??
      manualSlots.where((s) => !widget.manual.containsKey(s)).firstOrNull ??
      manualSlots.reduce(
        (a, b) => widget.manual[a]!.savedAt.isBefore(widget.manual[b]!.savedAt)
            ? a
            : b,
      );

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final progress = ref.read(progressProvider);
    if (progress == null) return;
    final typed = _name.text.trim();
    final name = typed.isEmpty ? 'My save' : typed;
    final saves = ref.read(saveRepositoryProvider);
    await _attempt(
      context,
      ref,
      () => saves.save(_slot, name, progress),
      done: 'Saved $name',
      failed: "Couldn't save. Check your phone's free space.",
    );
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Save now'),
    scrollable: true,
    content: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextField(
          controller: _name,
          autofocus: true,
          maxLength: maxSaveNameLength,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(labelText: 'Name'),
          onSubmitted: (_) => _save(),
        ),
        if (_isFull) ...[
          const Text('Replaces', style: quietStyle),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: [
              for (final slot in manualSlots)
                ChoiceChip(
                  label: Text(widget.manual[slot]!.name),
                  selected: slot == _slot,
                  onSelected: (_) => setState(() => _slot = slot),
                ),
            ],
          ),
        ],
      ],
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(onPressed: _save, child: const Text('Save')),
    ],
  );
}
