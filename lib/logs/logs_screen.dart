import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/theme.dart';
import '../core/today.dart';
import 'log_form.dart';
import 'log_models.dart';
import 'log_repository.dart';
import 'year_screen.dart';

class LogsScreen extends ConsumerWidget {
  const LogsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final logs = ref.watch(logsProvider).value ?? const <Log>[];
    final year = ref.watch(todayProvider).year;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 32, 20, 24),
      children: [
        const Text(
          'Habeat',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 40),
        ),
        const SizedBox(height: 32),
        for (final log in logs)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Panel(
              padding: const EdgeInsets.only(left: 16),
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute<void>(
                  builder: (_) => YearScreen(initialLogId: log.id),
                ),
              ),
              child: Row(
                children: [
                  Expanded(child: Text('${log.title} | ${log.year}')),
                  IconButton(
                    tooltip: 'Rename ${log.title}',
                    onPressed: () =>
                        showLogForm(context, year: log.year, existing: log),
                    icon: const Icon(Icons.edit_outlined, size: 20),
                  ),
                  IconButton(
                    tooltip: 'Delete ${log.title}',
                    onPressed: () => _confirmDelete(context, ref, log),
                    icon: const Icon(
                      Icons.delete_outline,
                      size: 20,
                      color: AppColors.danger,
                    ),
                  ),
                ],
              ),
            ),
          ),
        Panel(
          onTap: () => showLogForm(context, year: year),
          child: const Center(child: Icon(Icons.add, semanticLabel: 'New log')),
        ),
      ],
    );
  }

  Future<void> _confirmDelete(
    BuildContext context,
    WidgetRef ref,
    Log log,
  ) async {
    final logs = ref.read(logRepositoryProvider);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Delete ${log.title} | ${log.year}?'),
        content: const Text(
          "Every day you logged in it is deleted too. This can't be undone.",
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Keep', style: TextStyle(color: Colors.white)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text(
              'Delete',
              style: TextStyle(color: AppColors.danger),
            ),
          ),
        ],
      ),
    );
    if (confirmed ?? false) await logs.deleteLog(log.id);
  }
}
