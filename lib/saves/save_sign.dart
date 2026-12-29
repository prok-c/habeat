import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/pixel.dart';
import '../core/theme.dart';
import 'saver.dart';

/// Shows [child] with "Saving..." and "Saved!" in the top right corner, over
/// every screen.
class SaveSign extends ConsumerWidget {
  const SaveSign({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final status = ref.watch(saverProvider);
    final message = switch (status) {
      SaveStatus.idle => null,
      SaveStatus.saving => 'Saving...',
      SaveStatus.saved => 'Saved!',
      SaveStatus.failed => 'Not saved',
    };
    return Stack(
      children: [
        child,
        if (message != null)
          Positioned(
            top: 0,
            right: 20,
            child: IgnorePointer(
              child: SafeArea(
                child: Padding(
                  padding: const EdgeInsets.only(top: 17),
                  child: _Sign(message, status),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _Sign extends StatelessWidget {
  const _Sign(this.message, this.status);

  final String message;
  final SaveStatus status;

  @override
  Widget build(BuildContext context) => Material(
    color: AppColors.card,
    shape: const PixelBorder(),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 8,
        children: [
          const Sprite('fire', size: 20),
          Text(
            message,
            style: quietStyle.copyWith(
              color: switch (status) {
                SaveStatus.saved => AppColors.green,
                SaveStatus.failed => Theme.of(context).colorScheme.error,
                _ => AppColors.text,
              },
            ),
          ),
        ],
      ),
    ),
  );
}
