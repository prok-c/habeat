import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/dates.dart';
import '../core/pixel.dart';
import '../core/theme.dart';
import '../core/today.dart';
import '../profile/profile_button.dart';
import '../routine/routine_models.dart';
import '../routine/routine_repository.dart';
import '../sound/sound_effects.dart';
import '../sound/sound_panel.dart';
import 'focus_alerts.dart';
import 'focus_keeper.dart';
import 'focus_models.dart';
import 'focus_repository.dart';

/// The pomodoro timer: focus, then a break, both as long as the person likes.
class FocusScreen extends ConsumerWidget {
  const FocusScreen({
    super.key,
    required this.activityId,
    required this.onActivityChanged,
  });

  /// What the next session is for, or null for nothing in particular.
  final String? activityId;
  final ValueChanged<String?> onActivityChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final run = ref.watch(focusRunProvider);
    final lengths = ref.watch(focusLengthsProvider).value;
    final sessions = ref.watch(focusSessionsProvider).value;
    final activities = ref.watch(activitiesProvider).value;
    final routines = ref.watch(routinesProvider).value;
    if (!run.hasValue ||
        lengths == null ||
        sessions == null ||
        activities == null ||
        routines == null) {
      return const Center(child: CircularProgressIndicator());
    }
    final today = ref.watch(todayProvider);
    final quests = [
      for (final id in routineOn(routines, today).on(today.weekday))
        ?activities[id],
    ];
    final current = run.value;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
      children: [
        const TabTitle('Pomodoro'),
        const SizedBox(height: 16),
        if (current != null)
          _Running(current, activity: activities[current.activityId])
        else
          _Setup(
            lengths: lengths,
            quests: quests,
            activityId: quests.any((quest) => quest.id == activityId)
                ? activityId
                : null,
            onActivityChanged: onActivityChanged,
          ),
        const SectionTitle('Background'),
        const BackgroundPicker(),
        const SectionTitle('Sessions'),
        _Totals('Today', [
          for (final session in sessions)
            if (session.date == dateKey(today)) session,
        ]),
        const SizedBox(height: 10),
        _Totals('All time', sessions),
      ],
    );
  }
}

class _Clock extends StatelessWidget {
  const _Clock(this.left);

  final Duration left;

  @override
  Widget build(BuildContext context) {
    // Rounded up, so it starts at the full time and ends as it reaches 0:00.
    final seconds = (left.inMilliseconds / 1000).ceil();
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(
        '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}',
        style: const TextStyle(fontSize: 112, height: 1),
      ),
    );
  }
}

class _Running extends ConsumerStatefulWidget {
  const _Running(this.run, {this.activity});

  final FocusRun run;
  final Activity? activity;

  @override
  ConsumerState<_Running> createState() => _RunningState();
}

class _RunningState extends ConsumerState<_Running> {
  late final Timer _redraw = Timer.periodic(
    const Duration(milliseconds: 500),
    (_) => setState(() {}),
  );

  @override
  void initState() {
    super.initState();
    _redraw;
  }

  @override
  void dispose() {
    _redraw.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final run = widget.run;
    final now = ref.watch(nowProvider)();
    final repository = ref.watch(focusRepositoryProvider);
    final phase = run.phase(now);
    final resting = phase != FocusPhase.focus;
    final left = run.left(now);
    final length = Duration(
      minutes: resting ? run.lengths.rest : run.lengths.focus,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(child: Sprite(resting ? 'fox' : 'fire', size: 96)),
        const SizedBox(height: 12),
        _Clock(left),
        Text(
          run.pausedAt != null
              ? 'Paused'
              : resting
              ? 'Break. You earned ${xpForFocus(run.lengths.focus)} XP'
              : widget.activity?.name ?? 'Focus time',
          textAlign: TextAlign.center,
          style: TextStyle(color: resting ? AppColors.green : AppColors.gold),
        ),
        const SizedBox(height: 16),
        PixelBar(
          1 - left.inMilliseconds / length.inMilliseconds,
          color: resting ? AppColors.green : AppColors.gold,
          animated: false,
        ),
        const SizedBox(height: 20),
        if (resting)
          FilledButton(
            onPressed: repository.stop,
            child: const Text('Skip break'),
          )
        else ...[
          FilledButton(
            onPressed: () => run.pausedAt == null
                ? repository.pause(run)
                : repository.resume(run),
            child: Text(run.pausedAt == null ? 'Pause' : 'Resume'),
          ),
          TextButton(
            onPressed: () => confirmGiveUp(context, repository),
            child: const Text(
              'Give up',
              style: TextStyle(color: AppColors.danger),
            ),
          ),
        ],
      ],
    );
  }
}

/// Asks first, because the session is lost.
Future<void> confirmGiveUp(
  BuildContext context,
  FocusRepository repository,
) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Give up this session?'),
      content: const Text("It won't count or earn XP."),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Keep going'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, true),
          child: const Text('Give up'),
        ),
      ],
    ),
  );
  if (confirmed ?? false) await repository.stop();
}

class _Setup extends ConsumerWidget {
  const _Setup({
    required this.lengths,
    required this.quests,
    required this.activityId,
    required this.onActivityChanged,
  });

  final FocusLengths lengths;
  final List<Activity> quests;
  final String? activityId;
  final ValueChanged<String?> onActivityChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final repository = ref.watch(focusRepositoryProvider);
    final xp = xpForFocus(lengths.focus);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Clock(Duration(minutes: lengths.focus)),
        Text(
          xp == 0
              ? 'Sessions of 13 minutes or more earn XP'
              : '+$xp XP a session',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: xp == 0 ? AppColors.quietText : AppColors.gold,
          ),
        ),
        const SizedBox(height: 16),
        _Stepper(
          label: 'Focus',
          minutes: lengths.focus,
          step: 5,
          max: maxFocusMinutes,
          onChanged: (focus) => repository.setLengths(
            FocusLengths(focus: focus, rest: lengths.rest),
          ),
        ),
        const SizedBox(height: 10),
        _Stepper(
          label: 'Break',
          minutes: lengths.rest,
          step: 1,
          max: maxBreakMinutes,
          onChanged: (rest) => repository.setLengths(
            FocusLengths(focus: lengths.focus, rest: rest),
          ),
        ),
        if (quests.isNotEmpty) ...[
          const SectionTitle('Quest'),
          Wrap(
            spacing: 8,
            children: [
              ChoiceChip(
                label: const Text('Anything'),
                selected: activityId == null,
                onSelected: (_) => onActivityChanged(null),
              ),
              for (final quest in quests)
                ChoiceChip(
                  label: Text(quest.name),
                  selected: quest.id == activityId,
                  onSelected: (_) => onActivityChanged(quest.id),
                ),
            ],
          ),
        ],
        const SizedBox(height: 20),
        FilledButton(
          onPressed: () => _start(context, ref),
          child: const Text('Start'),
        ),
      ],
    );
  }

  Future<void> _start(BuildContext context, WidgetRef ref) async {
    final messenger = ScaffoldMessenger.of(context);
    final alerts = ref.read(focusAlertsProvider);
    final repository = ref.read(focusRepositoryProvider);
    final sounds = ref.read(soundsProvider);
    // This part of the screen is gone once the timer runs.
    final container = ProviderScope.containerOf(context, listen: false);
    var allowed = false;
    var onTime = true;
    try {
      allowed = await alerts.allow();
      onTime = await alerts.areOnTime();
    } on Exception catch (error) {
      debugPrint('Asking for notifications failed: $error');
    }
    await repository.start(lengths, activityId);
    sounds.play(SoundEffect.focusStart);
    if (!allowed) {
      messenger
        ..clearSnackBars()
        ..showSnackBar(
          const SnackBar(
            content: Text(
              "Notifications are off, so Habeat can't tell you when time is "
              'up.',
            ),
          ),
        );
    } else if (!onTime) {
      messenger
        ..clearSnackBars()
        ..showSnackBar(
          SnackBar(
            content: const Text(
              'Your phone may ring late. Allow alarms to be told on time.',
            ),
            persist: false,
            action: SnackBarAction(
              label: 'Allow',
              onPressed: () async {
                await alerts.askToBeOnTime();
                // Sets the running timer's alerts again.
                container.invalidate(focusKeeperProvider);
              },
            ),
          ),
        );
    }
  }
}

/// Minutes with minus and plus buttons. Tapping the number types an exact one.
class _Stepper extends StatelessWidget {
  const _Stepper({
    required this.label,
    required this.minutes,
    required this.step,
    required this.max,
    required this.onChanged,
  });

  final String label;
  final int minutes;
  final int step;
  final int max;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) => Panel(
    padding: const EdgeInsets.fromLTRB(16, 4, 4, 4),
    child: Row(
      children: [
        Expanded(child: Text(label)),
        IconButton(
          tooltip: 'Shorter ${label.toLowerCase()}',
          onPressed: minutes == 1
              ? null
              : () => onChanged((minutes - step).clamp(1, max)),
          icon: const PixelIcon('remove'),
        ),
        TextButton(
          onPressed: () => showDialog<void>(
            context: context,
            builder: (_) => _MinutesDialog(
              label: label,
              minutes: minutes,
              max: max,
              onChanged: onChanged,
            ),
          ),
          child: Text('$minutes min'),
        ),
        IconButton(
          tooltip: 'Longer ${label.toLowerCase()}',
          onPressed: minutes == max
              ? null
              // From 1, a step of 5 goes to 5 rather than 6.
              : () => onChanged(
                  (minutes == 1 && step > 1 ? step : minutes + step).clamp(
                    1,
                    max,
                  ),
                ),
          icon: const PixelIcon('add'),
        ),
      ],
    ),
  );
}

class _MinutesDialog extends StatefulWidget {
  const _MinutesDialog({
    required this.label,
    required this.minutes,
    required this.max,
    required this.onChanged,
  });

  final String label;
  final int minutes;
  final int max;
  final ValueChanged<int> onChanged;

  @override
  State<_MinutesDialog> createState() => _MinutesDialogState();
}

class _MinutesDialogState extends State<_MinutesDialog> {
  late final _text = TextEditingController(text: '${widget.minutes}');
  String? _error;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _save() {
    final minutes = int.tryParse(_text.text) ?? 0;
    if (minutes < 1 || minutes > widget.max) {
      setState(() => _error = 'Enter 1 to ${widget.max}');
      return;
    }
    widget.onChanged(minutes);
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.label),
    content: TextField(
      controller: _text,
      autofocus: true,
      keyboardType: TextInputType.number,
      inputFormatters: [
        FilteringTextInputFormatter.digitsOnly,
        LengthLimitingTextInputFormatter(3),
      ],
      decoration: InputDecoration(labelText: 'Minutes', errorText: _error),
      onSubmitted: (_) => _save(),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(onPressed: _save, child: const Text('Set')),
    ],
  );
}

class _Totals extends StatelessWidget {
  const _Totals(this.label, this.sessions);

  final String label;
  final List<FocusSession> sessions;

  @override
  Widget build(BuildContext context) {
    final minutes = sessions.fold(0, (sum, s) => sum + s.minutes);
    final xp = sessions.fold(0, (sum, s) => sum + s.xp);
    return MergeSemantics(
      child: Panel(
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label),
                  Text(
                    minutes < 60
                        ? '$minutes min of focus'
                        : '${minutes ~/ 60} h ${minutes % 60} min of focus',
                    style: quietStyle,
                  ),
                ],
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  sessions.length == 1
                      ? '1 session'
                      : '${sessions.length} sessions',
                ),
                Text(
                  '+$xp XP',
                  style: quietStyle.copyWith(color: AppColors.gold),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
