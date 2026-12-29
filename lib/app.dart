import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'camp/camp_screen.dart';
import 'core/pixel.dart';
import 'core/theme.dart';
import 'core/today.dart';
import 'focus/focus_keeper.dart';
import 'focus/focus_screen.dart';
import 'game/progress.dart';
import 'game/progress_provider.dart';
import 'logs/logs_screen.dart';
import 'routine/routine_screen.dart';
import 'saves/save_repository.dart';
import 'today/today_screen.dart';

class HabeatApp extends StatelessWidget {
  const HabeatApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Habeat',
    debugShowCheckedModeBanner: false,
    theme: buildTheme(),
    home: const AnnotatedRegion(
      value: SystemUiOverlayStyle.light,
      child: HomeShell(),
    ),
  );
}

class HomeShell extends ConsumerStatefulWidget {
  const HomeShell({super.key});

  @override
  ConsumerState<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends ConsumerState<HomeShell> {
  var _tab = 0;
  String? _focusActivity;
  DateTime? _autosavedOn;

  @override
  void initState() {
    super.initState();
    ref.listenManual(focusKeeperProvider, (_, _) {});
    ref.listenManual(progressProvider, (before, now) {
      if (now == null) return;
      _autosave(now);
      if (before != null) _celebrate(before, now);
    }, fireImmediately: true);
  }

  Future<void> _autosave(Progress progress) async {
    final today = ref.read(todayProvider);
    if (_autosavedOn == today) return;
    _autosavedOn = today;
    try {
      await ref.read(saveRepositoryProvider).autosave(today, progress);
      if (mounted) ref.invalidate(savesProvider);
    } on Exception catch (error) {
      // The records themselves are safe. Try again at the next change.
      debugPrint('Autosave failed: $error');
      _autosavedOn = null;
    }
  }

  void _celebrate(Progress before, Progress now) {
    final arrived = now.arrivedVisitors
        .toSet()
        .difference(before.arrivedVisitors.toSet())
        .firstOrNull;
    final message = arrived != null
        ? 'The $arrived came to your camp!'
        : now.level > before.level
        ? 'Level ${now.level}!'
        : null;
    if (message == null) return;
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: switch (_tab) {
      0 => TodayScreen(
        onEditRoutine: () => setState(() => _tab = 3),
        onFocus: (activityId) => setState(() {
          _focusActivity = activityId;
          _tab = 1;
        }),
      ),
      1 => SafeArea(
        child: FocusScreen(
          activityId: _focusActivity,
          onActivityChanged: (id) => setState(() => _focusActivity = id),
        ),
      ),
      2 => const SafeArea(child: LogsScreen()),
      3 => const SafeArea(child: RoutineScreen()),
      _ => const CampScreen(),
    },
    bottomNavigationBar: NavigationBar(
      selectedIndex: _tab,
      onDestinationSelected: (tab) => setState(() => _tab = tab),
      destinations: const [
        NavigationDestination(icon: PixelIcon('today'), label: 'Today'),
        NavigationDestination(icon: PixelIcon('focus'), label: 'Focus'),
        NavigationDestination(icon: PixelIcon('logs'), label: 'Logs'),
        NavigationDestination(icon: PixelIcon('routine'), label: 'Routine'),
        NavigationDestination(icon: PixelIcon('camp'), label: 'Camp'),
      ],
    ),
  );
}
