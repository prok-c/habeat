import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:habeat/camp/camp_scene.dart';
import 'package:habeat/camp/camp_time.dart';
import 'package:habeat/camp/scene/home.dart';
import 'package:habeat/camp/scene/scene_layer.dart';
import 'package:habeat/camp/scene/tall_scene.dart';
import 'package:habeat/camp/scene/terrain.dart';
import 'package:habeat/camp/visitors/all_visitors.dart';
import 'package:habeat/camp/visitors/spot.dart';
import 'package:habeat/camp/visitors/squirrel.dart';
import 'package:habeat/camp/visitors/tap_move.dart';
import 'package:habeat/camp/visitors/visitor.dart';
import 'package:habeat/camp/visitors/visitor_choice.dart';
import 'package:habeat/core/dates.dart';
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
  String get about => throw UnimplementedError();
  @override
  final List<Spot> spots;

  @override
  PixelArt resting(int tick, {required bool isDark}) =>
      throw UnimplementedError();
  @override
  SoundEffect get sound => SoundEffect.fox;
  @override
  TapMove get move => throw UnimplementedError();
}

/// A place without trees.
class _Bare extends Forest {
  const _Bare();

  static const rock = Spot(x: 90, y: 40, leavesRight: true);

  @override
  Spot spotFor(Spot spot) => spot == Spot.leftTreetop ? rock : spot;
}

void main() {
  group('every visitor', () {
    test('has a milestone, in the order of the list', () {
      expect([for (final v in allVisitors) v.name], visitors.keys);
      for (final feat in Feat.values) {
        final goals = [
          for (final milestone in visitors.values)
            if (milestone.feat == feat) milestone.goal,
        ];
        expect(goals, [...goals]..sort());
      }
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
        for (final spot in visitor.spots) {
          for (var step = 0; step < visitor.move.steps(spot); step++) {
            final pose = visitor.move.pose(step, spot);
            for (final art in [?pose.art, ?pose.behind?.art]) {
              expect(art.rows.map((row) => row.length).toSet(), {art.width});
            }
          }
        }
        if (visitor.move case LeavesCamp(:final moving)) {
          expect(moving.map((art) => art.width).toSet(), hasLength(1));
        }
      });

      for (final spot in visitor.spots) {
        test('${visitor.name} makes its move at ${(spot.x, spot.y)}', () {
          final placed = VisitorAtSpot(visitor, spot);
          final poses = [
            for (var step = 0; step <= placed.outing; step++)
              placed.pose(80, step),
          ];
          expect(poses.first.isStartled, isTrue);
          expect(poses.last.art, placed.pose(80, null).art);
          expect((poses.last.x, poses.last.y), (spot.x, spot.y));
          final gone = poses.indexWhere((pose) => pose.art == null);
          if (visitor.move is! LeavesCamp) {
            expect(gone, -1);
            for (final pose in poses) {
              expect((pose.x - spot.x).abs(), lessThan(3));
            }
            return;
          }
          final back = poses.lastIndexWhere((pose) => pose.art == null);
          expect(back - gone, greaterThan(8));
          // It is at the edge when it disappears and when it returns.
          for (final pose in [poses[gone - 1], poses[back + 1]]) {
            final right = pose.x + pose.art!.width;
            expect(right <= 8 || pose.x >= 122, isTrue);
          }
        });
      }
    }
  });

  test('a dropped acorn lands on the ground, wherever it falls from', () {
    for (final spot in const Squirrel().spots) {
      final move = const Squirrel().move;
      final heights = [
        for (var step = 0; step < move.steps(spot); step++)
          move.pose(step, spot).behind!.y,
      ];
      expect(heights.first, spot.y + 10);
      expect(heights.last, 64);
      expect(heights.every((y) => y <= 64), isTrue);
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

  test('a terrain can put a spot elsewhere', () {
    final placed = placeVisitors(const [
      _Extra('a', [Spot.leftTreetop]),
      _Extra('b', [Spot.meadow]),
    ], terrain: const _Bare());
    expect([for (final p in placed) p.spot], [_Bare.rock, Spot.meadow]);
  });

  test('every visitor has a place of its own in the clearing', () {
    const scene = ForestClearing();
    final placed = placeInTall(
      allVisitors,
      roof: const Tent().closeRoof,
      scene: scene,
    );
    // Those in front are drawn over those behind.
    final rows = [for (final p in placed) p.spot.y];
    expect(rows, [...rows]..sort());
    // Only the owl has none, so it perches on the tent.
    expect(
      [
        for (final p in placed)
          if (!scene.places.containsKey(p.visitor.name)) p.visitor.name,
      ],
      ['owl'],
    );
    final areas = [
      for (final p in placed)
        Rect.fromLTWH(p.spot.x + 0.0, p.spot.y + 0.0, 16, 16),
    ];
    final view = Rect.fromLTRB(
      0,
      scene.height - scene.leastHeight + 0.0,
      sceneWidth + 0.0,
      scene.height + 0.0,
    );
    for (final (i, area) in areas.indexed) {
      expect(view.contains(area.topLeft), isTrue);
      expect(area.bottom, lessThan(view.bottom));
      expect(area.right, lessThanOrEqualTo(view.right));
      for (final other in areas.skip(i + 1)) {
        expect(area.overlaps(other), isFalse);
      }
    }
    for (final p in placed) {
      final last = p.visitor.move.pose(
        p.visitor.move.steps(p.spot) - 1,
        p.spot,
      );
      if (p.visitor is Squirrel) {
        expect(last.behind!.y + last.behind!.art!.height - 1, p.spot.floor);
      }
    }
  });

  test('those sent away stay out of the scene', () {
    List<String> names(Iterable<String> arrived, Iterable<String> away) => [
      for (final v in visitorsAtCamp(arrived, away)) v.name,
    ];
    expect(names([], []), isEmpty);
    expect(names(['fox', 'owl'], []), ['fox', 'owl']);
    expect(names(['fox', 'owl', 'stag'], ['owl']), ['fox', 'stag']);
    // The latest three, whatever their place in the list.
    expect(names(['fox', 'owl', 'stag', 'rabbit'], []), [
      'owl',
      'stag',
      'rabbit',
    ]);
    // There is room for all of them in a tall scene.
    expect(
      visitorsAtCamp(visitors.keys, [], room: allVisitors.length),
      hasLength(allVisitors.length),
    );
    // Sent away on another phone, but not here yet.
    expect(names(['fox'], ['stag']), ['fox']);
  });

  testWidgets('visitors join the scene as the best streak grows', (
    tester,
  ) async {
    for (final (best, names) in [
      (0, <String>{}),
      (2, <String>{}),
      (3, {'rabbit'}),
      (7, {'rabbit', 'fox'}),
      (14, {'rabbit', 'fox', 'hedgehog'}),
      (30, {'fox', 'hedgehog', 'owl'}),
      (100, {'hedgehog', 'owl', 'stag'}),
    ]) {
      await tester.pumpWidget(
        ProviderScope(
          key: ValueKey(best),
          overrides: [
            docStoreProvider.overrideWithValue(MemoryDocStore()),
            progressProvider.overrideWithValue(
              Progress(
                xp: 0,
                feats: {
                  Feat.streak: [
                    for (var i = 0; i < best; i++)
                      dateKey(addDays(DateTime(2027), i)),
                  ],
                },
              ),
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
