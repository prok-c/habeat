import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/pixel.dart';
import '../../core/pixel_art.dart';
import '../../core/theme.dart';
import '../../game/progress.dart';
import 'all_visitors.dart';
import 'visitor.dart';
import 'visitor_choice.dart';

const _perRow = 3;

/// Every visitor. Tapping one that has arrived sends it away or calls it back.
class VisitorPicker extends ConsumerWidget {
  const VisitorPicker(this.progress, {super.key});

  final Progress progress;

  void _toggle(BuildContext context, WidgetRef ref, Visitor visitor) {
    final here = {for (final v in ref.read(atCampProvider)) v.name};
    if (!here.remove(visitor.name)) {
      if (here.length == maxAtCamp) {
        ScaffoldMessenger.of(context)
          ..clearSnackBars()
          ..showSnackBar(
            const SnackBar(
              content: Text(
                'Your camp has room for $maxAtCamp visitors. '
                'Tap one to send it away first.',
              ),
            ),
          );
        return;
      }
      here.add(visitor.name);
    }
    ref.read(visitorChoiceProvider).setAway([
      for (final name in progress.arrivedVisitors)
        if (!here.contains(name)) name,
    ]);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final here = ref.watch(atCampProvider);
    final arrived = {...progress.arrivedVisitors};
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionTitle(
          'Visitors',
          trailing: arrived.isEmpty
              ? null
              : '${here.length} of $maxAtCamp at camp',
        ),
        if (arrived.isNotEmpty)
          const Padding(
            padding: EdgeInsets.fromLTRB(4, 0, 4, 12),
            child: Text('Tap to choose who stays', style: quietStyle),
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
                            allVisitors[i],
                            isHere: here.contains(allVisitors[i]),
                            onTap: arrived.contains(allVisitors[i].name)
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
  const _VisitorCard(this.visitor, {required this.isHere, required this.onTap});

  final Visitor visitor;
  final bool isHere;

  /// Null until it has arrived.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final arrived = onTap != null;
    return MergeSemantics(
      child: Semantics(
        toggled: arrived ? isHere : null,
        child: Panel(
          onTap: onTap,
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 12),
          child: Column(
            children: [
              Opacity(
                opacity: arrived && !isHere ? 0.4 : 1,
                child: PixelPicture(
                  visitor.resting(0, isDark: true),
                  size: 64,
                  silhouette: arrived ? null : AppColors.background,
                ),
              ),
              const SizedBox(height: 8),
              Text(visitor.label),
              Text(
                isHere
                    ? 'At camp'
                    : arrived
                    ? 'Away'
                    : '${visitors[visitor.name]} days',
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
