import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/dates.dart';
import '../core/pixel.dart';
import '../core/theme.dart';
import '../core/today.dart';
import '../focus/focus_alerts.dart';
import '../focus/focus_repository.dart';
import 'reminder_keeper.dart';
import 'reminder_phone.dart';

/// Where a new reminder starts, in minutes after midnight.
const _usualMinute = 9 * 60;

/// A switch to be reminded, and at what time. Empty where the phone can't
/// show reminders.
class RemindMe extends ConsumerStatefulWidget {
  const RemindMe({
    super.key,
    required this.minute,
    required this.onMinute,
    this.day,
    this.onDay,
  });

  /// Minutes after midnight, or null for no reminder.
  final int? minute;
  final ValueChanged<int?> onMinute;

  /// For what happens once, the day to be reminded on.
  final DateTime? day;
  final ValueChanged<DateTime>? onDay;

  @override
  ConsumerState<RemindMe> createState() => _RemindMeState();
}

class _RemindMeState extends ConsumerState<RemindMe> {
  var _isBlocked = false;
  var _isOnTime = true;

  Future<void> _switch(bool isOn) async {
    if (!isOn) {
      widget.onMinute(null);
      return;
    }
    final alerts = ref.read(focusAlertsProvider);
    final isAllowed = await alerts.allow();
    final isOnTime = await alerts.areOnTime();
    if (!mounted) return;
    setState(() {
      _isBlocked = !isAllowed;
      _isOnTime = isOnTime;
    });
    if (!isAllowed) return;
    final today = ref.read(todayProvider);
    final now = ref.read(nowProvider)();
    // A day that is over, or a time that has passed, would never remind.
    if (widget.day case final day?
        when day.isBefore(today) ||
            day == today && now.hour * 60 + now.minute >= _usualMinute) {
      widget.onDay?.call(addDays(today, 1));
    }
    widget.onMinute(_usualMinute);
  }

  Future<void> _askToBeOnTime() async {
    final alerts = ref.read(focusAlertsProvider);
    await alerts.askToBeOnTime();
    final isOnTime = await alerts.areOnTime();
    if (!mounted) return;
    ref.invalidate(reminderKeeperProvider);
    setState(() => _isOnTime = isOnTime);
  }

  Future<void> _pickTime(int minute) async {
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: minute ~/ 60, minute: minute % 60),
    );
    if (time != null && mounted) {
      widget.onMinute(time.hour * 60 + time.minute);
    }
  }

  Future<void> _pickDay(DateTime day) async {
    final today = ref.read(todayProvider);
    final picked = await showDatePicker(
      context: context,
      initialDate: day.isBefore(today) ? today : day,
      firstDate: today,
      lastDate: DateTime(today.year + 5, 12, 31),
    );
    if (picked != null && mounted) widget.onDay?.call(dateOnly(picked));
  }

  @override
  Widget build(BuildContext context) {
    if (ref.watch(reminderPhoneProvider) == null) return const SizedBox();
    final minute = widget.minute;
    final day = widget.day;
    final time = minute == null
        ? null
        : _Pick(
            clock(context, minute),
            about: 'Time',
            onTap: () => _pickTime(minute),
          );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          spacing: 8,
          children: [
            const Expanded(child: Text('Remind me')),
            if (day == null) ?time,
            Semantics(
              label: 'Remind me',
              child: Switch(value: minute != null, onChanged: _switch),
            ),
          ],
        ),
        if (day != null && time != null)
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _Pick(
                dayName(day, ref.watch(todayProvider)),
                about: 'Day',
                onTap: () => _pickDay(day),
              ),
              time,
            ],
          ),
        if (_isBlocked)
          const Text(
            "Your phone blocks Habeat's notifications. Allow them in the "
            "phone's settings to turn this on.",
            style: TextStyle(color: AppColors.danger),
          ),
        if (minute != null && !_isOnTime) ...[
          const SizedBox(height: 8),
          const Text(
            'Your phone may hold this back for a while.',
            style: TextStyle(color: AppColors.gold),
          ),
          TextButton(
            onPressed: _askToBeOnTime,
            child: const Text('Allow alarms'),
          ),
        ],
      ],
    );
  }
}

class _Pick extends StatelessWidget {
  const _Pick(this.text, {required this.about, required this.onTap});

  final String text;
  final String about;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => TextButton(
    style: TextButton.styleFrom(
      backgroundColor: AppColors.emptyDay,
      shape: const PixelBorder(notch: 3),
      minimumSize: const Size(48, 48),
    ),
    onPressed: onTap,
    child: Text(text, semanticsLabel: '$about: $text. Change'),
  );
}

/// The time as the phone writes it.
String clock(BuildContext context, int minute) =>
    TimeOfDay(hour: minute ~/ 60, minute: minute % 60).format(context);

String dayName(DateTime day, DateTime today) =>
    switch (daysBetween(today, day)) {
      0 => 'Today',
      1 => 'Tomorrow',
      _ => '${day.day} ${monthNames[day.month - 1]}',
    };
