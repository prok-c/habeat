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
import 'year_menu.dart';
import 'year_screen.dart';

/// The logs of one year, this year's to begin with.
class LogsScreen extends ConsumerStatefulWidget {
  const LogsScreen({super.key});

  @override
  ConsumerState<LogsScreen> createState() => _LogsScreenState();
}

class _LogsScreenState extends ConsumerState<LogsScreen> {
  int? _chosenYear;

  Future<void> _newLog(int year) async {
    final created = await showLogForm(context, year: year);
    if (created != null && mounted) setState(() => _chosenYear = created);
  }

  @override
  Widget build(BuildContext context) {
    final allLogs = ref.watch(logsProvider).value ?? const <Log>[];
    final thisYear = ref.watch(todayProvider).year;
    final years = {thisYear, for (final log in allLogs) log.year}.toList()
      ..sort((a, b) => b.compareTo(a));
    // The chosen year goes away when its last log is deleted.
    final year = years.contains(_chosenYear) ? _chosenYear! : thisYear;
    final logs = allLogs.where((log) => log.year == year).toList();
    // Everybody keeps one Mood log, so it can't be renamed or deleted.
    final moods = logs.where((log) => log.isMood);
    final mood = year == thisYear && moods.length == 1 ? moods.single : null;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
      children: [
        const TabTitle('Logs'),
        const SizedBox(height: 20),
        if (years.length > 1)
          Padding(
            padding: const EdgeInsets.only(bottom: 20),
            child: Center(
              child: YearMenu(
                years: years,
                selected: year,
                onSelected: (year) => setState(() => _chosenYear = year),
              ),
            ),
          ),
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
                  Expanded(child: Text(log.title)),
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
                      onPressed: () => _confirmDelete(log),
                      icon: const PixelIcon('delete', color: AppColors.danger),
                    ),
                  ],
                ],
              ),
            ),
          ),
        Panel(
          onTap: () => _newLog(year),
          child: const Row(
            mainAxisAlignment: MainAxisAlignment.center,
            spacing: 12,
            children: [
              PixelIcon('add', color: AppColors.gold),
              Text('New log', style: TextStyle(color: AppColors.gold)),
            ],
          ),
        ),
        const Padding(
          padding: EdgeInsets.fromLTRB(12, 12, 12, 0),
          child: Text(
            'For anything you want to color by day, such as sleep, water or '
            'energy.',
            textAlign: TextAlign.center,
            style: quietStyle,
          ),
        ),
        const AnalyticsButton(),
      ],
    );
  }

  Future<void> _confirmDelete(Log log) async {
    final logs = ref.read(logRepositoryProvider);
    final days = await ref.read(daysProvider(log.id).future);
    if (!mounted) return;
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
