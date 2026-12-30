import 'package:material_ui/material_ui.dart';

import '../core/pixel.dart';
import '../core/theme.dart';

/// The chosen year, which opens a menu of the others when tapped.
class YearMenu extends StatelessWidget {
  const YearMenu({
    super.key,
    required this.years,
    required this.selected,
    required this.onSelected,
  });

  final List<int> years;
  final int selected;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) => Panel(
    padding: EdgeInsets.zero,
    child: PopupMenuButton<int>(
      tooltip: 'Choose a year',
      color: AppColors.card,
      shape: const PixelBorder(
        side: BorderSide(width: 4, color: AppColors.outline),
      ),
      position: PopupMenuPosition.under,
      initialValue: selected,
      onSelected: onSelected,
      itemBuilder: (_) => [
        for (final year in years)
          PopupMenuItem(
            value: year,
            child: Text(
              '$year',
              style: TextStyle(
                fontSize: 24,
                color: year == selected ? AppColors.gold : AppColors.text,
              ),
            ),
          ),
      ],
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('$selected', style: const TextStyle(color: AppColors.gold)),
            const SizedBox(width: 12),
            const RotatedBox(
              quarterTurns: 1,
              child: PixelIcon('next', color: AppColors.gold),
            ),
          ],
        ),
      ),
    ),
  );
}
