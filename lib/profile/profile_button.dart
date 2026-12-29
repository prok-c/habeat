import 'package:material_ui/material_ui.dart';

import '../core/pixel.dart';
import 'profile_screen.dart';

/// Opens the profile. It sits in the top left of every tab.
class ProfileButton extends StatelessWidget {
  const ProfileButton({super.key});

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: 'Profile and settings',
    onPressed: () => Navigator.push(
      context,
      MaterialPageRoute<void>(builder: (_) => const ProfileScreen()),
    ),
    icon: const PixelIcon('profile'),
  );
}

/// A tab's title, with the profile button beside it.
class TabTitle extends StatelessWidget {
  const TabTitle(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      const ProfileButton(),
      Expanded(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(text, style: Theme.of(context).textTheme.headlineLarge),
        ),
      ),
      // As wide as the button, to keep the title in the middle.
      const SizedBox(width: 48),
    ],
  );
}
