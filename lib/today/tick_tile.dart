import 'package:material_ui/material_ui.dart';

import '../core/pixel.dart';
import '../core/theme.dart';

/// Something to tick off, with the XP it earns.
class TickTile extends StatelessWidget {
  const TickTile({
    super.key,
    required this.name,
    this.detail,
    this.daysOverdue = 0,
    required this.xp,
    required this.done,
    required this.onChanged,
    this.action,
  });

  final String name;

  /// A quiet line below the name.
  final String? detail;

  /// Shown in red once there are any.
  final int daysOverdue;
  final int xp;
  final bool done;
  final ValueChanged<bool> onChanged;

  /// A button at the end.
  final Widget? action;

  @override
  Widget build(BuildContext context) => Panel(
    onTap: () => onChanged(!done),
    padding: const EdgeInsets.only(left: 16),
    child: Row(
      children: [
        Expanded(
          child: MergeSemantics(
            child: Semantics(
              checked: done,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 48),
                  child: Row(
                    spacing: 14,
                    children: [
                      Swatch(
                        color: done ? AppColors.green : null,
                        child: done
                            ? const PixelIcon(
                                'check',
                                size: 18,
                                color: AppColors.background,
                              )
                            : null,
                      ),
                      Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              name,
                              style: TextStyle(
                                color: done ? AppColors.quietText : null,
                              ),
                            ),
                            Wrap(
                              spacing: 10,
                              children: [
                                if (detail case final detail?
                                    when detail.isNotEmpty)
                                  Text(detail, style: quietStyle),
                                if (daysOverdue > 0)
                                  Text(
                                    '! +${_days(daysOverdue)}',
                                    semanticsLabel:
                                        '${_days(daysOverdue)} overdue',
                                    style: quietStyle.copyWith(
                                      color: AppColors.danger,
                                    ),
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      Text(
                        '+$xp',
                        style: quietStyle.copyWith(
                          color: done ? AppColors.green : AppColors.gold,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        action ?? const SizedBox(width: 16),
      ],
    ),
  );
}

String _days(int count) => count == 1 ? '1 day' : '$count days';
