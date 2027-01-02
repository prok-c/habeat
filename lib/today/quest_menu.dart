import 'package:material_ui/material_ui.dart';

import '../core/pixel.dart';
import '../core/theme.dart';

/// The three dots at the end of every quest, which open a menu to edit or
/// delete it.
class QuestMenu extends StatelessWidget {
  const QuestMenu({
    super.key,
    required this.name,
    required this.editDetail,
    required this.deleteDetail,
    required this.editor,
    required this.onDelete,
  });

  final String name;

  /// What can be edited.
  final String editDetail;

  /// What deleting means for the records.
  final String deleteDetail;

  /// An [EditSheet].
  final WidgetBuilder editor;

  /// Deletes the quest at once, and returns how to undo that.
  final VoidCallback Function() onDelete;

  Future<void> _open(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    var choice = await _showSheet(
      context,
      (_) =>
          _Menu(name: name, editDetail: editDetail, deleteDetail: deleteDetail),
    );
    if (choice == _Choice.edit && context.mounted) {
      choice = await _showSheet(context, editor);
    }
    if (choice != _Choice.delete || !context.mounted) return;
    final undo = onDelete();
    offerUndo(messenger, '$name deleted', undo);
  }

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: 'Edit or delete $name',
    onPressed: () => _open(context),
    icon: const PixelIcon('more', color: AppColors.quietText),
  );
}

/// Says what was just done to a quest, with a button to undo it.
void offerUndo(
  ScaffoldMessengerState messenger,
  String text,
  VoidCallback undo,
) => messenger
  ..clearSnackBars()
  ..showSnackBar(
    SnackBar(
      content: Text(text),
      persist: false,
      duration: const Duration(seconds: 7),
      action: SnackBarAction(label: 'Undo', onPressed: undo),
    ),
  );

enum _Choice { edit, delete }

Future<_Choice?> _showSheet(BuildContext context, WidgetBuilder builder) =>
    showModalBottomSheet<_Choice>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppColors.card,
      shape: const Border(top: BorderSide(width: 4, color: AppColors.outline)),
      builder: (context) => Padding(
        // Stays above the keyboard.
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
            child: builder(context),
          ),
        ),
      ),
    );

class _Title extends StatelessWidget {
  const _Title(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: Semantics(
          header: true,
          child: Text(text, style: Theme.of(context).textTheme.titleLarge),
        ),
      ),
      IconButton(
        tooltip: 'Close',
        onPressed: () => Navigator.pop(context),
        icon: const PixelIcon('close', color: AppColors.quietText),
      ),
    ],
  );
}

class _Menu extends StatelessWidget {
  const _Menu({
    required this.name,
    required this.editDetail,
    required this.deleteDetail,
  });

  final String name;
  final String editDetail;
  final String deleteDetail;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _Title(name),
      _Row(
        icon: 'edit',
        text: 'Edit',
        detail: editDetail,
        onTap: () => Navigator.pop(context, _Choice.edit),
      ),
      _Row(
        icon: 'delete',
        text: 'Delete',
        detail: deleteDetail,
        color: AppColors.danger,
        onTap: () => Navigator.pop(context, _Choice.delete),
      ),
    ],
  );
}

class _Row extends StatelessWidget {
  const _Row({
    required this.icon,
    required this.text,
    required this.detail,
    this.color = AppColors.text,
    required this.onTap,
  });

  final String icon;
  final String text;
  final String detail;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Semantics(
      button: true,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Row(
            spacing: 16,
            children: [
              PixelIcon(icon, color: color),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(text, style: TextStyle(color: color)),
                    Text(detail, style: quietStyle),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// The fields of a quest, opened by its [QuestMenu].
class EditSheet extends StatelessWidget {
  const EditSheet({super.key, required this.onSave, required this.child});

  /// Null while there is something to fill in first.
  final VoidCallback? onSave;
  final Widget child;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const _Title('Edit quest'),
      child,
      const SizedBox(height: 16),
      FilledButton(onPressed: onSave, child: const Text('Save')),
      const SizedBox(height: 4),
      TextButton.icon(
        style: TextButton.styleFrom(
          foregroundColor: AppColors.danger,
          minimumSize: const Size(48, 52),
        ),
        onPressed: () => Navigator.pop(context, _Choice.delete),
        icon: const PixelIcon('delete', color: AppColors.danger),
        label: const Text('Delete quest'),
      ),
    ],
  );
}
