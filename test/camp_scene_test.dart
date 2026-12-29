import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:habeat/camp/camp_scene.dart';
import 'package:habeat/camp/camp_time.dart';
import 'package:habeat/camp/visitors/all_visitors.dart';
import 'package:habeat/camp/visitors/spot.dart';
import 'package:habeat/camp/visitors/visitor.dart';
import 'package:habeat/camp/visitors/visitor_choice.dart';
import 'package:habeat/core/pixel_art.dart';
import 'package:habeat/data/doc_store.dart';
import 'package:habeat/data/providers.dart';
import 'package:habeat/game/progress.dart';
import 'package:habeat/game/progress_provider.dart';
import 'package:habeat/sound/sound_effects.dart';
import 'package:material_ui/material_ui.dart';

/// Stands in for visitors that are still to come.
class _Extra extends Visitor {
  const _Extra(this.name, this.spots);

  @override
  final String name;
  @override
  final List<Spot> spots;

  @override
  PixelArt resting(int tick, {required bool isDark}) => moving.first;
  @override
  SoundEffect get sound => SoundEffect.fox;
  @override
  List<PixelArt> get moving => throw UnimplementedError();
  @override
  bool get facesRight => true;
  @override
  int get stride => 1;
}

void main() {
  group('every visitor', () {
    test('has days to arrive after, in the order of the list', () {
      expect([for (final v in allVisitors) v.name], visitors.keys);
      final days = visitors.values.toList();
      expect(days, [...days]..sort());
    });

    test('has enough different spots', () {
      for (final visitor in allVisitors) {
        expect(
          visitor.spots.toSet().length,
          greaterThanOrEqualTo(maxAtCamp),
          reason: visitor.name,
        );
      }
    });

    for (final visitor in allVisitors) {
      test('${visitor.name} is drawn in the right size', () {
        for (var tick = 0; tick < 400; tick++) {
          final art = visitor.resting(tick, isDark: tick.isEven);
          expect((art.width, art.height), (16, 16));
        }
        for (final art in visitor.moving) {
          expect(art.width, visitor.moving.first.width);
          expect(art.rows.map((row) => row.length).toSet(), {art.width});
        }
      });

      for (final spot in visitor.spots) {
        test('${visitor.name} leaves ${spot.name} and comes back', () {
          final placed = VisitorAtSpot(visitor, spot);
          final poses = [
            for (var step = 0; step <= placed.outing; step++)
              placed.pose(80, step),
          ];
          expect(poses.first.isStartled, isTrue);
          final gone = poses.indexWhere((pose) => pose.art == null);
          final back = poses.lastIndexWhere((pose) => pose.art == null);
          expect(back - gone, greaterThan(8));
          // It is at the edge when it disappears and when it returns.
          for (final pose in [poses[gone - 1], poses[back + 1]]) {
            final right = pose.x + pose.art!.width;
            expect(right <= 8 || pose.x >= 122, isTrue);
          }
          expect(poses.last.art, placed.pose(80, null).art);
          expect((poses.last.x, poses.last.y), (spot.x, spot.y));
        });
      }
    }
  });

  test('visitors that like the same spot each get one', () {
    const spots = [Spot.tentTop, Spot.leftTreetop, Spot.rightTreetop];
    final placed = placeVisitors(const [
      _Extra('a', spots),
      _Extra('b', spots),
      _Extra('c', spots),
      _Extra('d', spots),
    ]);
    expect([for (final p in placed) p.spot], spots);
  });

  test('those sent away stay out of the scene', () {
    List<String> names(Iterable<String> arrived, Iterable<String> away) => [
      for (final v in visitorsAtCamp(arrived, away)) v.name,
    ];
    expect(names([], []), isEmpty);
    expect(names(['fox', 'owl'], []), ['fox', 'owl']);
    expect(names(['fox', 'owl', 'stag'], ['owl']), ['fox', 'stag']);
    // Sent away on another phone, but not here yet.
    expect(names(['fox'], ['stag']), ['fox']);
  });

  testWidgets('visitors join the scene as the best streak grows', (
    tester,
  ) async {
    for (final (best, names) in [
      (0, <String>{}),
      (6, <String>{}),
      (7, {'fox'}),
      (30, {'fox', 'owl'}),
      (100, {'fox', 'owl', 'stag'}),
    ]) {
      await tester.pumpWidget(
        ProviderScope(
          key: ValueKey(best),
          overrides: [
            docStoreProvider.overrideWithValue(MemoryDocStore()),
            progressProvider.overrideWithValue(
              Progress(xp: 0, fire: Streak(best: best)),
            ),
          ],
          child: const MaterialApp(home: CampScene(child: SizedBox())),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('sky')), findsOneWidget);
      for (final visitor in allVisitors) {
        expect(
          find.byKey(ValueKey('visitor-${visitor.name}')),
          names.contains(visitor.name) ? findsOneWidget : findsNothing,
          reason: '${visitor.name} with a best streak of $best',
        );
      }
    }
  });

  test('the light follows the clock', () {
    CampTime at(int hour, [int minute = 0]) =>
        CampTime.at(DateTime(2027, 1, 1, hour, minute));
    expect(at(0), CampTime.night);
    expect(at(4, 59), CampTime.night);
    expect(at(5), CampTime.dawn);
    expect(at(8), CampTime.day);
    expect(at(16, 59), CampTime.day);
    expect(at(17), CampTime.dusk);
    expect(at(20), CampTime.night);
  });
}
