import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/dates.dart';
import '../core/theme.dart';
import '../logs/log_models.dart';
import 'analytics.dart';
import 'analytics_provider.dart';
import 'analytics_screen.dart';
import 'chart_card.dart';

/// Every day of a year as one square, brighter for a better score.
class PixelYearScreen extends ConsumerStatefulWidget {
  const PixelYearScreen({super.key, required this.title});

  /// Of the [ScoreSeries] to show.
  final String title;

  @override
  ConsumerState<PixelYearScreen> createState() => _PixelYearScreenState();
}

class _PixelYearScreenState extends ConsumerState<PixelYearScreen> {
  int? _picked;

  @override
  Widget build(BuildContext context) {
    final records = ref.watch(recordsProvider);
    final index =
        records?.series.indexWhere((series) => series.title == widget.title) ??
        -1;
    if (records == null || index < 0) {
      return AnalyticsPage(title: widget.title, children: null);
    }
    final series = records.series[index];
    final years = series.years.toList()..sort();
    final year =
        _picked ??
        years.lastWhere(
          (year) => year <= records.today.year,
          orElse: () => years.first,
        );
    final at = years.indexOf(year);
    final scored = series.within(Period(PeriodKind.year, DateTime(year)).span);
    return AnalyticsPage(
      title: '$year in pixels',
      children: [
        if (years.length > 1)
          PeriodStepper(
            name: '$year',
            onEarlier: at > 0
                ? () => setState(() => _picked = years[at - 1])
                : null,
            onLater: at < years.length - 1
                ? () => setState(() => _picked = years[at + 1])
                : null,
          ),
        if (scored.isEmpty)
          ChartCard.notEnough(
            title: '${series.title}, day by day',
            needs: 'No day in $year has a score.',
          )
        else ...[
          ChartCard(
            title: '${series.title}, day by day',
            finding: 'Brighter means a better score. Tap a day to see it.',
            child: _PixelYear(
              key: ValueKey(year),
              series: series,
              year: year,
              today: records.today,
              color: seriesColor(index),
            ),
          ),
          _months(series, year),
          TileRow(
            children: [
              FigureTile(
                label: 'Average',
                figure: average(scored)!.toStringAsFixed(1),
                detail: 'out of $maxScore',
              ),
              FigureTile(
                label: 'Scored',
                figure: '${scored.length}',
                detail: scored.length == 1 ? 'day' : 'days',
              ),
            ],
          ),
        ],
      ],
    );
  }

  Widget _months(ScoreSeries series, int year) {
    final averages = [
      for (var month = 1; month <= 12; month++)
        switch (series.within(
          Period(PeriodKind.month, DateTime(year, month)).span,
        )) {
          // A few days don't speak for a month.
          final scores when scores.length >= 5 => average(scores),
          _ => null,
        },
    ];
    final found = extremes(averages, 1);
    if (found == null) {
      return const ChartCard.notEnough(
        title: 'Best and lowest month',
        needs: 'It takes two months with five scored days each.',
      );
    }
    Widget tile(String label, int month) => FigureTile(
      label: label,
      figure: monthNames[month],
      detail: '${averages[month]!.toStringAsFixed(1)} average',
    );
    return TileRow(
      children: [
        tile('Best month', found.highest),
        tile('Lowest month', found.lowest),
      ],
    );
  }
}

class _PixelYear extends StatefulWidget {
  const _PixelYear({
    super.key,
    required this.series,
    required this.year,
    required this.today,
    required this.color,
  });

  final ScoreSeries series;
  final int year;
  final DateTime today;
  final Color color;

  @override
  State<_PixelYear> createState() => _PixelYearState();
}

const _left = 26.0;
const _top = 24.0;
const _rowHeight = 16.0;

class _PixelYearState extends State<_PixelYear> {
  DateTime? _selected;

  /// From the lowest scores to the highest, two to a shade.
  late final _shades = [
    for (final part in [0.3, 0.5, 0.72, 1.0])
      Color.lerp(AppColors.card, widget.color, part)!,
    Color.lerp(widget.color, Colors.white, 0.65)!,
  ];

  void _select(Offset at, double width) {
    final month = ((at.dx - _left) / (width - _left) * 12).floor() + 1;
    final day = ((at.dy - _top) / _rowHeight).floor() + 1;
    if (month < 1 || month > 12 || day < 1) return;
    if (day > daysInMonth(widget.year, month)) return;
    setState(() => _selected = DateTime(widget.year, month, day));
  }

  String _describe(DateTime day) => switch (widget.series.on(day)) {
    final score? => '${longDate(day)}: $score/$maxScore',
    null => '${longDate(day)}: no score',
  };

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Semantics(
        image: true,
        label: '${widget.series.title} score for each day of ${widget.year}',
        child: LayoutBuilder(
          builder: (_, box) => GestureDetector(
            onTapUp: (tap) => _select(tap.localPosition, box.maxWidth),
            child: CustomPaint(
              size: Size(box.maxWidth, _top + 31 * _rowHeight),
              painter: _YearPainter(widget, _shades, _selected),
            ),
          ),
        ),
      ),
      const SizedBox(height: 12),
      Wrap(
        spacing: 12,
        runSpacing: 4,
        children: [
          for (final (i, shade) in _shades.indexed)
            _key(shade, '${i * 2 + 1}-${i * 2 + 2}'),
          _key(null, 'No score'),
        ],
      ),
      if (_selected case final day?)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Semantics(
            liveRegion: true,
            child: Text(
              _describe(day),
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
        ),
    ],
  );

  Widget _key(Color? shade, String text) => Row(
    mainAxisSize: MainAxisSize.min,
    spacing: 6,
    children: [
      SizedBox.square(
        dimension: 14,
        child: Center(
          child: Container(
            width: shade == null ? 4 : 14,
            height: shade == null ? 4 : 14,
            color: shade ?? AppColors.quietText,
          ),
        ),
      ),
      Text(text, style: quietStyle),
    ],
  );
}

class _YearPainter extends CustomPainter {
  const _YearPainter(this.year, this.shades, this.selected);

  final _PixelYear year;
  final List<Color> shades;
  final DateTime? selected;

  @override
  void paint(Canvas canvas, Size size) {
    final column = (size.width - _left) / 12;
    for (var month = 1; month <= 12; month++) {
      _text(
        canvas,
        monthNames[month - 1][0],
        Offset(_left + (month - 0.5) * column, 2),
      );
      for (var day = 1; day <= daysInMonth(year.year, month); day++) {
        final date = DateTime(year.year, month, day);
        final box = Rect.fromLTWH(
          (_left + (month - 1) * column + 1).roundToDouble(),
          _top + (day - 1) * _rowHeight + 1,
          (column - 2).floorToDouble(),
          _rowHeight - 2,
        );
        final paint = Paint()..isAntiAlias = false;
        if (year.series.on(date) case final score?) {
          canvas.drawRect(box, paint..color = shades[(score - 1) ~/ 2]);
        } else if (!date.isAfter(year.today)) {
          canvas.drawRect(
            Rect.fromCenter(center: box.center, width: 4, height: 4),
            paint..color = AppColors.quietText,
          );
        }
        if (date == selected || date == year.today) {
          canvas.drawRect(
            box,
            paint
              ..color = date == selected ? Colors.white : AppColors.text
              ..style = PaintingStyle.stroke
              ..strokeWidth = 2,
          );
        }
      }
    }
    for (final day in const [1, 5, 10, 15, 20, 25, 31]) {
      _text(
        canvas,
        '$day',
        Offset(_left / 2 - 3, _top + (day - 1) * _rowHeight - 1),
      );
    }
  }

  /// Text centered on the x of [at].
  void _text(Canvas canvas, String text, Offset at) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: const TextStyle(
          fontFamily: 'Jersey10',
          fontSize: 18,
          height: 1,
          color: AppColors.quietText,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    painter
      ..paint(canvas, at - Offset(painter.width / 2, 0))
      ..dispose();
  }

  @override
  bool shouldRepaint(_YearPainter old) => true;
}
