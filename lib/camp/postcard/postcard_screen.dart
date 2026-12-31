import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/dates.dart';
import '../../core/today.dart';
import '../../game/progress_provider.dart';
import '../../share/share_picture.dart';
import '../camp_look.dart';
import '../camp_time.dart';
import '../visitors/all_visitors.dart';
import 'postcard.dart';
import 'tall_postcard.dart';

/// Shows the camp as a postcard before it is shared.
class PostcardScreen extends ConsumerWidget {
  const PostcardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final progress = ref.watch(progressProvider);
    final look = ref.watch(campLookProvider);
    final time = ref.watch(campTimeProvider);
    final arrived = [
      for (final visitor in allVisitors)
        if (progress?.arrivedVisitors.contains(visitor.name) ?? false)
          look.lookOf(visitor),
    ];
    return Scaffold(
      appBar: AppBar(title: const Text('Share my camp')),
      body: SafeArea(
        child: progress == null
            ? const SizedBox.shrink()
            : Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                child: SharePicture(
                  name: 'habeat-camp-${dateKey(ref.watch(todayProvider))}',
                  width: postcardWidth,
                  child: switch (look.terrain.tall) {
                    final scene? => TallPostcard(
                      scene,
                      progress: progress,
                      arrived: arrived,
                    ),
                    null => Postcard(
                      progress: progress,
                      time: time,
                      skyColor: look.terrain.skyColor(time),
                      arrived: arrived,
                    ),
                  },
                ),
              ),
      ),
    );
  }
}
