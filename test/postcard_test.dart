import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:habeat/account/account.dart';
import 'package:habeat/camp/camp_look.dart';
import 'package:habeat/camp/camp_screen.dart';
import 'package:habeat/camp/camp_time.dart';
import 'package:habeat/camp/postcard/tall_postcard.dart';
import 'package:habeat/camp/postcard/visitor_badge.dart';
import 'package:habeat/camp/scene/terrain.dart';
import 'package:habeat/core/dates.dart';
import 'package:habeat/core/theme.dart';
import 'package:habeat/core/today.dart';
import 'package:habeat/data/doc_store.dart';
import 'package:habeat/game/progress.dart';
import 'package:habeat/share/share_picture.dart';
import 'package:material_ui/material_ui.dart';

class _OnlyWide extends Terrain {
  const _OnlyWide();

  @override
  Color skyColor(CampTime time) => const Forest().skyColor(time);

  @override
  ImageProvider backdrop(CampTime time) => const Forest().backdrop(time);
}

class _WideLook extends CampLook {
  const _WideLook();

  @override
  Terrain get terrain => const _OnlyWide();
}

void main() {
  final today = DateTime(2027, 7, 21);
  final shared = <(String, Uint8List)>[];

  /// Opens the postcard after [days] days with [quests] quests on each.
  Future<void> open(
    WidgetTester tester,
    int days, {
    int quests = 1,
    CampLook look = const CampLook(),
    Size size = const Size(360, 4000),
  }) async {
    shared.clear();
    tester.view
      ..physicalSize = size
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
          campLookProvider.overrideWithValue(look),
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
    if (look.terrain.tall != null) {
      await tester.tap(find.byTooltip('Camp details'));
      await tester.pumpAndSettle();
    }
    await tester.tap(find.text('Share my camp'));
    await tester.pumpAndSettle();
  }

  List<String> badges(WidgetTester tester) => [
    for (final badge in tester.widgetList<TinyVisitorBadge>(
      find.byType(TinyVisitorBadge),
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
    // The size of a story, whatever the phone.
    final header = ByteData.sublistView(png);
    expect((header.getUint32(16), header.getUint32(20)), (1170, 2082));
  });

  testWidgets('the picture has every animal at camp, not the latest three', (
    tester,
  ) async {
    await open(tester, 100, quests: 5);
    for (final name in visitors.keys) {
      expect(
        find.descendant(
          of: find.byType(TallPostcard),
          matching: find.byKey(ValueKey('visitor-$name')),
        ),
        findsOneWidget,
      );
    }
  });

  testWidgets('the picture and the button fit on a small phone', (
    tester,
  ) async {
    await open(tester, 100, quests: 5, size: const Size(360, 640));
    final button = find.text('Share as a picture');
    expect(tester.getRect(button).bottom, lessThan(640));
    expect(
      tester.getRect(find.byType(TallPostcard)).bottom,
      lessThan(tester.getRect(button).top),
    );
  });

  testWidgets('a camp without a tall scene shares the wide one', (
    tester,
  ) async {
    await open(tester, 7, look: const _WideLook());
    expect(find.byType(TallPostcard), findsNothing);
    expect(find.text('7 nights by the fire'), findsOneWidget);
    expect(find.byType(VisitorBadge), findsNWidgets(2));
  });
}
