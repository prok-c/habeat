import 'package:material_ui/material_ui.dart';

import '../../core/theme.dart';
import '../../game/progress.dart';
import '../camp_scene.dart';
import '../scene/scene_layer.dart';
import '../scene/tall_scene.dart';
import '../visitors/visitor.dart';
import 'postcard.dart';
import 'visitor_badge.dart';

/// The whole of a tall camp as a picture to share. With one row of badges it is
/// as high as a story on a phone, 9 by 16.
class TallPostcard extends StatelessWidget {
  const TallPostcard(
    this.scene, {
    super.key,
    required this.progress,
    required this.arrived,
  });

  final TallScene scene;
  final Progress progress;

  /// As they look at this camp.
  final List<Visitor> arrived;

  @override
  Widget build(BuildContext context) => MediaQuery.withNoTextScaling(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          height: scene.height * postcardWidth / sceneWidth,
          child: Stack(
            fit: StackFit.expand,
            children: [
              TallCampScene(scene),
              Positioned(
                left: 20,
                right: 20,
                top: 8,
                child: PostcardHeadline(progress, color: AppColors.text),
              ),
            ],
          ),
        ),
        Container(
          color: AppColors.card,
          constraints: const BoxConstraints(minHeight: 46),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          child: Row(
            spacing: 8,
            children: [
              Expanded(
                child: arrived.isEmpty
                    ? const Text(noVisitorsYet, style: quietStyle)
                    : Wrap(
                        spacing: 2,
                        runSpacing: 2,
                        children: [
                          for (final visitor in arrived)
                            TinyVisitorBadge(visitor),
                        ],
                      ),
              ),
              const PostcardName(),
            ],
          ),
        ),
      ],
    ),
  );
}
