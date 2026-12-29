import 'package:material_ui/material_ui.dart';

import '../core/pixel.dart';
import '../core/theme.dart';

/// A panel with a graph, and one line that says what it shows.
class ChartCard extends StatelessWidget {
  const ChartCard({
    super.key,
    required this.title,
    this.figure,
    this.unit,
    this.finding,
    this.child,
    this.onTap,
  });

  /// In place of a graph that would have too little to show.
  const ChartCard.notEnough({
    super.key,
    required this.title,
    required String needs,
    this.onTap,
  }) : figure = null,
       unit = null,
       finding = 'Not enough data yet. $needs',
       child = null;

  final String title;

  /// A headline number on the right, such as 6.3 with the unit "/10".
  final String? figure;
  final String? unit;
  final String? finding;

  /// The graph. Left out while there is nothing to draw.
  final Widget? child;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Panel(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Semantics(
                    header: true,
                    child: Text(title, style: text.titleLarge),
                  ),
                ),
                if (figure case final figure?)
                  Text.rich(
                    TextSpan(
                      text: figure,
                      style: text.headlineSmall,
                      children: [
                        if (unit case final unit?)
                          TextSpan(text: ' $unit', style: quietStyle),
                      ],
                    ),
                  ),
              ],
            ),
            if (finding case final finding?)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(finding, style: quietStyle),
              ),
            if (child case final child?)
              Padding(padding: const EdgeInsets.only(top: 14), child: child),
          ],
        ),
      ),
    );
  }
}

/// A row of choices, with the current one in gold.
class Choices<T> extends StatelessWidget {
  const Choices({
    super.key,
    required this.values,
    required this.current,
    required this.name,
    required this.onChanged,
  });

  final List<T> values;
  final T current;
  final String Function(T value) name;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Row(
      spacing: 8,
      children: [
        for (final value in values)
          Expanded(
            child: Semantics(
              button: true,
              selected: value == current,
              child: Material(
                color: value == current ? AppColors.gold : AppColors.emptyDay,
                shape: const PixelBorder(),
                clipBehavior: Clip.hardEdge,
                child: InkWell(
                  onTap: () => onChanged(value),
                  child: Container(
                    height: 48,
                    alignment: Alignment.center,
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        name(value),
                        style: TextStyle(
                          color: value == current
                              ? AppColors.background
                              : AppColors.text,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    ),
  );
}

/// The frame of every analytics page.
class AnalyticsPage extends StatelessWidget {
  const AnalyticsPage({super.key, required this.title, required this.children});

  final String title;

  /// Null while the records load.
  final List<Widget>? children;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(title)),
    body: SafeArea(
      child: children == null
          ? const SizedBox()
          : ListView(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
              children: children!,
            ),
    ),
  );
}
