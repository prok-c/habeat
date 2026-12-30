import 'package:material_ui/material_ui.dart';

import '../../core/pixel.dart';
import '../../core/theme.dart';
import '../../game/progress.dart';

/// What brings a visitor, such as 3 days and a flame.
class MilestoneLabel extends StatelessWidget {
  const MilestoneLabel(this.milestone, {super.key});

  final Milestone milestone;

  @override
  Widget build(BuildContext context) => FittedBox(
    fit: BoxFit.scaleDown,
    child: Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 6,
      children: [
        Text(milestone.label, style: quietStyle),
        // Mellow, so that the animal below stands out.
        Opacity(
          opacity: 0.55,
          child: switch (milestone.feat) {
            Feat.streak => const Sprite('flame', size: 16),
            Feat.quests => const PixelIcon(
              'check',
              size: 16,
              color: AppColors.green,
            ),
          },
        ),
      ],
    ),
  );
}
