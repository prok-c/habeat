import 'dart:async';
import 'dart:convert';

import 'package:file_selector/file_selector.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/dates.dart';
import '../core/pixel.dart';
import '../core/theme.dart';
import '../core/today.dart';
import '../data/providers.dart';
import '../data/trial.dart';
import 'import_files.dart';

/// Far more than a lifetime of records. It keeps a video picked by mistake
/// from filling the phone's memory.
const _maxBytes = 50 * 1024 * 1024;

/// How long the cloud gets to take the records in.
const _importWait = Duration(minutes: 1);

/// Asks for a file and reads it. Null when the person backs out. Tests set
/// their own.
final pickFileProvider = Provider<Future<String?> Function()>(
  (ref) => _pickFile,
);

Future<String?> _pickFile() async {
  // Any type, because some apps save JSON files without saying what they are.
  final file = await openFile();
  if (file == null) return null;
  if (await file.length() > _maxBytes) {
    throw const FormatException('Too large');
  }
  return utf8.decode(await file.readAsBytes());
}

enum _Way { add, replace }

/// Brings records back from an exported file, or opens test data.
class ImportPanel extends ConsumerStatefulWidget {
  const ImportPanel({super.key});

  @override
  ConsumerState<ImportPanel> createState() => _ImportPanelState();
}

class _ImportPanelState extends ConsumerState<ImportPanel> {
  var _busy = false;

  Future<void> _import() async {
    final messenger = ScaffoldMessenger.of(context);
    void say(String text) => messenger
      ..clearSnackBars()
      ..showSnackBar(SnackBar(content: Text(text)));

    setState(() => _busy = true);
    try {
      final text = await ref.read(pickFileProvider)();
      if (text == null || !mounted) return;
      final file = readImport(text);
      if (file.testDay case final testDay?) {
        await _tryOut(file, testDay);
      } else if (ref.read(trialProvider) != null) {
        say('Go back to your own records first, then import this file.');
      } else if (await _bringIn(file)) {
        say('Your records are imported.');
      }
    } on FormatException catch (error) {
      debugPrint('Not imported: $error');
      say(
        "That file doesn't have Habeat records. Pick habeat-everything.json.",
      );
    } on Exception catch (error) {
      debugPrint('Import failed: $error');
      say("Couldn't finish importing. Check your connection and try again.");
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _tryOut(ImportFile file, DateTime testDay) async {
    final go = await _ask<bool>(
      'Try this test data?',
      'You will see a made-up camp instead of yours. Your own records stay '
          "safe, and nothing you do in the test is kept.${_leftOut(file)}",
      {'Cancel': false, 'Try it': true},
    );
    if (!(go ?? false) || !mounted) return;
    ref
        .read(trialProvider.notifier)
        .start(moveTestData(file.records, testDay, ref.read(todayProvider)));
    Navigator.popUntil(context, (route) => route.isFirst);
  }

  /// False when the person backs out.
  Future<bool> _bringIn(ImportFile file) async {
    final store = ref.read(docStoreProvider);
    final current = await store.readAll();
    if (!mounted) return false;
    final span = switch (file.span) {
      (final first, final last) =>
        ', from ${longDate(DateTime.parse(first))} '
            'to ${longDate(DateTime.parse(last))}',
      null => '',
    };
    final about =
        'The file has ${file.records.length} records$span.${_leftOut(file)}';
    final way = current.isEmpty
        ? await _ask('Import these records?', about, {
            'Cancel': null,
            'Import': _Way.add,
          })
        : await _ask(
            'Import these records?',
            '$about\n\nAdd keeps everything you have and fills in what is '
                'missing. Replace deletes everything you have now.',
            {'Cancel': null, 'Replace': _Way.replace, 'Add': _Way.add},
          );
    if (way == null || !mounted) return false;
    if (way == _Way.replace) {
      final sure = await _ask<bool>(
        'Replace all your records?',
        'Your logs, routines, streaks and XP make way for the ones in the '
            'file, also in the cloud if you are signed in. '
            "It can't be undone. To keep a copy, export your records first.",
        {'Cancel': false, 'Replace everything': true},
      );
      if (!(sure ?? false)) return false;
    }
    await store
        .putAll(
          way == _Way.add
              // Read again, in case something changed behind the question.
              ? fillIn(await store.readAll(), file.records)
              : file.records,
          removeOthers: way == _Way.replace,
        )
        .timeout(_importWait);
    return true;
  }

  String _leftOut(ImportFile file) => file.leftOut == 0
      ? ''
      : '\n\nThis version of Habeat does not fully understand '
            '${file.leftOut} of the records, and leaves out what it does not '
            'know. Updating the app may help.';

  /// The last of the [answers] stands out.
  Future<T?> _ask<T>(String title, String text, Map<String, T?> answers) =>
      showDialog<T>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(title),
          content: SingleChildScrollView(child: Text(text)),
          actions: [
            for (final MapEntry(key: label, value: answer) in answers.entries)
              if (label == answers.keys.last)
                FilledButton(
                  onPressed: () => Navigator.pop(context, answer),
                  child: Text(label),
                )
              else
                TextButton(
                  onPressed: () => Navigator.pop(context, answer),
                  child: Text(label),
                ),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) => Panel(
    onTap: _busy ? null : _import,
    child: Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(_busy ? 'One moment...' : 'Import'),
              const Text(
                'Bring back records from habeat-everything.json',
                style: quietStyle,
              ),
            ],
          ),
        ),
        const PixelIcon('next'),
      ],
    ),
  );
}
