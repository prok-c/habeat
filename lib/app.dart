import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'account/account.dart';
import 'camp/camp_screen.dart';
import 'core/app_version.dart';
import 'core/phone.dart';
import 'core/pixel.dart';
import 'core/theme.dart';
import 'core/today.dart';
import 'data/trial.dart';
import 'focus/focus_keeper.dart';
import 'focus/focus_repository.dart';
import 'focus/focus_screen.dart';
import 'game/progress.dart';
import 'game/progress_provider.dart';
import 'guide/guide_screen.dart';
import 'guide/guide_seen.dart';
import 'home_screen/streak_widget.dart';
import 'logs/day_editor.dart';
import 'logs/log_repository.dart';
import 'logs/logs_screen.dart';
import 'me/camper.dart';
import 'me/me_screen.dart';
import 'reminders/reminder_keeper.dart';
import 'saves/save_sign.dart';
import 'sound/background_keeper.dart';
import 'sound/sound_effects.dart';
import 'today/today_screen.dart';

class HabeatApp extends StatelessWidget {
  const HabeatApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: appName,
    debugShowCheckedModeBanner: false,
    theme: buildTheme(),
    builder: (_, child) => SaveSign(child: child!),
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
  /// Opens on Routine, which shows today.
  var _tab = 2;
  String? _focusActivity;
  StreamSubscription<void>? _opened;

  @override
  void initState() {
    super.initState();
    _opened = ref.read(placesProvider)?.opened.listen((_) => _goToPlace());
    ref.listenManual(focusKeeperProvider, (_, _) {});
    ref.listenManual(backgroundKeeperProvider, (_, _) {});
    ref.listenManual(reminderKeeperProvider, (_, _) {});
    ref.listenManual(streakWidgetKeeperProvider, (_, _) {});
    ref.listenManual(progressProvider, (before, now) {
      if (before != null && now != null) _celebrate(before, now);
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _welcome();
      _goToPlace();
    });
  }

  @override
  void dispose() {
    _opened?.cancel();
    super.dispose();
  }

  /// Goes where a notification that was tapped leads.
  Future<void> _goToPlace() async {
    final place = await ref.read(placesProvider)?.takePlace();
    if (!mounted || place == null) return;
    Navigator.popUntil(context, (route) => route.isFirst);
    setState(
      () => _tab = switch (place) {
        'camp' => 1,
        'focus' || 'giveUp' => 4,
        _ => 2,
      },
    );
    switch (place) {
      case 'giveUp':
        final run = await ref.read(focusRunProvider.future);
        if (!mounted || run == null) return;
        await confirmGiveUp(context, ref.read(focusRepositoryProvider));
      case 'score':
        final today = ref.read(todayProvider);
        final logs = await ref.read(logsProvider.future);
        if (!mounted) return;
        await showDayEditor(
          context,
          log: logs.firstWhere((log) => log.isMood && log.year == today.year),
          day: today,
        );
    }
  }

  /// Shows the guide once, to people who are new.
  void _welcome() {
    final seen = ref.read(guideSeenProvider);
    if (!mounted || seen.value) return;
    seen.remember();
    final isNew =
        ref.read(accountProvider) == null &&
        ref.read(localStoreProvider).docs.isEmpty;
    if (!isNew) return;
    Navigator.push(
      context,
      MaterialPageRoute<void>(builder: (_) => const GuideScreen(isNew: true)),
    );
  }

  void _celebrate(Progress before, Progress now) {
    final arrived = now.arrivedVisitors.toSet().difference(
      before.arrivedVisitors.toSet(),
    );
    final (questsBefore, questsNow) = (
      before.amountOf(Feat.quests),
      now.amountOf(Feat.quests),
    );
    final gifts = Gift.values.where(
      (gift) => gift.quests > questsBefore && gift.quests <= questsNow,
    );
    final (sound, message) = arrived.isNotEmpty
        ? (
            SoundEffect.visitor,
            'The ${arrived.join(' and the ')} came to your camp!',
          )
        : gifts.isNotEmpty
        ? (
            SoundEffect.visitor,
            'You earned a ${gifts.map((gift) => gift.label).join(' and a ')}! '
                'Pick its color under Me.',
          )
        : now.level > before.level
        ? (SoundEffect.levelUp, 'Level ${now.level}!')
        : now.fire.current > before.fire.current
        ? (SoundEffect.fire, null)
        : (null, null);
    if (sound != null) ref.read(soundsProvider).play(sound);
    if (message == null) return;
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: switch (_tab) {
      0 => const SafeArea(child: MeScreen()),
      1 => const CampScreen(),
      2 => TodayScreen(
        onFocus: (activityId) => setState(() {
          _focusActivity = activityId;
          _tab = 4;
        }),
      ),
      3 => const SafeArea(child: LogsScreen()),
      _ => SafeArea(
        child: FocusScreen(
          activityId: _focusActivity,
          onActivityChanged: (id) => setState(() => _focusActivity = id),
        ),
      ),
    },
    bottomNavigationBar: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (ref.watch(trialProvider) != null) const _TrialBar(),
        // Larger text would break the longest name in two.
        MediaQuery.withClampedTextScaling(
          maxScaleFactor: 1.1,
          child: NavigationBar(
            selectedIndex: _tab,
            onDestinationSelected: (tab) {
              ref.read(soundsProvider).play(SoundEffect.tap);
              setState(() => _tab = tab);
            },
            destinations: const [
              NavigationDestination(icon: PixelIcon('me'), label: 'Me'),
              NavigationDestination(icon: PixelIcon('camp'), label: 'Camp'),
              NavigationDestination(
                icon: PixelIcon('routine'),
                label: 'Routine',
              ),
              NavigationDestination(icon: PixelIcon('logs'), label: 'Logs'),
              NavigationDestination(
                icon: PixelIcon('focus'),
                label: 'Pomodoro',
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

/// Shows that this isn't the person's own camp, and the way back.
class _TrialBar extends ConsumerWidget {
  const _TrialBar();

  @override
  Widget build(BuildContext context, WidgetRef ref) => ColoredBox(
    color: AppColors.card,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
      child: Row(
        children: [
          const Expanded(child: Text('Test data')),
          TextButton(
            onPressed: ref.read(trialProvider.notifier).stop,
            child: const Text('Back to mine'),
          ),
        ],
      ),
    ),
  );
}
