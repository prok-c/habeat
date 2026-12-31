import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:habeat/account/combine.dart';
import 'package:habeat/camp/camper_walk.dart';
import 'package:habeat/camp/scene/camp_ways.dart';
import 'package:habeat/camp/scene/scene_layer.dart';
import 'package:habeat/camp/scene/tall_scene.dart';
import 'package:habeat/camp/visitors/all_visitors.dart';
import 'package:habeat/data/doc_store.dart';
import 'package:habeat/me/camper.dart';
import 'package:habeat/me/camper_art.dart';
import 'package:habeat/me/camper_repository.dart';

void main() {
  group('what it wears', () {
    test('comes with the first quests, and is put on by itself', () {
      const camper = Camper();
      final fresh = camper.after(0);
      expect(
        (fresh.hat, fresh.scarf, fresh.hasLantern),
        (Hat.none, false, false),
      );
      expect(camper.after(1).scarf, isTrue);
      expect(camper.after(2).hat, Hat.none);
      expect(camper.after(3).hat, Hat.knitted);
      expect(camper.after(5).hasLantern, isFalse);
      expect(camper.after(6).hasLantern, isTrue);
    });

    test('stays as chosen, and a turban needs no quests', () {
      final off = const Camper(hat: Hat.none, scarf: false).after(100);
      expect((off.hat, off.scarf), (Hat.none, false));
      expect(const Camper(hat: Hat.turban).after(0).hat, Hat.turban);
      expect(const Camper(hat: Hat.headscarf).after(9).hat, Hat.headscarf);
      expect(const Camper(hat: Hat.knitted).after(0).hat, Hat.none);
    });

    test('is stored, and unknown choices are left out', () async {
      final store = MemoryDocStore();
      final camper = CamperRepository(store);
      await camper.setHair(Hair.curly);
      await camper.setSuit(Suit.fox);
      await camper.setHat(Hat.turban);
      await camper.setScarf(isOn: false);
      await camper.setColor(Part.hat, '123456');
      final read = await camper.watch().first;
      expect(
        (read.hair, read.suit, read.hat, read.scarf),
        (Hair.curly, Suit.fox, Hat.turban, false),
      );
      expect(read.colorOf(Part.hat), '123456');
      expect(read.colorOf(Part.suit), Suit.fox.usual);
      expect(read.colorOf(Part.skin), Part.skin.usual);

      final odd = Camper.fromFields({
        'looks': {'hair': 'mohawk', 'suit': 'dragon', 'skinColor': 'blue'},
      });
      expect((odd.hair, odd.suit), (Hair.short, Suit.none));
      expect(odd.colors, isEmpty);
    });

    test('is the one of the account after signing in, if it has one', () {
      const here = {
        'looks': {'hair': 'long'},
      };
      const there = {
        'looks': {'hair': 'bun'},
      };
      Map<String, Fields> combine(Map<String, Fields> cloud) => combineRecords(
        cloud: cloud,
        phone: {camperPath: here},
        today: DateTime(2027),
      );
      const other = {
        'profile/score': {'deletedDays': 1},
      };
      expect(combine({...other, camperPath: there}), isEmpty);
      expect(combine(other), {camperPath: here});
    });
  });

  test('every mix can be drawn from all sides', () {
    for (final hair in Hair.values) {
      for (final suit in Suit.values) {
        for (final hat in Hat.values) {
          final art = CamperArt(
            Camper(hair: hair, suit: suit, hat: hat, scarf: true),
          );
          for (final view in CamperView.values) {
            for (final drawing in [
              for (final pose in CamperPose.values)
                art.draw(view, pose: pose, withLantern: true),
              for (final step in [1, 2]) art.draw(view, step: step),
            ]) {
              expect(drawing.height, CamperArt.height);
              for (final row in drawing.rows) {
                expect(row, hasLength(CamperArt.width));
              }
              for (final letter in drawing.rows.join().split('').toSet()) {
                expect(
                  '.wTy'.contains(letter) || drawing.colors.containsKey(letter),
                  isTrue,
                  reason: letter,
                );
              }
            }
          }
          expect(art.draw(CamperView.front), same(art.draw(CamperView.front)));
        }
      }
    }
  });

  group('its walk', () {
    final tall = const ForestClearing().ways;

    test('every place can be reached, and is in the scene', () {
      for (final (ways, height) in [(tall, 216), (wideWays, sceneHeight)]) {
        for (final MapEntry(key: name, value: place) in ways.places.entries) {
          expect(place.x, inInclusiveRange(10, sceneWidth - 10));
          expect(place.y, inInclusiveRange(24, height));
          for (final next in place.next) {
            expect(ways.places[next]!.next, contains(name));
          }
          if (name != CampWays.door) {
            expect(ways.way(CampWays.door, name).last, name);
          }
          if (place.move == PlaceMove.greets) {
            expect(allVisitors.map((v) => v.name), contains(place.visitor));
          }
        }
      }
    });

    test('goes all over the camp by day, never jumping', () {
      final walk = CamperWalk(tall, random: Random(1));
      final seen = <(int, int)>{};
      var last = (walk.x, walk.y);
      for (var i = 0; i < 20000; i++) {
        walk.step(isNight: false);
        expect((walk.x - last.$1).abs(), lessThanOrEqualTo(2));
        expect((walk.y - last.$2).abs(), lessThanOrEqualTo(2));
        seen.add(last = (walk.x, walk.y));
      }
      for (final place in tall.places.values) {
        expect(seen, contains((place.x, place.y)));
      }
      expect(walk.isAsleep, isFalse);
    });

    test('goes to bed at night, and runs out when it is woken', () {
      final walk = CamperWalk(tall, random: Random(2));
      void steps(int count, {bool isNight = true}) {
        for (var i = 0; i < count; i++) {
          walk.step(isNight: isNight);
        }
      }

      steps(300, isNight: false);
      steps(400);
      expect(walk.isAsleep, isTrue);
      final door = tall.places[CampWays.door]!;
      expect((walk.x, walk.y), (door.x, door.y));

      walk.knock();
      expect(walk.isAsleep, isFalse);
      steps(20);
      final fire = tall.places[CampWays.fire]!;
      expect((walk.x, walk.y), (fire.x, fire.y));
      steps(200);
      expect(walk.isAsleep, isTrue);

      walk.cheer();
      expect(walk.isAsleep, isFalse);
      steps(400);
      expect(walk.isAsleep, isTrue);
      steps(1, isNight: false);
      expect(walk.isAsleep, isFalse);
    });

    test('stops for a tap, and goes on from there', () {
      final walk = CamperWalk(tall, random: Random(3));
      for (var i = 0; i < 60; i++) {
        walk.step(isNight: false);
      }
      final at = Offset(walk.x + 0.0, walk.y - 8.0);
      expect(walk.isHit(at), isTrue);
      expect(walk.isHit(at.translate(30, 0)), isFalse);
      walk.tap();
      final stopped = (walk.x, walk.y);
      for (var i = 0; i < 18; i++) {
        walk.step(isNight: false);
        expect((walk.x, walk.y), stopped);
      }
      for (var i = 0; i < 400; i++) {
        walk.step(isNight: false);
      }
      expect((walk.x, walk.y), isNot(stopped));
    });

    test('has somewhere to be in a scene without ways', () {
      final walk = CamperWalk(CampWays.atDoor(40, 129, roof: 98));
      for (var i = 0; i < 500; i++) {
        walk.step(isNight: i > 250);
      }
      expect(walk.isAsleep, isTrue);
      walk.knock();
      expect(walk.isAsleep, isFalse);
    });
  });
}
