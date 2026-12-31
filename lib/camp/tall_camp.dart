import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/pixel_art.dart';
import '../core/theme.dart';
import '../sound/sound_effects.dart';
import 'camp_scene.dart';
import 'scene/scene_layer.dart';
import 'scene/tall_scene.dart';

/// Points of the sheet above and below the summary, with its handle.
const _aboveSummary = 24.0;
const _belowSummary = 14.0;

/// The camp filling the page. The details are on a sheet, of which only the
/// summary shows until it is pulled up, or the backpack is tapped.
class TallCamp extends ConsumerStatefulWidget {
  const TallCamp(
    this.scene, {
    super.key,
    required this.title,
    required this.summary,
    required this.details,
  });

  final TallScene scene;

  /// Shown over the sky.
  final Widget title;

  /// One line of title text and a bar.
  final Widget summary;
  final Widget details;

  @override
  ConsumerState<TallCamp> createState() => _TallCampState();
}

class _TallCampState extends ConsumerState<TallCamp> {
  final _sheet = DraggableScrollableController();
  ScrollController? _scroll;

  @override
  void dispose() {
    _sheet.dispose();
    super.dispose();
  }

  /// Pulls the sheet up, or down when it is up.
  void _toggle(double low, double high) {
    ref.read(soundsProvider).play(SoundEffect.tap);
    final goesUp = _sheet.size < (low + high) / 2;
    // Next time it opens at the top again.
    if (!goesUp && (_scroll?.hasClients ?? false)) _scroll!.jumpTo(0);
    final size = goesUp ? high : low;
    if (MediaQuery.disableAnimationsOf(context)) {
      _sheet.jumpTo(size);
    } else {
      _sheet.animateTo(
        size,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      );
    }
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final safeTop = MediaQuery.paddingOf(context).top;
      final pixel = constraints.maxWidth / sceneWidth;
      final line = MediaQuery.textScalerOf(context)
          .scale(Theme.of(context).textTheme.titleLarge!.fontSize!);
      final strip = (_aboveSummary + line * 1.2 + 8 + 18 + _belowSummary)
          .ceilToDouble();
      final view = constraints.maxHeight - strip;
      final title = Positioned(
        left: 20,
        right: 20,
        top: safeTop + 12,
        child: widget.title,
      );

      // Where the camp can't be seen as a whole, the page scrolls instead.
      if (view - safeTop < widget.scene.leastHeight * pixel) {
        return ListView(
          padding: EdgeInsets.zero,
          children: [
            SizedBox(
              height: safeTop + widget.scene.leastHeight * pixel,
              child: Stack(
                fit: StackFit.expand,
                children: [TallCampScene(widget.scene), title],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 16,
                children: [widget.summary, widget.details],
              ),
            ),
          ],
        );
      }

      final low = strip / constraints.maxHeight;
      // Leaves the title in view.
      final high = max(low, 1 - (safeTop + 84) / constraints.maxHeight);
      void toggle() => _toggle(low, high);
      return Stack(
        children: [
          Positioned.fill(bottom: strip, child: TallCampScene(widget.scene)),
          title,
          Positioned(
            left: 5 * pixel,
            bottom: strip + 4 * pixel,
            child: _Backpack(pixel: pixel, onTap: toggle),
          ),
          DraggableScrollableSheet(
            controller: _sheet,
            initialChildSize: low,
            minChildSize: low,
            maxChildSize: high,
            snap: true,
            builder: (context, scroll) {
              _scroll = scroll;
              return Material(
                color: AppColors.background,
                child: CustomScrollView(
                  controller: scroll,
                  slivers: [
                    PinnedHeaderSliver(
                      child: SizedBox(
                        height: strip,
                        child: _Strip(onTap: toggle, child: widget.summary),
                      ),
                    ),
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
                      sliver: SliverToBoxAdapter(child: widget.details),
                    ),
                  ],
                ),
              );
            },
          ),
        ],
      );
    },
  );
}

/// The top of the sheet, with a handle.
class _Strip extends StatelessWidget {
  const _Strip({required this.onTap, required this.child});

  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) => Material(
    color: AppColors.card,
    child: InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, _belowSummary),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(
              height: _aboveSummary,
              child: Center(
                child: SizedBox(
                  width: 52,
                  height: 6,
                  child: ColoredBox(color: AppColors.quietText),
                ),
              ),
            ),
            Expanded(child: child),
          ],
        ),
      ),
    ),
  );
}

/// Lies in the grass, and opens the details.
class _Backpack extends StatelessWidget {
  const _Backpack({required this.pixel, required this.onTap});

  /// Points for each pixel of the scene.
  final double pixel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: 'Camp details',
    child: Semantics(
      button: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: PixelPicture(_backpack, size: _backpack.width * pixel),
      ),
    ),
  );
}

final _backpack = PixelArt(
  const [
    '.......kkkkkk.......',
    '......kttttttk......',
    '......kt.kk.tk......',
    '....kkkkkkkkkkkk....',
    '...krrrrrrrrrrrrk...',
    '..krrrrrrrrrrrrrrk..',
    '..krrrrrryyrrrrrrk..',
    '..kRrrrryyyyrrrrRk..',
    '..kRRRRyyyyyyRRRRk..',
    '.kkkkkkkkyykkkkkkkk.',
    '.ktkrrrrryyrrrrrktk.',
    '.ktkrrkkkkkkkkrrktk.',
    '.ktkrrkttttttkrrktk.',
    '.kbkrrkTTyyTTkrrkbk.',
    '.kbkRrkTTTTTTkrRkbk.',
    '.kkkRRkkkkkkkkRRkkk.',
    '...kRRRRRRRRRRRRk...',
    '....kkkkkkkkkkkk....',
  ],
  colors: const {'R': Color(0xFFA5312E)},
);
