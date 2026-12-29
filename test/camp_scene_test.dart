import 'package:flutter_test/flutter_test.dart';
import 'package:habeat/camp/camp_art.dart';
import 'package:habeat/camp/camp_scene.dart';
import 'package:habeat/camp/camp_time.dart';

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
      ...clouds,
    ]) {
      expect(art.rows.map((row) => row.length).toSet(), {art.width});
    }
  });

  test('a tapped fox jumps, runs off, stays away and comes back', () {
    final poses = [
      for (var step = 0; step <= FoxPose.outing; step++) FoxPose.at(100, step),
    ];
    expect(poses.first.isStartled, isTrue);
    final gone = poses.indexWhere((pose) => pose.art == null);
    final back = poses.lastIndexWhere((pose) => pose.art == null);
    // It is past the right edge by the time it disappears, and never jumps.
    expect(poses[gone - 1].x, greaterThan(120));
    expect(back - gone, greaterThan(8));
    expect(poses[back + 1].x, greaterThan(120));
    expect(poses[back + 1].flipped, isTrue);
    for (var i = 1; i < poses.length; i++) {
      if (poses[i].art == null || poses[i - 1].art == null) continue;
      expect((poses[i].x - poses[i - 1].x).abs(), lessThanOrEqualTo(5));
    }
    expect(poses.last.x, FoxPose.home);
    expect(poses.last.isStartled, isFalse);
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
