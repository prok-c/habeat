import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/dates.dart';
import '../core/pixel.dart';
import '../core/theme.dart';
import '../data/trial.dart';
import '../focus/focus_alerts.dart';
import '../focus/focus_repository.dart';
import 'reminder_keeper.dart';
import 'reminder_phone.dart';
import 'reminder_settings.dart';

/// Turns each reminder on and off, and sets its time.
class ReminderPanel extends ConsumerStatefulWidget {
  const ReminderPanel({super.key});

  @override
  ConsumerState<ReminderPanel> createState() => _ReminderPanelState();
}

class _ReminderPanelState extends ConsumerState<ReminderPanel> {
  /// Turned out when a reminder was switched on.
  var _isBlocked = false;

  /// Whether the phone rings alarms on time. Newer ones do only if allowed.
  var _isOnTime = true;
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    // Back from the phone's settings, it may have changed.
    _lifecycle = AppLifecycleListener(onResume: _checkOnTime);
    _checkOnTime();
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  Future<void> _checkOnTime() async {
    if (ref.read(reminderPhoneProvider) == null) return;
    final isOnTime = await ref.read(focusAlertsProvider).areOnTime();
    if (mounted) setState(() => _isOnTime = isOnTime);
  }

  Future<void> _askToBeOnTime() async {
    await ref.read(focusAlertsProvider).askToBeOnTime();
    if (!mounted) return;
    ref.invalidate(reminderKeeperProvider);
    await _checkOnTime();
  }

  /// Says when the next one comes, as there may be nothing to remind of today.
  String _next(BuildContext context) {
    if (ref.watch(trialProvider) != null) {
      return "Test data doesn't send reminders. Go back to your own records "
          'to get them.';
    }
    final plan = ref.watch(reminderPlanProvider);
    if (plan == null) return '';
    final now = ref.watch(nowProvider)();
    final next = plan.where((card) => card.at.isAfter(now)).firstOrNull;
    final today = dateOnly(now);
    // Later ones are for people who stay away.
    if (next == null || next.day.isAfter(addDays(today, 1))) {
      return 'Nothing to remind you of today or tomorrow.';
    }
    final day = next.day == today ? 'today' : 'tomorrow';
    return 'Next: $day at ${TimeOfDay.fromDateTime(next.at).format(context)}, '
        '"${next.title}"';
  }

  Future<void> _switch(ReminderKind kind, bool isOn) async {
    if (isOn) {
      final allowed = await ref.read(focusAlertsProvider).allow();
      if (!mounted) return;
      setState(() => _isBlocked = !allowed);
      if (!allowed) return;
    }
    ref.read(reminderSettingsProvider.notifier).set(kind, isOn: isOn);
  }

  Future<void> _pickTime(ReminderKind kind, int minute) async {
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: minute ~/ 60, minute: minute % 60),
    );
    if (time == null || !mounted) return;
    ref
        .read(reminderSettingsProvider.notifier)
        .set(kind, minute: time.hour * 60 + time.minute);
  }

  @override
  Widget build(BuildContext context) {
    if (ref.watch(reminderPhoneProvider) == null) return const SizedBox();
    final settings = ref.watch(reminderSettingsProvider);
    final quietToday = ref.watch(quietTodayProvider);
    final isAnyOn = settings.values.any((time) => time.isOn);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionTitle('Reminders'),
        Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (kind, label, about) in const [
                (ReminderKind.morning, "Today's quests", 'What is planned'),
                (ReminderKind.evening, 'Quests to go', 'Only if some are left'),
                (
                  ReminderKind.score,
                  'Score the day',
                  "Only if you haven't yet",
                ),
              ])
                _ReminderRow(
                  label: label,
                  about: quietToday[kind] ?? about,
                  time: settings[kind]!,
                  onSwitched: (isOn) => _switch(kind, isOn),
                  onTime: () => _pickTime(kind, settings[kind]!.minute),
                ),
              if (isAnyOn && !_isOnTime) ...[
                const Text(
                  'Your phone may hold these back for a while. Allow alarms to '
                  'get them on time.',
                  style: TextStyle(color: AppColors.gold),
                ),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton(
                    onPressed: _askToBeOnTime,
                    child: const Text('Allow alarms'),
                  ),
                ),
              ],
              if (isAnyOn) Text(_next(context)),
              const SizedBox(height: 4),
              Text(
                _isBlocked
                    ? "Your phone blocks Habeat's notifications. Allow them "
                          "in the phone's settings to turn this on."
                    : 'They pause by themselves when you take a longer break.',
                style: _isBlocked
                    ? const TextStyle(color: AppColors.danger)
                    : quietStyle,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ReminderRow extends StatelessWidget {
  const _ReminderRow({
    required this.label,
    required this.about,
    required this.time,
    required this.onSwitched,
    required this.onTime,
  });

  final String label;
  final String about;
  final ReminderTime time;
  final ValueChanged<bool> onSwitched;
  final VoidCallback onTime;

  @override
  Widget build(BuildContext context) {
    final clock = TimeOfDay(
      hour: time.minute ~/ 60,
      minute: time.minute % 60,
    ).format(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label),
                Text(about, style: quietStyle),
              ],
            ),
          ),
          if (time.isOn)
            TextButton(
              onPressed: onTime,
              child: Text(clock, semanticsLabel: '$label at $clock. Change'),
            ),
          Semantics(
            label: label,
            child: Switch(value: time.isOn, onChanged: onSwitched),
          ),
        ],
      ),
    );
  }
}
