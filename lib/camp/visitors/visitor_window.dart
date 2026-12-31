import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/pixel.dart';
import '../../core/pixel_art.dart';
import '../../core/theme.dart';
import '../../game/progress.dart';
import '../../game/progress_provider.dart';
import '../camp_look.dart';
import 'milestone_label.dart';
import 'visitor.dart';
import 'visitor_choice.dart';

Future<void> showVisitorWindow(BuildContext context, Visitor visitor) =>
    showDialog(context: context, builder: (_) => _VisitorWindow(visitor));

/// Tells about a visitor, and brings it to camp or sends it away.
class _VisitorWindow extends ConsumerWidget {
  const _VisitorWindow(this.visitor);

  /// In its usual look.
  final Visitor visitor;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final progress = ref.watch(progressProvider);
    if (progress == null) return const SizedBox.shrink();
    final look = ref.watch(campLookProvider);
    final shown = look.lookOf(visitor);
    final milestone = visitors[visitor.name]!;
    final hasArrived = progress.arrivedVisitors.contains(visitor.name);
    final here = {for (final v in ref.watch(atCampProvider)) v.name};
    final isHere = here.contains(visitor.name);
    final isFull = !isHere && here.length >= ref.watch(roomAtCampProvider);
    return AlertDialog(
      title: Text(visitor.label, textAlign: TextAlign.center),
      scrollable: true,
      content: Column(
        mainAxisSize: MainAxisSize.min,
        spacing: 16,
        children: [
          PixelPicture(
            shown.resting(0, isDark: true),
            size: 128,
            silhouette: hasArrived ? null : AppColors.background,
          ),
          MilestoneLabel(milestone),
          if (hasArrived) ...[
            Text(shown.about, textAlign: TextAlign.center),
            ?look.detailsOf(visitor),
            if (isFull)
              const Text(
                'Your camp is full. Send another visitor away first.',
                textAlign: TextAlign.center,
                style: quietStyle,
              ),
          ] else ...[
            PixelBar(progress.amountOf(milestone.feat) / milestone.goal),
            Text(
              _soFar(milestone, progress.amountOf(milestone.feat)),
              textAlign: TextAlign.center,
            ),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Close'),
        ),
        if (hasArrived)
          FilledButton(
            onPressed: isFull
                ? null
                : () => toggleAtCamp(ref, progress, visitor),
            child: Text(isHere ? 'Send away' : 'Bring to camp'),
          ),
      ],
    );
  }
}

String _soFar(Milestone milestone, int amount) => switch (milestone.feat) {
  Feat.streak =>
    'Comes when your fire has burned for ${milestone.goal} days in a row. '
        'Your best so far is $amount.',
  Feat.quests =>
    'Comes when you have done ${milestone.goal} quests and tasks. '
        'You have done $amount so far.',
};
