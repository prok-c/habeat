import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../core/theme.dart';
import '../logs/log_models.dart';

/// Room for the numbers on the left and the names underneath.
const _axisWidth = 28.0;
const _labelHeight = 24.0;

/// The softer shade for marks that aren't the point of a chart.
Color softened(Color color) => Color.lerp(color, AppColors.card, 0.5)!;

/// A chart drawn in squares. With [describe], tapping one of its [slots] says
/// what is there.
class PixelChart extends StatefulWidget {
  const PixelChart({
    super.key,
    required this.label,
    required this.slots,
    required this.paint,
    this.height = 150,
    this.left = 0,
    this.describe,
  });

  /// What a screen reader says in place of the picture.
  final String label;
  final int slots;
  final void Function(ChartCanvas canvas) paint;
  final double height;

  /// Width of the axis on the left.
  final double left;
  final String Function(int slot)? describe;

  @override
  State<PixelChart> createState() => _PixelChartState();
}

class _PixelChartState extends State<PixelChart> {
  int? _selected;

  @override
  void didUpdateWidget(PixelChart old) {
    super.didUpdateWidget(old);
    if (old.label != widget.label || old.slots != widget.slots) {
      _selected = null;
    }
  }

  void _select(double x, double width) {
    final slot = (x - widget.left) / (width - widget.left) * widget.slots;
    setState(() => _selected = slot.floor().clamp(0, widget.slots - 1));
  }

  @override
  Widget build(BuildContext context) {
    final describe = widget.describe;
    final chart = LayoutBuilder(
      builder: (_, box) => GestureDetector(
        onTapUp: describe == null
            ? null
            : (tap) => _select(tap.localPosition.dx, box.maxWidth),
        child: CustomPaint(
          size: Size(box.maxWidth, widget.height),
          painter: _ChartPainter(widget, _selected),
        ),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          label: widget.label,
          image: true,
          excludeSemantics: true,
          child: chart,
        ),
        if (describe != null)
          if (_selected case final slot?)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Semantics(
                liveRegion: true,
                child: Text(
                  describe(slot),
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
            ),
      ],
    );
  }
}

class _ChartPainter extends CustomPainter {
  const _ChartPainter(this.chart, this.selected);

  final PixelChart chart;
  final int? selected;

  @override
  void paint(Canvas canvas, Size size) => chart.paint(
    ChartCanvas._(
      canvas,
      Rect.fromLTRB(chart.left, 0, size.width, size.height - _labelHeight),
      chart.slots,
      selected,
    ),
  );

  @override
  bool shouldRepaint(_ChartPainter old) => true;
}

/// Draws in whole pixels, so that nothing looks smooth.
class ChartCanvas {
  ChartCanvas._(this._canvas, this.plot, this.slots, this.selected);

  final Canvas _canvas;

  /// Where the marks go. The axes sit outside it.
  final Rect plot;
  final int slots;
  final int? selected;

  double get slotWidth => plot.width / slots;
  double center(int slot) => plot.left + (slot + 0.5) * slotWidth;

  void rect(double x, double y, double width, double height, Color color) =>
      _canvas.drawRect(
        Rect.fromLTRB(
          x.roundToDouble(),
          y.roundToDouble(),
          (x + width).roundToDouble(),
          (y + height).roundToDouble(),
        ),
        Paint()
          ..color = color
          ..isAntiAlias = false,
      );

  /// Text centered on [x], or ending there, but never outside the chart.
  void text(
    String text,
    double x,
    double y, {
    Color color = AppColors.quietText,
    bool endsAtX = false,
  }) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          fontFamily: 'Jersey10',
          fontSize: 18,
          height: 1,
          color: color,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final left = x - painter.width / (endsAtX ? 1 : 2);
    painter
      ..paint(_canvas, Offset(max(0, min(left, plot.right - painter.width)), y))
      ..dispose();
  }

  void gridLine(double y, [String? label]) {
    rect(plot.left, y, plot.width, 1, AppColors.outline);
    if (label != null) text(label, plot.left - 6, y - 9, endsAtX: true);
  }

  void names(Map<int, String> names) {
    for (final MapEntry(key: slot, value: name) in names.entries) {
      text(name, center(slot), plot.bottom + 7);
    }
  }

  /// Marks the slot that was tapped.
  void selection() {
    if (selected case final slot?) {
      rect(
        plot.left + slot * slotWidth,
        plot.top,
        max(slotWidth, 3),
        plot.height,
        AppColors.emptyDay,
      );
    }
  }
}

/// At most five of [slots], spread evenly and ending at the last.
Map<int, String> spreadNames(int slots, String Function(int slot) name) {
  final step = max(1, (slots / 4).ceil());
  return {for (var slot = slots - 1; slot >= 0; slot -= step) slot: name(slot)};
}

/// Upright bars. The [strong] ones carry their value.
class BarsChart extends StatelessWidget {
  const BarsChart({
    super.key,
    required this.label,
    required this.values,
    required this.names,
    required this.show,
    required this.color,
    this.top,
    this.strong = const {},
    this.describe,
    this.height = 150,
  });

  final String label;

  /// Null where there is nothing to show.
  final List<double?> values;
  final Map<int, String> names;
  final String Function(double value) show;
  final Color color;

  /// The value of a full bar. Left out, it is the highest one.
  final double? top;

  /// Empty when every bar matters the same.
  final Set<int> strong;
  final String Function(int slot)? describe;
  final double height;

  @override
  Widget build(BuildContext context) => PixelChart(
    label: label,
    slots: values.length,
    height: height,
    describe: describe,
    paint: (canvas) {
      canvas.selection();
      final plot = canvas.plot;
      final highest = top ?? values.nonNulls.fold<double>(0, max);
      final room = plot.height - 22;
      final width = min(24.0, max(2.0, canvas.slotWidth * 0.7));
      canvas.gridLine(plot.bottom);
      for (final (slot, value) in values.indexed) {
        if (value == null || highest == 0) continue;
        final tall = value == 0 ? 0.0 : max(2.0, value / highest * room);
        final x = canvas.center(slot);
        canvas.rect(
          x - width / 2,
          plot.bottom - tall,
          width,
          tall,
          strong.isEmpty || strong.contains(slot) ? color : softened(color),
        );
        if (strong.contains(slot)) {
          canvas.text(
            show(value),
            x,
            plot.bottom - tall - 20,
            color: AppColors.text,
          );
        }
      }
      canvas.names(names);
    },
  );
}

/// A block for each planned quest, filled in when it was done.
class BlocksChart extends StatelessWidget {
  const BlocksChart({
    super.key,
    required this.label,
    required this.days,
    required this.names,
  });

  final String label;

  /// Null for days still to come.
  final List<({int planned, int done})?> days;
  final Map<int, String> names;

  @override
  Widget build(BuildContext context) => PixelChart(
    label: label,
    slots: days.length,
    height: 100,
    paint: (canvas) {
      final most = days.nonNulls.fold(1, (most, day) => max(most, day.planned));
      final tall = min(24.0, canvas.plot.height / most);
      final width = min(24.0, canvas.slotWidth - 2);
      for (final (slot, day) in days.indexed) {
        for (var i = 0; i < (day?.planned ?? 0); i++) {
          canvas.rect(
            canvas.center(slot) - width / 2,
            canvas.plot.bottom - (i + 1) * tall,
            width,
            max(1, tall - 2),
            i < day!.done ? AppColors.green : AppColors.emptyDay,
          );
        }
      }
      canvas.names(names);
    },
  );
}

extension on ChartCanvas {
  double scoreY(double score) =>
      plot.bottom - 4 - (score - 1) / (maxScore - 1) * (plot.height - 14);

  void scoreAxis(List<int> marks) {
    for (final mark in marks) {
      gridLine(scoreY(mark.toDouble()), '$mark');
    }
  }
}

/// Scores by day: a stepped [line], and a dot for each of [dots].
class ScoreChart extends StatelessWidget {
  const ScoreChart({
    super.key,
    required this.label,
    required this.line,
    required this.names,
    required this.color,
    this.dots = const [],
    this.marks = const [1, 4, 7, 10],
    this.height = 180,
    this.describe,
  });

  final String label;

  /// Null where the line has no value. Short gaps are bridged.
  final List<double?> line;
  final List<int?> dots;
  final Map<int, String> names;
  final Color color;
  final List<int> marks;
  final double height;
  final String Function(int slot)? describe;

  @override
  Widget build(BuildContext context) => PixelChart(
    label: label,
    slots: line.length,
    left: _axisWidth,
    height: height,
    describe: describe,
    paint: (canvas) {
      canvas
        ..selection()
        ..scoreAxis(marks);
      for (final (slot, score) in dots.indexed) {
        if (score == null) continue;
        canvas.rect(
          canvas.center(slot) - 2,
          canvas.scoreY(score.toDouble()) - 2,
          4,
          4,
          softened(color),
        );
      }
      Offset? last;
      for (final (slot, value) in line.indexed) {
        if (value == null) continue;
        final point = Offset(canvas.center(slot), canvas.scoreY(value));
        if (last != null) _steps(canvas, last, point);
        last = point;
      }
      // Where the line has got to. It also shows a line of only one day.
      if (last != null) {
        canvas.rect(last.dx - 4, last.dy - 4, 8, 8, AppColors.text);
      }
      canvas.names(names);
    },
  );

  void _steps(ChartCanvas canvas, Offset from, Offset to) {
    const size = 3.0;
    double snap(double y) => (y / size).round() * size;
    final count = max(1, ((to.dx - from.dx) / size).round());
    var before = snap(from.dy);
    for (var i = 0; i < count; i++) {
      final y = snap(from.dy + (to.dy - from.dy) * (i + 1) / count);
      canvas.rect(
        from.dx + (to.dx - from.dx) * i / count,
        min(y, before) - 1,
        (to.dx - from.dx) / count,
        max(size, (y - before).abs()),
        color,
      );
      before = y;
    }
  }
}

/// A bar from the lowest to the highest score, with a line at the average.
class SwingChart extends StatelessWidget {
  const SwingChart({
    super.key,
    required this.label,
    required this.swings,
    required this.names,
    required this.color,
    this.describe,
  });

  final String label;

  /// Null where nothing was scored.
  final List<({int low, int high, double mean})?> swings;
  final Map<int, String> names;
  final Color color;
  final String Function(int slot)? describe;

  @override
  Widget build(BuildContext context) => PixelChart(
    label: label,
    slots: swings.length,
    left: _axisWidth,
    height: 180,
    describe: describe,
    paint: (canvas) {
      canvas
        ..selection()
        ..scoreAxis(const [1, 4, 7, 10]);
      final width = min(18.0, canvas.slotWidth * 0.6);
      for (final (slot, swing) in swings.indexed) {
        if (swing == null) continue;
        final x = canvas.center(slot) - width / 2;
        final top = canvas.scoreY(swing.high.toDouble()) - 3;
        final bottom = canvas.scoreY(swing.low.toDouble()) + 3;
        canvas
          ..rect(x, top, width, bottom - top, softened(color))
          ..rect(x - 2, canvas.scoreY(swing.mean) - 2, width + 4, 4, color);
      }
      canvas.names(names);
    },
  );
}

/// A named bar lying on its side, with its value at the end.
class NamedBar extends StatelessWidget {
  const NamedBar({
    super.key,
    required this.name,
    required this.value,
    required this.text,
    required this.color,
    this.track = false,
  });

  final String name;

  /// From 0 to 1.
  final double value;
  final String text;
  final Color color;

  /// Whether to show how much is missing from a full bar.
  final bool track;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Expanded(
            flex: 5,
            child: Text(
              name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.titleSmall,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            flex: 5,
            child: Container(
              height: 14,
              color: track ? AppColors.emptyDay : null,
              alignment: Alignment.centerLeft,
              child: FractionallySizedBox(
                widthFactor: value.clamp(0, 1),
                heightFactor: 1,
                child: ColoredBox(color: color),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            flex: 3,
            child: Text(text, textAlign: TextAlign.end, style: quietStyle),
          ),
        ],
      ),
    ),
  );
}
