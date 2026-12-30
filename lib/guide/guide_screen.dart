import 'package:material_ui/material_ui.dart';

import '../core/pixel.dart';
import '../core/theme.dart';
import '../routine/routine_screen.dart';

const _steps = [
  (
    Sprite('fire', size: 144),
    'Welcome to camp',
    'Your habits keep a campfire burning. Keep it lit for 3 days and a '
        'rabbit comes to stay. Others follow later.',
  ),
  (
    PixelIcon('routine', size: 120, color: AppColors.green),
    'Plan your week',
    "Pick what you want to do on each weekday. That's your list of quests. "
        'Do at least half of them to feed the fire.',
  ),
  (
    PixelIcon('logs', size: 120, color: AppColors.sky),
    'Color your year',
    'Give each day a color, a score out of 10 or a note. A Mood log is ready '
        'for you, and you can add your own.',
  ),
  (
    Sprite('star', size: 120),
    'Get a nudge',
    'Habeat can remind you of your quests, and to score your day. You choose '
        'when, or leave it off. Tap the person icon in the top left to set it.',
  ),
  (
    PixelIcon('profile', size: 120, color: AppColors.pink),
    'Keep your records',
    'Habeat works offline, without an account. To keep your camp when you '
        'change phones, tap this icon in the top left and sign in.',
  ),
];

/// How the app works, in a few steps. It opens by itself the first time.
class GuideScreen extends StatefulWidget {
  const GuideScreen({super.key});

  @override
  State<GuideScreen> createState() => _GuideScreenState();
}

class _GuideScreenState extends State<GuideScreen> {
  var _step = 0;

  @override
  Widget build(BuildContext context) {
    final (picture, title, text) = _steps[_step];
    final isLast = _step == _steps.length - 1;
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              PixelBar((_step + 1) / _steps.length),
              Expanded(
                child: Center(
                  // Scrolls when the phone's text is set very large.
                  child: SingleChildScrollView(
                    child: Column(
                      children: [
                        picture,
                        const SizedBox(height: 32),
                        Text(
                          title,
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.headlineLarge,
                        ),
                        const SizedBox(height: 12),
                        Text(text, textAlign: TextAlign.center),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () => isLast
                    ? Navigator.pushReplacement(
                        context,
                        MaterialPageRoute<void>(
                          builder: (_) => const RoutineScreen(),
                        ),
                      )
                    : setState(() => _step++),
                child: Text(isLast ? 'Plan my week' : 'Next'),
              ),
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: Text(isLast ? 'Look around first' : 'Skip'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
