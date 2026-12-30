import 'package:material_ui/material_ui.dart';

import '../../core/pixel.dart';
import '../../core/pixel_art.dart';
import '../../core/theme.dart';
import '../../game/progress.dart';
import '../visitors/visitor.dart';

/// A tiny portrait of a visitor, with how much it took to bring it. The color
/// tells what it took: orange for days in a row, green for quests.
class VisitorBadge extends StatelessWidget {
  const VisitorBadge(this.visitor, this.milestone, {super.key});

  final Visitor visitor;
  final Milestone milestone;

  @override
  Widget build(BuildContext context) {
    final color = switch (milestone.feat) {
      Feat.streak => AppColors.ember,
      Feat.quests => AppColors.green,
    };
    return Semantics(
      label: '${visitor.label}, ${milestone.label}',
      excludeSemantics: true,
      child: Container(
        width: 44,
        height: 58,
        decoration: ShapeDecoration(
          color: AppColors.emptyDay,
          shape: PixelBorder(
            notch: 3,
            side: BorderSide(width: 3, color: color),
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            PixelPicture(visitor.resting(0, isDark: true), size: 32),
            Container(
              height: 18,
              alignment: Alignment.center,
              color: color,
              child: Text(
                '${milestone.goal}',
                style: const TextStyle(
                  fontSize: 18,
                  height: 1,
                  color: AppColors.background,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
