import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/dates.dart';
import '../core/pixel.dart';
import '../core/theme.dart';
import '../reminders/remind_me.dart';
import 'routine_models.dart';
import 'routine_repository.dart';

/// Changes when to be reminded of [activity], from its place on [weekday].
class QuestTimes extends ConsumerStatefulWidget {
  const QuestTimes({
    super.key,
    required this.activity,
    required this.weekday,
    required this.hasOtherDays,
  });

  final Activity activity;
  final int weekday;

  /// Whether it is planned on other weekdays too.
  final bool hasOtherDays;

  @override
  ConsumerState<QuestTimes> createState() => _QuestTimesState();
}

class _QuestTimesState extends ConsumerState<QuestTimes> {
  late var _minute = widget.activity.remindMinuteOn(widget.weekday);
  late var _onlyHere =
      widget.hasOtherDays &&
      widget.activity.remindOn.containsKey(widget.weekday);

  void _save() {
    ref
        .read(routineRepositoryProvider)
        .remind(
          widget.activity,
          _minute,
          onlyOn: _onlyHere ? {widget.weekday} : null,
        );
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.activity.name),
    scrollable: true,
    content: SizedBox(
      width: double.maxFinite,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          RemindMe(
            minute: _minute,
            onMinute: (minute) => setState(() => _minute = minute),
          ),
          if (widget.hasOtherDays) ...[
            const SizedBox(height: 16),
            const Text('Use this on', style: quietStyle),
            const SizedBox(height: 6),
            Row(
              spacing: 8,
              children: [
                for (final onlyHere in const [false, true])
                  Expanded(
                    child: PickButton(
                      onlyHere
                          ? 'Only ${weekdayNames[widget.weekday - 1]}'
                          : 'All its days',
                      selected: onlyHere == _onlyHere,
                      onTap: () => setState(() => _onlyHere = onlyHere),
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(onPressed: _save, child: const Text('Save')),
    ],
  );
}
