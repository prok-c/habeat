import 'package:material_ui/material_ui.dart';

import '../account/cloud_panel.dart';
import '../analytics/analytics_screen.dart';
import '../core/pixel.dart';
import '../export/export_panel.dart';
import '../sound/sound_panel.dart';

/// The account and everything that isn't part of a day in the app.
class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Profile')),
    body: SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        children: [
          Panel(
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute<void>(builder: (_) => const AnalyticsScreen()),
            ),
            child: const Row(
              children: [
                Expanded(child: Text('Analytics')),
                PixelIcon('next'),
              ],
            ),
          ),
          const SoundPanel(),
          const CloudPanel(),
          const ExportPanel(),
          const SectionTitle('About'),
          Panel(
            onTap: () =>
                showLicensePage(context: context, applicationName: 'Habeat'),
            child: const Row(
              children: [
                Expanded(child: Text('Licenses')),
                PixelIcon('next'),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}
