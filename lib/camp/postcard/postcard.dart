import 'package:material_ui/material_ui.dart';

import '../../core/theme.dart';
import '../../game/progress.dart';
import '../camp_scene.dart';
import '../camp_time.dart';
import '../visitors/visitor.dart';
import 'visitor_badge.dart';

/// How wide a postcard is laid out: three for each pixel of the scene, so that
/// they all come out the same size.
const postcardWidth = 390.0;

const _skyHeight = 100.0;

/// Stars above those of the scene, clear of the words.
const _stars = [
  Offset(30, 20),
  Offset(24, 66),
  Offset(300, 12),
  Offset(354, 70),
  Offset(210, 10),
  Offset(258, 84),
  Offset(48, 92),
  Offset(150, 88),
];

/// The camp as a picture to share, with a badge for each animal that has come.
class Postcard extends StatelessWidget {
  const Postcard({
    super.key,
    required this.progress,
    required this.time,
    required this.skyColor,
    required this.arrived,
  });

  final Progress progress;
  final CampTime time;

  /// The top of the sky over this camp.
  final Color skyColor;

  /// As they look at this camp.
  final List<Visitor> arrived;

  @override
  Widget build(BuildContext context) => MediaQuery.withNoTextScaling(
    child: ColoredBox(
      color: skyColor,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(height: _skyHeight, child: _sky(context)),
          const CampScene(child: SizedBox.shrink()),
          _badges(context),
        ],
      ),
    ),
  );

  Widget _sky(BuildContext context) => Stack(
    children: [
      if (time.isDark)
        for (final star in _stars)
          Positioned.fromRect(
            rect: star & const Size.square(3),
            child: const ColoredBox(color: AppColors.text),
          ),
      Positioned(
        left: 20,
        right: 20,
        top: 22,
        child: Column(
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                _headline(progress.fire.current),
                style: Theme.of(context).textTheme.headlineMedium,
              ),
            ),
            Text('Level ${progress.level} camp', style: quietStyle),
          ],
        ),
      ),
    ],
  );

  Widget _badges(BuildContext context) => Container(
    color: AppColors.card,
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
    child: Row(
      spacing: 12,
      children: [
        Expanded(
          child: arrived.isEmpty
              ? const Text(
                  'The first animals are on their way',
                  style: quietStyle,
                )
              : Wrap(
                  spacing: 5,
                  runSpacing: 5,
                  children: [
                    for (final visitor in arrived)
                      VisitorBadge(visitor, visitors[visitor.name]!),
                  ],
                ),
        ),
        Text(
          'Habeat',
          style: Theme.of(context).textTheme.titleMedium!
              .copyWith(color: AppColors.gold),
        ),
      ],
    ),
  );
}

String _headline(int nights) => switch (nights) {
  0 => 'My camp',
  1 => '1 night by the fire',
  _ => '$nights nights by the fire',
};
