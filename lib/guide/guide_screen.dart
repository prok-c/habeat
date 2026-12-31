import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../account/account.dart';
import '../account/sign_in.dart';
import '../account/sign_in_button.dart';
import '../core/pixel.dart';
import '../core/theme.dart';
import '../me/camper_picture.dart';
import '../me/quick_look.dart';
import '../routine/routine_screen.dart';

const _steps = [
  (
    Sprite('fire', size: 144),
    'Welcome to camp',
    'Your habits keep a campfire burning. Keep it lit for 3 days and a '
        'rabbit comes to stay. Others follow later.',
  ),
  (
    CamperPicture(size: 168),
    'This is you',
    'You live at camp now. Pick your colors. There is more to wear under Me, '
        'and your first quests bring something too.',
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

/// The step on which the person picks how their camper looks.
const _lookStep = 1;

/// How the app works, in a few steps. It opens by itself the first time.
class GuideScreen extends ConsumerStatefulWidget {
  const GuideScreen({super.key, this.isNew = false});

  /// Whether it opened by itself, for somebody without a camp on this phone.
  final bool isNew;

  @override
  ConsumerState<GuideScreen> createState() => _GuideScreenState();
}

class _GuideScreenState extends ConsumerState<GuideScreen> {
  var _step = 0;
  var _busy = false;

  /// People with a camp get it back and skip the rest.
  Future<void> _signIn() async {
    final way = await pickSignInWay(context, ref.read(cloudProvider)!.ways);
    if (way == null || !mounted) return;
    setState(() => _busy = true);
    final found = await signIn(context, ref, way, isReturning: true);
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (found != null && !found.hadCamp) _step = 1;
    });
    if (found?.hadCamp ?? false) Navigator.pop(context);
  }

  List<Widget> _welcomeButtons() => [
    FilledButton(
      onPressed: _busy ? null : () => setState(() => _step++),
      child: const Text('Start a new camp'),
    ),
    // The test app has no accounts.
    if (ref.watch(cloudProvider) != null) ...[
      const SizedBox(height: 8),
      FilledButton(
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.emptyDay,
          foregroundColor: AppColors.text,
        ),
        onPressed: _busy ? null : _signIn,
        child: Text(_busy ? 'One moment...' : 'Have a camp? Sign in'),
      ),
    ],
  ];

  List<Widget> _stepButtons({required bool isLast}) => [
    FilledButton(
      onPressed: () => isLast
          ? Navigator.pushReplacement(
              context,
              MaterialPageRoute<void>(
                builder: (_) => const RoutineScreen(isGuided: true),
              ),
            )
          : setState(() => _step++),
      child: Text(
        isLast
            ? 'Plan my week'
            : _step == _lookStep
            ? "That's me"
            : 'Next',
      ),
    ),
    TextButton(
      onPressed: () => Navigator.pop(context),
      child: Text(isLast ? 'Look around first' : 'Skip'),
    ),
  ];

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
                        if (_step == _lookStep) ...const [
                          SizedBox(height: 16),
                          QuickLook(),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              if (widget.isNew && _step == 0)
                ..._welcomeButtons()
              else
                ..._stepButtons(isLast: isLast),
            ],
          ),
        ),
      ),
    );
  }
}
