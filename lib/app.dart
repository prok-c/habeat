import 'package:material_ui/material_ui.dart';

import 'core/theme.dart';
import 'logs/logs_screen.dart';
import 'routine/routine_screen.dart';
import 'today/today_screen.dart';

class HabeatApp extends StatelessWidget {
  const HabeatApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Habeat',
    debugShowCheckedModeBanner: false,
    theme: buildTheme(),
    home: const HomeShell(),
  );
}

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  var _tab = 0;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: switch (_tab) {
        0 => TodayScreen(onEditRoutine: () => setState(() => _tab = 2)),
        1 => const LogsScreen(),
        _ => const RoutineScreen(),
      },
    ),
    bottomNavigationBar: NavigationBar(
      selectedIndex: _tab,
      onDestinationSelected: (tab) => setState(() => _tab = tab),
      destinations: const [
        NavigationDestination(icon: Icon(Icons.today), label: 'Today'),
        NavigationDestination(icon: Icon(Icons.grid_view), label: 'Logs'),
        NavigationDestination(icon: Icon(Icons.repeat), label: 'Routine'),
      ],
    ),
  );
}
