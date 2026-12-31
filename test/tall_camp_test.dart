import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:habeat/account/account.dart';
import 'package:habeat/camp/camp_look.dart';
import 'package:habeat/camp/camp_scene.dart';
import 'package:habeat/camp/camp_screen.dart';
import 'package:habeat/camp/camp_time.dart';
import 'package:habeat/camp/scene/terrain.dart';
import 'package:habeat/camp/visitors/all_visitors.dart';
import 'package:habeat/core/dates.dart';
import 'package:habeat/core/theme.dart';
import 'package:habeat/core/today.dart';
import 'package:habeat/data/doc_store.dart';
import 'package:material_ui/material_ui.dart';

/// Saves pictures of the camp there: --dart-define=PICTURES=/tmp/camp
const _pictures = String.fromEnvironment('PICTURES');

/// A terrain that has only the wide scene.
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
  const handle = 'Camp details';

  Future<MemoryDocStore> open(
    WidgetTester tester, {
    Size size = const Size(390, 764),
    int days = 100,
    CampTime time = CampTime.dusk,
    CampLook look = const CampLook(),
    double top = 0,
  }) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1
      ..padding = FakeViewPadding(top: top);
    addTearDown(tester.view.reset);
    final ids = ['Gym', 'Reading', 'Russian', 'FRM', 'Tennis'];
    final store = MemoryDocStore({
      for (final id in ids) 'activities/$id': {'name': id},
      'routines/2026-01-01': {
        'days': {for (var day = 1; day <= 7; day++) '$day': ids},
      },
      for (var i = 1; i <= days; i++)
        'routineDays/${dateKey(addDays(today, -i))}': {
          'done': {for (final id in ids) id: true},
        },
    });
    await tester.pumpWidget(
      ProviderScope(
        key: UniqueKey(),
        overrides: [
          localStoreProvider.overrideWithValue(store),
          cloudProvider.overrideWithValue(null),
          todayProvider.overrideWithValue(today),
          campTimeProvider.overrideWithValue(time),
          campLookProvider.overrideWithValue(look),
        ],
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: buildTheme(),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: true),
            child: child!,
          ),
          home: const RepaintBoundary(
            key: ValueKey('page'),
            child: Scaffold(body: CampScreen()),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return store;
  }

  Finder visitor(String name) => find.byKey(ValueKey('visitor-$name'));

  testWidgets('everyone fits in the clearing, above the summary', (
    tester,
  ) async {
    for (final size in const [Size(360, 560), Size(390, 764), Size(412, 920)]) {
      await open(tester, size: size, top: 24);
      expect(find.byType(DraggableScrollableSheet), findsOneWidget);
      final summary = tester.getRect(find.text('Level 10'));
      for (final v in allVisitors) {
        final area = tester.getRect(visitor(v.name));
        expect(area.bottom, lessThan(summary.top), reason: '$size ${v.name}');
        expect(area.top, greaterThan(24), reason: '$size ${v.name}');
      }
    }
  });

  testWidgets('the backpack and the strip open and close the details', (
    tester,
  ) async {
    await open(tester);
    final share = find.text('Share my camp').hitTestable();
    expect(share, findsNothing);
    await tester.tap(find.byTooltip(handle));
    await tester.pumpAndSettle();
    expect(share, findsOneWidget);
    // The title is still in view.
    expect(find.text('Save').hitTestable(), findsOneWidget);

    await tester.tap(find.text('Level 10'));
    await tester.pumpAndSettle();
    expect(share, findsNothing);

    await tester.drag(find.text('Level 10'), const Offset(0, -500));
    await tester.pumpAndSettle();
    expect(share, findsOneWidget);

    // It opens at the top again after scrolling down.
    await tester.drag(find.text('Habit streaks'), const Offset(0, -300));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Level 10'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip(handle));
    await tester.pumpAndSettle();
    expect(share, findsOneWidget);
  });

  testWidgets('a low screen scrolls instead', (tester) async {
    await open(tester, size: const Size(600, 600));
    expect(find.byType(DraggableScrollableSheet), findsNothing);
    expect(visitor('rabbit'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Share my camp'), 100);
    expect(find.text('Share my camp'), findsOneWidget);
  });

  testWidgets('a terrain without a tall scene keeps the wide one', (
    tester,
  ) async {
    await open(tester, look: const _WideLook());
    expect(find.byType(CampScene), findsOneWidget);
    expect(find.byType(TallCampScene), findsNothing);
    expect([
      for (final v in allVisitors)
        if (visitor(v.name).evaluate().isNotEmpty) v.name,
    ], hasLength(3));
    expect(find.text('Share my camp').hitTestable(), findsOneWidget);
  });

  testWidgets('pictures', (tester) async {
    Future<void> take(String name) async {
      final page = tester.renderObject<RenderRepaintBoundary>(
        find.byKey(const ValueKey('page')),
      );
      await tester.runAsync(() async {
        for (final element in find.byType(Image).evaluate()) {
          await precacheImage((element.widget as Image).image, element);
        }
      });
      await tester.pumpAndSettle();
      await tester.runAsync(() async {
        final image = await page.toImage(pixelRatio: 2);
        final png = await image.toByteData(format: ui.ImageByteFormat.png);
        File('$_pictures/$name.png')
          ..createSync(recursive: true)
          ..writeAsBytesSync(png!.buffer.asUint8List());
      });
    }

    for (final time in CampTime.values) {
      await open(tester, time: time, top: 40);
      await take(time.name);
    }
    await tester.tap(find.byTooltip(handle));
    await tester.pumpAndSettle();
    await take('details');
    await open(tester, days: 3, time: CampTime.day, top: 40);
    await take('new');
    await open(tester, size: const Size(360, 560), top: 24);
    await take('small');
    await open(tester, size: const Size(412, 920), top: 40);
    await take('large');
    await open(tester, look: const _WideLook(), top: 40);
    await take('wide');
  }, skip: _pictures == '');
}
