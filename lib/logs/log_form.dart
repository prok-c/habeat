import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/theme.dart';
import 'log_models.dart';
import 'log_repository.dart';

/// Creates a log, or renames [existing].
Future<void> showLogForm(
  BuildContext context, {
  required int year,
  Log? existing,
}) => showDialog(
  context: context,
  builder: (_) => _LogForm(year: year, existing: existing),
);

class _LogForm extends ConsumerStatefulWidget {
  const _LogForm({required this.year, this.existing});

  final int year;
  final Log? existing;

  @override
  ConsumerState<_LogForm> createState() => _LogFormState();
}

class _LogFormState extends ConsumerState<_LogForm> {
  final _form = GlobalKey<FormState>();
  late final _title = TextEditingController(text: widget.existing?.title);
  late final _year = TextEditingController(text: '${widget.year}');

  @override
  void dispose() {
    _title.dispose();
    _year.dispose();
    super.dispose();
  }

  void _save() {
    if (!_form.currentState!.validate()) return;
    final logs = ref.read(logRepositoryProvider);
    final title = _title.text.trim();
    if (widget.existing case final log?) {
      logs.renameLog(log.id, title);
    } else {
      logs.createLog(title: title, year: int.parse(_year.text));
    }
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.existing == null ? 'New log' : 'Rename log'),
    content: Form(
      key: _form,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextFormField(
            controller: _title,
            autofocus: true,
            maxLength: maxTitleLength,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(labelText: 'Title'),
            validator: (value) =>
                (value ?? '').trim().isEmpty ? 'Enter a title' : null,
            onFieldSubmitted: (_) => _save(),
          ),
          if (widget.existing == null)
            TextFormField(
              controller: _year,
              keyboardType: TextInputType.number,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(4),
              ],
              decoration: const InputDecoration(labelText: 'Year'),
              validator: (value) {
                final year = int.tryParse(value ?? '') ?? 0;
                return year < 2000 || year > 2100
                    ? 'Enter a year from 2000 to 2100'
                    : null;
              },
            ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel', style: TextStyle(color: Colors.white)),
      ),
      TextButton(
        onPressed: _save,
        child: Text(
          widget.existing == null ? 'Create' : 'Save',
          style: const TextStyle(color: AppColors.create),
        ),
      ),
    ],
  );
}
