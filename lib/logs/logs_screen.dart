import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../analytics/analytics_button.dart';
import '../core/pixel.dart';
import '../core/theme.dart';
import '../core/today.dart';
import '../profile/profile_button.dart';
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
    // Everybody keeps one Mood log, so it can't be renamed or deleted.
    final moods = logs.where((log) => log.isMood && log.year == year);
    final mood = moods.length == 1 ? moods.single : null;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
      children: [
        const TabTitle('Logs'),
        const SizedBox(height: 20),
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
                  if (log == mood)
                    const SizedBox(height: 48)
                  else ...[
                    IconButton(
                      tooltip: 'Rename ${log.title}',
                      onPressed: () =>
                          showLogForm(context, year: log.year, existing: log),
                      icon: const PixelIcon('edit'),
                    ),
                    IconButton(
                      tooltip: 'Delete ${log.title}',
                      onPressed: () => _confirmDelete(context, ref, log),
                      icon: const PixelIcon('delete', color: AppColors.danger),
                    ),
                  ],
                ],
              ),
            ),
          ),
        Panel(
          onTap: () => showLogForm(context, year: year),
          child: Semantics(
            label: 'New log',
            child: const Center(child: PixelIcon('add')),
          ),
        ),
        const AnalyticsButton(),
      ],
    );
  }

  Future<void> _confirmDelete(
    BuildContext context,
    WidgetRef ref,
    Log log,
  ) async {
    final logs = ref.read(logRepositoryProvider);
    final days = await ref.read(daysProvider(log.id).future);
    if (!context.mounted) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Delete ${log.title} | ${log.year}?'),
        content: const Text(
          "Every day you logged in it is deleted too. You keep the XP it earned.",
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Keep'),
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
    if (confirmed ?? false) {
      await logs.deleteLog(
        log.id,
        loggedDays: days.values.where((entry) => !entry.isEmpty).length,
      );
    }
  }
}
