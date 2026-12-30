import 'package:material_ui/material_ui.dart';

import '../account/cloud_panel.dart';
import '../analytics/analytics_screen.dart';
import '../core/app_version.dart';
import '../core/pixel.dart';
import '../core/theme.dart';
import '../export/export_panel.dart';
import '../reminders/reminder_panel.dart';
import '../sound/sound_panel.dart';
import 'about_panel.dart';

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
          if (isUat) const UatNote(),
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
          const ReminderPanel(),
          const SoundPanel(),
          const CloudPanel(),
          const ExportPanel(),
          const SectionTitle('About'),
          const AboutPanel(),
        ],
      ),
    ),
  );
}

/// Tells the test app from the real one.
class UatNote extends StatelessWidget {
  const UatNote({super.key});

  @override
  Widget build(BuildContext context) => const Padding(
    padding: EdgeInsets.only(bottom: 16),
    child: Text(
      'This is $appName, for trying changes first. Its records are apart from '
      'your real Habeat. To test with a copy of them, use Export there and '
      'Import here.',
      style: quietStyle,
    ),
  );
}
