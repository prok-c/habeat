import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:habeat/account/account.dart';
import 'package:habeat/camp/camp_screen.dart';
import 'package:habeat/camp/camp_time.dart';
import 'package:habeat/camp/postcard/visitor_badge.dart';
import 'package:habeat/core/dates.dart';
import 'package:habeat/core/theme.dart';
import 'package:habeat/core/today.dart';
import 'package:habeat/data/doc_store.dart';
import 'package:habeat/game/progress.dart';
import 'package:habeat/share/share_picture.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  final today = DateTime(2027, 7, 21);
  final shared = <(String, Uint8List)>[];

  /// Opens the postcard after [days] days with [quests] quests on each.
  Future<void> open(WidgetTester tester, int days, {int quests = 1}) async {
    shared.clear();
    tester.view
      ..physicalSize = const Size(360, 4000)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final ids = [for (var i = 0; i < quests; i++) 'quest$i'];
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          localStoreProvider.overrideWithValue(
            MemoryDocStore({
              for (final id in ids) 'activities/$id': {'name': id},
              'routines/2026-01-01': {
                'days': {for (var day = 1; day <= 7; day++) '$day': ids},
              },
              for (var i = 1; i <= days; i++)
                'routineDays/${dateKey(addDays(today, -i))}': {
                  'done': {for (final id in ids) id: true},
                },
            }),
          ),
          cloudProvider.overrideWithValue(null),
          todayProvider.overrideWithValue(today),
          campTimeProvider.overrideWithValue(CampTime.night),
          sharePictureProvider.overrideWithValue(
            (name, png) async => shared.add((name, png)),
          ),
        ],
        child: MaterialApp(
          theme: buildTheme(),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: true),
            child: child!,
          ),
          home: const Scaffold(body: CampScreen()),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Camp details'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Share my camp'));
    await tester.pumpAndSettle();
  }

  List<String> badges(WidgetTester tester) => [
    for (final badge in tester.widgetList<VisitorBadge>(
      find.byType(VisitorBadge),
    ))
      badge.visitor.name,
  ];

  testWidgets('a new camp has no badges yet', (tester) async {
    await open(tester, 0);
    expect(find.text('My camp'), findsOneWidget);
    expect(find.text('The first animals are on their way'), findsOneWidget);
    expect(badges(tester), isEmpty);
  });

  testWidgets('only the animals that have come get a badge', (tester) async {
    await open(tester, 7);
    expect(find.text('7 nights by the fire'), findsOneWidget);
    expect(badges(tester), ['rabbit', 'fox']);
  });

  testWidgets('every animal fits, and it is shared as a picture', (
    tester,
  ) async {
    await open(tester, 100, quests: 5);
    expect(badges(tester), visitors.keys);
    await tester.runAsync(() async {
      await tester.tap(find.text('Share as a picture'));
      while (shared.isEmpty) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
    });
    await tester.pumpAndSettle();
    final (name, png) = shared.single;
    expect(name, 'habeat-camp-2027-07-21.png');
    // The same width on every phone.
    expect(ByteData.sublistView(png).getUint32(16), 1170);
  });
}
