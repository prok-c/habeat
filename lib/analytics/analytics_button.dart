import 'package:material_ui/material_ui.dart';

import 'analytics_screen.dart';

/// The way to the graphs from the end of a tab.
class AnalyticsButton extends StatelessWidget {
  const AnalyticsButton({super.key});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 24),
    child: FilledButton(
      onPressed: () => Navigator.push(
        context,
        MaterialPageRoute<void>(builder: (_) => const AnalyticsScreen()),
      ),
      child: const Text('View full analytics'),
    ),
  );
}
