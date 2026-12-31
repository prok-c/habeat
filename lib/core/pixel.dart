import 'package:material_ui/material_ui.dart';

import 'theme.dart';

/// A box with one square notched out of each corner.
class PixelBorder extends OutlinedBorder {
  const PixelBorder({super.side, this.notch = 4});

  final double notch;

  Path _path(Rect r) => Path()
    ..addPolygon([
      Offset(r.left + notch, r.top),
      Offset(r.right - notch, r.top),
      Offset(r.right - notch, r.top + notch),
      Offset(r.right, r.top + notch),
      Offset(r.right, r.bottom - notch),
      Offset(r.right - notch, r.bottom - notch),
      Offset(r.right - notch, r.bottom),
      Offset(r.left + notch, r.bottom),
      Offset(r.left + notch, r.bottom - notch),
      Offset(r.left, r.bottom - notch),
      Offset(r.left, r.top + notch),
      Offset(r.left + notch, r.top + notch),
    ], true);

  @override
  Path getOuterPath(Rect rect, {TextDirection? textDirection}) => _path(rect);

  @override
  Path getInnerPath(Rect rect, {TextDirection? textDirection}) =>
      _path(rect.deflate(side.width));

  @override
  void paint(Canvas canvas, Rect rect, {TextDirection? textDirection}) {
    if (side.style == BorderStyle.none || side.width == 0) return;
    canvas.drawPath(
      Path()
        ..fillType = PathFillType.evenOdd
        ..addPath(getOuterPath(rect), Offset.zero)
        ..addPath(getInnerPath(rect), Offset.zero),
      Paint()..color = side.color,
    );
  }

  @override
  PixelBorder copyWith({BorderSide? side}) =>
      PixelBorder(side: side ?? this.side, notch: notch);

  @override
  PixelBorder scale(double t) =>
      PixelBorder(side: side.scale(t), notch: notch * t);

  @override
  bool operator ==(Object other) =>
      other is PixelBorder && other.side == side && other.notch == notch;

  @override
  int get hashCode => Object.hash(side, notch);
}

/// A picture drawn pixel by pixel, scaled up without smoothing.
class Sprite extends StatelessWidget {
  const Sprite(this.name, {super.key, required this.size, this.color});

  final String name;
  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) => Image.asset(
    'assets/sprites/$name.png',
    width: size,
    height: size,
    fit: BoxFit.fill,
    color: color,
    filterQuality: FilterQuality.none,
    excludeFromSemantics: true,
  );
}

/// A 12 by 12 icon that takes its color from the button or bar it is in.
class PixelIcon extends StatelessWidget {
  const PixelIcon(
    this.name, {
    super.key,
    this.size = 24,
    this.color,
    this.flipped = false,
  });

  final String name;
  final double size;
  final Color? color;
  final bool flipped;

  @override
  Widget build(BuildContext context) => Transform.flip(
    flipX: flipped,
    child: Sprite(
      'icon_$name',
      size: size,
      color: color ?? IconTheme.of(context).color,
    ),
  );
}

/// The panel used for every row and box.
class Panel extends StatelessWidget {
  const Panel({
    super.key,
    required this.child,
    this.onTap,
    this.onLongPress,
    this.border = BorderSide.none,
    this.padding = const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
  });

  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final BorderSide border;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) => Material(
    color: AppColors.card,
    shape: PixelBorder(side: border),
    clipBehavior: Clip.hardEdge,
    child: InkWell(
      onTap: onTap,
      onLongPress: onLongPress,
      child: Padding(padding: padding, child: child),
    ),
  );
}

/// A small square of color, or an empty one.
class Swatch extends StatelessWidget {
  const Swatch({
    super.key,
    this.color,
    this.size = 28,
    this.selected = false,
    this.child,
  });

  final Color? color;
  final double size;
  final bool selected;
  final Widget? child;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    alignment: Alignment.center,
    decoration: ShapeDecoration(
      color: color ?? AppColors.background,
      shape: PixelBorder(
        notch: 3,
        side: BorderSide(
          width: 3,
          color: selected
              ? Colors.white
              : color == null || color == Colors.black
              ? AppColors.outline
              : color!,
        ),
      ),
    ),
    child: child,
  );
}

/// How full something is, from 0 to 1.
class PixelBar extends StatelessWidget {
  const PixelBar(
    this.value, {
    super.key,
    this.color = AppColors.gold,
    this.animated = true,
  });

  final double value;
  final Color color;

  /// Off for a bar that moves all the time, which would never stop drawing.
  final bool animated;

  @override
  Widget build(BuildContext context) => Container(
    height: 18,
    padding: const EdgeInsets.all(3),
    decoration: const ShapeDecoration(
      color: AppColors.background,
      shape: PixelBorder(
        notch: 3,
        side: BorderSide(width: 3, color: AppColors.outline),
      ),
    ),
    child: TweenAnimationBuilder(
      tween: Tween(end: value.clamp(0.0, 1.0)),
      duration: !animated || MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 400),
      builder: (_, value, _) => Align(
        alignment: Alignment.centerLeft,
        child: FractionallySizedBox(
          widthFactor: value,
          heightFactor: 1,
          child: ColoredBox(color: color),
        ),
      ),
    ),
  );
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key, this.trailing, this.action});

  final String text;
  final String? trailing;

  /// A button at the end, 48 high.
  final Widget? action;

  @override
  Widget build(BuildContext context) => Padding(
    // The button brings empty space of its own.
    padding: action == null
        ? const EdgeInsets.fromLTRB(4, 20, 4, 10)
        : const EdgeInsets.fromLTRB(4, 10, 0, 0),
    child: Row(
      children: [
        Expanded(
          child: Semantics(
            header: true,
            child: Text(text, style: Theme.of(context).textTheme.titleLarge),
          ),
        ),
        if (trailing case final trailing?) Text(trailing, style: quietStyle),
        ?action,
      ],
    ),
  );
}

/// One of a few choices side by side, with an optional quiet line below it.
class PickButton extends StatelessWidget {
  const PickButton(
    this.text, {
    super.key,
    this.detail,
    required this.selected,
    required this.onTap,
  });

  final String text;
  final String? detail;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected ? AppColors.background : null;
    return Semantics(
      button: true,
      selected: selected,
      label: [text, ?detail].join(', '),
      excludeSemantics: true,
      onTap: onTap,
      child: Material(
        color: selected ? AppColors.gold : AppColors.emptyDay,
        shape: const PixelBorder(notch: 3),
        clipBehavior: Clip.hardEdge,
        child: InkWell(
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(minHeight: 48),
            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
            alignment: Alignment.center,
            // Large text shrinks to fit, so that all stay side by side.
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Column(
                children: [
                  Text(text, style: TextStyle(color: color)),
                  if (detail case final detail?)
                    Text(detail, style: quietStyle.copyWith(color: color)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
