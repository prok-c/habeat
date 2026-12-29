import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../core/pixel.dart';
import '../core/theme.dart';
import '../data/providers.dart';
import 'export_files.dart';
import 'import_panel.dart';

/// Hands files, by name, to another app. Tests set their own.
final shareFilesProvider = Provider<Future<void> Function(Map<String, String>)>(
  (ref) => _shareFiles,
);

Future<void> _shareFiles(Map<String, String> files) async {
  final folder = await (await getTemporaryDirectory()).createTemp('export');
  try {
    final paths = <XFile>[];
    for (final MapEntry(key: name, value: text) in files.entries) {
      final file = File('${folder.path}/$name');
      await file.writeAsString(text);
      paths.add(
        XFile(
          file.path,
          mimeType: name.endsWith('.csv') ? 'text/csv' : 'application/json',
        ),
      );
    }
    await SharePlus.instance.share(
      ShareParams(files: paths, subject: 'My Habeat records'),
    );
  } finally {
    // The share screen works with a copy of its own.
    await folder.delete(recursive: true);
  }
}

/// Lets people take their records elsewhere.
class ExportPanel extends ConsumerStatefulWidget {
  const ExportPanel({super.key});

  @override
  ConsumerState<ExportPanel> createState() => _ExportPanelState();
}

class _ExportPanelState extends ConsumerState<ExportPanel> {
  var _busy = false;

  Future<void> _export() async {
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    try {
      final docs = await ref.read(docStoreProvider).readAll();
      await ref.read(shareFilesProvider)(exportFiles(docs));
    } on Exception catch (error) {
      debugPrint('Export failed: $error');
      messenger
        ..clearSnackBars()
        ..showSnackBar(
          const SnackBar(
            content: Text("Couldn't export your records. Please try again."),
          ),
        );
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const SectionTitle('Your records'),
      Panel(
        onTap: _busy ? null : _export,
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(_busy ? 'One moment...' : 'Export'),
                  const Text(
                    'Tables for a spreadsheet, and a file with everything',
                    style: quietStyle,
                  ),
                ],
              ),
            ),
            const PixelIcon('next'),
          ],
        ),
      ),
      const SizedBox(height: 12),
      const ImportPanel(),
    ],
  );
}
