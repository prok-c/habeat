import 'package:material_ui/material_ui.dart';

import '../core/pixel.dart';
import '../core/theme.dart';

/// Whether a quest is part of the weekly routine or a task.
class HowOften extends StatelessWidget {
  const HowOften({
    super.key,
    required this.isOnce,
    required this.onChanged,
    this.detail,
  });

  final bool isOnce;
  final ValueChanged<bool> onChanged;

  /// What a switch would mean.
  final String? detail;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 8,
      children: [
        Row(
          spacing: 8,
          children: [
            for (final choice in const [false, true])
              Expanded(
                child: PickButton(
                  choice ? 'Just once' : 'Every week',
                  selected: choice == isOnce,
                  onTap: () => onChanged(choice),
                ),
              ),
          ],
        ),
        if (detail case final detail?) Text(detail, style: quietStyle),
      ],
    ),
  );
}
