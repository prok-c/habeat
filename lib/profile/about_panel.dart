import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/pixel.dart';
import '../guide/guide_screen.dart';

final privacyPolicy = Uri.https('prok-c.github.io', '/habeat/privacy.html');

/// Opens a web page in the browser. False when there is none.
final openPageProvider = Provider<Future<bool> Function(Uri)>(
  (ref) =>
      (page) => launchUrl(page, mode: LaunchMode.externalApplication),
);

class AboutPanel extends ConsumerWidget {
  const AboutPanel({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    Future<void> openPolicy() async {
      final messenger = ScaffoldMessenger.of(context);
      var opened = false;
      try {
        opened = await ref.read(openPageProvider)(privacyPolicy);
      } on PlatformException catch (error) {
        debugPrint('Opening the privacy policy failed: $error');
      }
      if (opened) return;
      messenger
        ..clearSnackBars()
        ..showSnackBar(SnackBar(content: Text("Couldn't open $privacyPolicy")));
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 10,
      children: [
        _Row(
          'How Habeat works',
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute<void>(builder: (_) => const GuideScreen()),
          ),
        ),
        _Row('Privacy policy', onTap: openPolicy),
        _Row(
          'Licenses',
          onTap: () =>
              showLicensePage(context: context, applicationName: 'Habeat'),
        ),
      ],
    );
  }
}

class _Row extends StatelessWidget {
  const _Row(this.label, {required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Panel(
    onTap: onTap,
    child: Row(
      children: [
        Expanded(child: Text(label)),
        const PixelIcon('next'),
      ],
    ),
  );
}
