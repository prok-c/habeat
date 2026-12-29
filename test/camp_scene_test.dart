import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:habeat/camp/camp_animals.dart';
import 'package:habeat/camp/camp_art.dart';
import 'package:habeat/camp/camp_scene.dart';
import 'package:habeat/camp/camp_time.dart';
import 'package:habeat/game/progress.dart';
import 'package:habeat/game/progress_provider.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test('every row of a drawing is equally wide', () {
    for (final art in [
      ...fireFrames,
      ...foxRunning,
      foxSitting,
      foxBlinking,
      foxWagging,
      surprise,
      owlAwake,
      owlAsleep,
      stagStanding,
      stagBlinking,
      stagListening,
      ...owlFlying,
      ...stagLeaping,
      ...birdFlying,
      ...clouds,
    ]) {
      expect(art.rows.map((row) => row.length).toSet(), {art.width});
    }
  });

  for (final animal in Animal.values) {
    test('a tapped ${animal.name} jumps, leaves and comes back', () {
      final poses = [
        for (var step = 0; step <= animal.outing; step++) animal.pose(80, step),
      ];
      expect(poses.first.isStartled, isTrue);
      final gone = poses.indexWhere((pose) => pose.art == null);
      final back = poses.lastIndexWhere((pose) => pose.art == null);
      expect(back - gone, greaterThan(8));
      // It is at the edge when it disappears and when it returns.
      for (final pose in [poses[gone - 1], poses[back + 1]]) {
        final width = pose.art!.width;
        expect(pose.x <= 8 - width || pose.x >= 122, isTrue);
      }
      expect(poses.last.art, animal.pose(80, null).art);
      expect((poses.last.x, poses.last.y), (animal.x, animal.y));
    });
  }

  test('every animal in the scene is a visitor in the game', () {
    expect(
      {for (final animal in Animal.values) animal.name},
      {...visitors.keys},
    );
  });

  testWidgets('animals join the scene as the best streak grows', (
    tester,
  ) async {
    for (final (best, animals) in [
      (0, <Animal>{}),
      (6, <Animal>{}),
      (7, {Animal.fox}),
      (30, {Animal.fox, Animal.owl}),
      (100, {Animal.fox, Animal.owl, Animal.stag}),
    ]) {
      await tester.pumpWidget(
        ProviderScope(
          key: ValueKey(best),
          overrides: [
            progressProvider.overrideWithValue(
              Progress(xp: 0, fire: Streak(best: best)),
            ),
          ],
          child: const MaterialApp(home: CampScene(child: SizedBox())),
        ),
      );
      expect(find.byKey(const ValueKey('sky')), findsOneWidget);
      for (final animal in Animal.values) {
        expect(
          find.byKey(ValueKey(animal)),
          animals.contains(animal) ? findsOneWidget : findsNothing,
          reason: '$animal with a best streak of $best',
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
