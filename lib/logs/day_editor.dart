import 'dart:ui';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/dates.dart';
import '../core/palette.dart';
import '../core/theme.dart';
import '../core/today.dart';
import 'log_models.dart';
import 'log_repository.dart';

/// Edits one day of [log], over a blurred view of the screen behind it.
Future<void> showDayEditor(
  BuildContext context, {
  required Log log,
  required DateTime day,
}) => showGeneralDialog(
  context: context,
  barrierDismissible: true,
  barrierLabel: 'Close',
  barrierColor: Colors.black54,
  pageBuilder: (_, _, _) => BackdropFilter(
    filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
    child: DayEditor(log: log, day: day),
  ),
);

class DayEditor extends ConsumerStatefulWidget {
  const DayEditor({super.key, required this.log, required this.day});

  final Log log;
  final DateTime day;

  @override
  ConsumerState<DayEditor> createState() => _DayEditorState();
}

class _DayEditorState extends ConsumerState<DayEditor> {
  late final LogRepository _logs = ref.read(logRepositoryProvider);
  late DateTime _day = widget.day;
  final _note = TextEditingController();
  final _hex = TextEditingController();
  final _tag = TextEditingController();
  String? _hexError;

  /// The note as last saved, to tell whether there is anything to save.
  var _savedNote = '';

  DayEntry get _entry =>
      ref.read(daysProvider(widget.log.id)).value?[dateKey(_day)] ??
      DayEntry.empty;

  @override
  void initState() {
    super.initState();
    _logs;
    _loadNote();
  }

  @override
  void dispose() {
    // Closing the editor any way, including the back gesture, keeps the note.
    // Saving waits a moment because widgets can't be rebuilt during dispose.
    if (_note.text != _savedNote) {
      final (logs, id, day, note) = (_logs, widget.log.id, _day, _note.text);
      Future.microtask(() => logs.setNote(id, day, note));
    }
    _note.dispose();
    _hex.dispose();
    _tag.dispose();
    super.dispose();
  }

  void _loadNote() {
    _savedNote = _entry.note;
    _note.text = _savedNote;
    _hex.clear();
    _tag.clear();
    _hexError = null;
  }

  void _saveNote() {
    if (_note.text == _savedNote) return;
    _savedNote = _note.text;
    _logs.setNote(widget.log.id, _day, _savedNote);
  }

  void _goTo(DateTime day) {
    _saveNote();
    setState(() {
      _day = day;
      _loadNote();
    });
  }

  void _setHex(String text) {
    final hex = normalizeHex(text);
    setState(() => _hexError = hex == null ? 'Use six digits: 5EAD42' : null);
    if (hex != null) _logs.setColor(widget.log.id, _day, hex);
  }

  void _addTag(List<String> tags) {
    final tag = _tag.text.trim();
    _tag.clear();
    if (tag.isEmpty || tags.contains(tag)) return;
    _logs.setTags(widget.log.id, _day, [...tags, tag]);
  }

  void _clearDay() {
    _logs.clearDay(widget.log.id, _day);
    setState(() {
      _savedNote = '';
      _note.clear();
      _hex.clear();
      _hexError = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final entry =
        ref.watch(daysProvider(widget.log.id)).value?[dateKey(_day)] ??
        DayEntry.empty;
    final today = ref.watch(todayProvider);
    final previous = addDays(_day, -1);
    final next = addDays(_day, 1);
    return SafeArea(
      child: Center(
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
            20,
            20,
            20,
            20 + MediaQuery.viewInsetsOf(context).bottom,
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Material(
              type: MaterialType.transparency,
              child: Column(
                children: [
                  Text(widget.log.title, style: const TextStyle(fontSize: 26)),
                  Row(
                    children: [
                      IconButton(
                        tooltip: 'Previous day',
                        onPressed: previous.year == widget.log.year
                            ? () => _goTo(previous)
                            : null,
                        icon: const Icon(Icons.chevron_left),
                      ),
                      Expanded(
                        child: Text(
                          '${weekdayNames[_day.weekday - 1]}, '
                          '${longDate(_day)}',
                          textAlign: TextAlign.center,
                        ),
                      ),
                      IconButton(
                        tooltip: 'Next day',
                        onPressed:
                            next.year == widget.log.year && !next.isAfter(today)
                            ? () => _goTo(next)
                            : null,
                        icon: const Icon(Icons.chevron_right),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  _colorPanel(entry),
                  const SizedBox(height: 12),
                  _notePanel(entry),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      TextButton(
                        onPressed: entry.isEmpty ? null : _clearDay,
                        child: Text(
                          'Clear day',
                          style: TextStyle(
                            color: entry.isEmpty
                                ? AppColors.outline
                                : AppColors.danger,
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: () => Navigator.pop(context),
                        child: const Text(
                          'Done',
                          style: TextStyle(color: AppColors.create),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _colorPanel(DayEntry entry) => Panel(
    child: Column(
      children: [
        Container(
          height: 14,
          width: 140,
          decoration: BoxDecoration(
            color: entry.color == null
                ? AppColors.emptyDay
                : hexColor(entry.color!),
            borderRadius: BorderRadius.circular(7),
            border: Border.all(color: AppColors.outline),
          ),
        ),
        const SizedBox(height: 12),
        for (final MapEntry(key: shade, value: colors) in palette.entries)
          Row(
            children: [
              SizedBox(
                width: 52,
                child: Text(shade, style: const TextStyle(fontSize: 12)),
              ),
              for (final hex in colors.values)
                Expanded(
                  child: _ColorDot(
                    hex: hex,
                    selected: hex == entry.color,
                    onTap: () => _logs.setColor(widget.log.id, _day, hex),
                  ),
                ),
            ],
          ),
        const SizedBox(height: 8),
        SizedBox(
          width: 200,
          child: TextField(
            controller: _hex,
            textAlign: TextAlign.center,
            onSubmitted: _setHex,
            decoration: InputDecoration(
              isDense: true,
              hintText: 'Enter hex',
              errorText: _hexError,
            ),
          ),
        ),
      ],
    ),
  );

  Widget _notePanel(DayEntry entry) => Panel(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextField(
          controller: _note,
          minLines: 4,
          maxLines: 8,
          inputFormatters: [_MaxCharacters(maxNoteLength)],
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(
            hintText: 'Notes',
            border: InputBorder.none,
          ),
        ),
        ListenableBuilder(
          listenable: _note,
          builder: (context, _) => Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,

            children: [
              TextButton(
                onPressed: _note.text.isEmpty
                    ? null
                    : () {
                        _note.clear();
                        _saveNote();
                      },
                child: const Text('Clear note'),
              ),
              TextButton(
                onPressed: _note.text == _savedNote
                    ? null
                    : () {
                        setState(_saveNote);
                        FocusScope.of(context).unfocus();
                      },
                child: const Text('Save note'),
              ),
              const SizedBox(width: 8),
              Text(
                '${_note.text.runes.length}/$maxNoteLength',
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.quietText,
                ),
              ),
            ],
          ),
        ),
        Wrap(
          spacing: 8,
          children: [
            for (final tag in entry.tags)
              InputChip(
                label: Text(tag),
                onDeleted: () => _logs.setTags(
                  widget.log.id,
                  _day,
                  entry.tags.where((other) => other != tag).toList(),
                ),
              ),
          ],
        ),
        if (entry.tags.length < maxTags)
          TextField(
            controller: _tag,
            inputFormatters: [_MaxCharacters(maxTagLength)],
            onSubmitted: (_) => _addTag(entry.tags),
            decoration: InputDecoration(
              isDense: true,
              hintText: 'Add a tag',
              suffixIcon: IconButton(
                tooltip: 'Add tag',
                onPressed: () => _addTag(entry.tags),
                icon: const Icon(Icons.add, size: 20),
              ),
            ),
          ),
      ],
    ),
  );
}

class _ColorDot extends StatelessWidget {
  const _ColorDot({
    required this.hex,
    required this.selected,
    required this.onTap,
  });

  final String hex;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: selected,
    label: colorName(hex),
    child: InkResponse(
      key: ValueKey('color-$hex'),
      radius: 24,
      onTap: onTap,
      child: SizedBox(
        height: 44,
        child: Center(
          child: Container(
            width: 28,
            height: 28,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: hexColor(hex),
              border: Border.all(
                color: selected ? Colors.white : AppColors.outline,
                width: selected ? 3 : 1,
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

/// Limits text the way the database rules will count it, so a note the app
/// accepts is never refused later. The built-in limit counts emoji differently.
class _MaxCharacters extends TextInputFormatter {
  _MaxCharacters(this.max);

  final int max;

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    if (newValue.text.runes.length <= max) return newValue;
    final text = String.fromCharCodes(newValue.text.runes.take(max));
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }
}
