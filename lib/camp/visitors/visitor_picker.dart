import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/pixel.dart';
import '../../core/pixel_art.dart';
import '../../core/theme.dart';
import '../../game/progress.dart';
import '../camp_look.dart';
import 'all_visitors.dart';
import 'milestone_label.dart';
import 'visitor.dart';
import 'visitor_choice.dart';
import 'visitor_window.dart';

const _perRow = 3;

/// Every visitor. Tapping one tells about it, and holding one that has arrived
/// sends it away or calls it back.
class VisitorPicker extends ConsumerWidget {
  const VisitorPicker(this.progress, {super.key});

  final Progress progress;

  void _toggle(BuildContext context, WidgetRef ref, Visitor visitor) {
    Feedback.forLongPress(context);
    if (toggleAtCamp(ref, progress, visitor)) return;
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(
        SnackBar(
          content: Text(
            'Your camp has room for ${ref.read(roomAtCampProvider)} visitors. '
            'Hold one to send it away first.',
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final here = {for (final v in ref.watch(atCampProvider)) v.name};
    final look = ref.watch(campLookProvider);
    final arrived = {...progress.arrivedVisitors};
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionTitle(
          'Visitors',
          trailing: arrived.isEmpty
              ? null
              : '${here.length} of '
                    '${min(arrived.length, ref.watch(roomAtCampProvider))} '
                    'at camp',
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 0, 4, 12),
          child: Text(
            arrived.isEmpty
                ? 'Tap one to see how it comes to your camp'
                : 'Tap to meet one. Hold to bring it or send it away.',
            style: quietStyle,
          ),
        ),
        for (var start = 0; start < allVisitors.length; start += _perRow)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Row(
              spacing: 12,
              children: [
                for (var i = start; i < start + _perRow; i++)
                  Expanded(
                    child: i >= allVisitors.length
                        ? const SizedBox.shrink()
                        : _VisitorCard(
                            look.lookOf(allVisitors[i]),
                            isHere: here.contains(allVisitors[i].name),
                            onTap: () =>
                                showVisitorWindow(context, allVisitors[i]),
                            onHold: arrived.contains(allVisitors[i].name)
                                ? () => _toggle(context, ref, allVisitors[i])
                                : null,
                          ),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

class _VisitorCard extends StatelessWidget {
  const _VisitorCard(
    this.visitor, {
    required this.isHere,
    required this.onTap,
    required this.onHold,
  });

  final Visitor visitor;
  final bool isHere;
  final VoidCallback onTap;

  /// Null until it has arrived.
  final VoidCallback? onHold;

  @override
  Widget build(BuildContext context) {
    final hasArrived = onHold != null;
    return MergeSemantics(
      child: Semantics(
        button: true,
        child: Panel(
          onTap: onTap,
          onLongPress: onHold,
          border: isHere
              ? const BorderSide(width: 4, color: AppColors.gold)
              : BorderSide.none,
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 12),
          child: Column(
            children: [
              MilestoneLabel(visitors[visitor.name]!),
              const SizedBox(height: 8),
              Opacity(
                opacity: hasArrived && !isHere ? 0.4 : 1,
                child: PixelPicture(
                  visitor.resting(0, isDark: true),
                  size: 64,
                  silhouette: hasArrived ? null : AppColors.background,
                ),
              ),
              const SizedBox(height: 8),
              Text(visitor.label),
              Text(
                isHere
                    ? 'At camp'
                    : hasArrived
                    ? 'Away'
                    : 'Not yet',
                style: quietStyle.copyWith(
                  color: isHere ? AppColors.green : null,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
