import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/dates.dart';
import '../core/palette.dart';
import '../core/theme.dart';
import '../core/today.dart';
import 'day_editor.dart';
import 'log_form.dart';
import 'log_models.dart';
import 'log_repository.dart';

/// One log's year. Swiping moves between logs.
class YearScreen extends ConsumerStatefulWidget {
  const YearScreen({super.key, required this.initialLogId});

  final String initialLogId;

  @override
  ConsumerState<YearScreen> createState() => _YearScreenState();
}

class _YearScreenState extends ConsumerState<YearScreen> {
  late var _page = (ref.read(logsProvider).value ?? const <Log>[])
      .indexWhere((log) => log.id == widget.initialLogId)
      .clamp(0, 1 << 30);
  late final _pages = PageController(initialPage: _page);

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final logs = ref.watch(logsProvider).value ?? const <Log>[];
    if (logs.isEmpty) return const Scaffold();
    final page = _page.clamp(0, logs.length - 1);
    final log = logs[page];
    return Scaffold(
      appBar: AppBar(
        title: Column(
          children: [
            Text(log.title, style: const TextStyle(fontSize: 26)),
            Text(
              '${log.year}  ·  ${page + 1}/${logs.length}',
              style: const TextStyle(fontSize: 12, color: AppColors.quietText),
            ),
          ],
        ),
        toolbarHeight: 72,
        actions: [
          IconButton(
            tooltip: 'New log',
            onPressed: () => showLogForm(context, year: log.year),
            icon: const Icon(Icons.add),
          ),
        ],
      ),
      body: SafeArea(
        child: PageView(
          controller: _pages,
          onPageChanged: (page) => setState(() => _page = page),
          children: [for (final log in logs) _YearGrid(log: log)],
        ),
      ),
    );
  }
}

class _YearGrid extends ConsumerWidget {
  const _YearGrid({required this.log});

  final Log log;

  static const _labelWidth = 24.0;
  static const _headerHeight = 20.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final entries = ref.watch(daysProvider(log.id)).value ?? const {};
    final today = ref.watch(todayProvider);
    final isThisYear = log.year == today.year;
    return LayoutBuilder(
      builder: (context, box) {
        // Fill the screen height when there is room, and scroll when not.
        final rowHeight = ((box.maxHeight - _headerHeight - 16) / 31).clamp(
          20.0,
          30.0,
        );
        TextStyle label(bool current) => TextStyle(
          fontSize: 11,
          color: current ? AppColors.danger : AppColors.quietText,
        );
        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(12, 0, 24, 16),
          child: Column(
            children: [
              ExcludeSemantics(
                child: SizedBox(
                  height: _headerHeight,
                  child: Row(
                    children: [
                      const SizedBox(width: _labelWidth),
                      for (var month = 1; month <= 12; month++)
                        Expanded(
                          child: Text(
                            monthNames[month - 1][0],
                            textAlign: TextAlign.center,
                            textScaler: TextScaler.noScaling,
                            style: label(isThisYear && month == today.month),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              for (var day = 1; day <= 31; day++)
                SizedBox(
                  height: rowHeight,
                  child: Row(
                    children: [
                      SizedBox(
                        width: _labelWidth,
                        child: ExcludeSemantics(
                          child: Text(
                            '$day',
                            textAlign: TextAlign.center,
                            textScaler: TextScaler.noScaling,
                            style: label(isThisYear && day == today.day),
                          ),
                        ),
                      ),
                      for (var month = 1; month <= 12; month++)
                        Expanded(
                          child: day > daysInMonth(log.year, month)
                              ? const SizedBox()
                              : _DaySquare(
                                  log: log,
                                  day: DateTime(log.year, month, day),
                                  today: today,
                                  entry:
                                      entries[dateKey(
                                        DateTime(log.year, month, day),
                                      )] ??
                                      DayEntry.empty,
                                ),
                        ),
                    ],
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _DaySquare extends StatelessWidget {
  const _DaySquare({
    required this.log,
    required this.day,
    required this.today,
    required this.entry,
  });

  final Log log;
  final DateTime day;
  final DateTime today;
  final DayEntry entry;

  @override
  Widget build(BuildContext context) {
    final color = entry.color;
    final background = color == null ? AppColors.emptyDay : hexColor(color);
    return Semantics(
      button: true,
      label: [
        longDate(day),
        if (color != null) colorName(color) else 'no color',
        if (entry.hasText) 'has a note',
      ].join(', '),
      child: GestureDetector(
        key: ValueKey('day-${dateKey(day)}'),
        behavior: HitTestBehavior.opaque,
        onTap: () => day.isAfter(today)
            ? (ScaffoldMessenger.of(context)
                ..clearSnackBars()
                ..showSnackBar(
                  const SnackBar(content: Text("This day hasn't come yet.")),
                ))
            : showDayEditor(context, log: log, day: day),
        child: Container(
          margin: const EdgeInsets.all(1.5),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: background,
            borderRadius: BorderRadius.circular(6),
            border: Border.all(
              color: day == today
                  ? Colors.white
                  : color == null
                  ? background
                  : AppColors.outline,
            ),
          ),
          child: entry.hasText
              ? Container(
                  width: 5,
                  height: 5,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: background.computeLuminance() > 0.3
                        ? Colors.black
                        : Colors.white,
                  ),
                )
              : null,
        ),
      ),
    );
  }
}
