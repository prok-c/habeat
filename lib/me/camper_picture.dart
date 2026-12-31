import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/pixel_art.dart';
import '../core/step_timer.dart';
import 'camper_art.dart';
import 'camper_repository.dart';

/// The camper as it is dressed now, waving and blinking.
class CamperPicture extends ConsumerStatefulWidget {
  const CamperPicture({
    super.key,
    required this.size,
    this.view = CamperView.front,
  });

  final double size;

  /// From the side and the back it walks in place.
  final CamperView view;

  @override
  ConsumerState<CamperPicture> createState() => _CamperPictureState();
}

class _CamperPictureState extends ConsumerState<CamperPicture> with StepTimer {
  PixelArt _drawing(CamperArt art) {
    final now = tick.value;
    if (widget.view != CamperView.front) {
      return art.draw(widget.view, step: isMoving ? 1 + now ~/ 2 % 2 : 0);
    }
    return art.draw(
      CamperView.front,
      pose: now % 48 < 14
          ? CamperPose.waving
          : now % 30 == 29
          ? CamperPose.blinking
          : CamperPose.standing,
    );
  }

  @override
  Widget build(BuildContext context) {
    final art = ref.watch(camperArtProvider);
    if (art == null) return SizedBox.square(dimension: widget.size);
    return ListenableBuilder(
      listenable: tick,
      builder: (_, _) => PixelPicture(_drawing(art), size: widget.size),
    );
  }
}
