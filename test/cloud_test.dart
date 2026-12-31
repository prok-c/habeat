import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:habeat/account/account.dart';
import 'package:habeat/core/today.dart';
import 'package:habeat/data/doc_store.dart';
import 'package:habeat/data/firestore_doc_store.dart';
import 'package:habeat/data/providers.dart';

import 'fake_cloud.dart';

void main() {
  group('Firestore store', () {
    late FakeFirebaseFirestore db;
    late FirestoreDocStore store;
    setUp(() {
      db = FakeFirebaseFirestore();
      store = FirestoreDocStore(db, 'me');
    });

    test('merging keeps other fields, also inside maps', () async {
      await store.merge('routineDays/2027-01-04', {
        'done': {'gym': true},
      });
      await store.merge('routineDays/2027-01-04', {
        'done': {'frm': true},
      });
      final doc = (await store.watch('routineDays').first).single;
      expect(doc.id, '2027-01-04');
      expect(doc.fields, {
        'done': {'gym': true, 'frm': true},
      });
    });

    test('deleting a log deletes its days and nothing else', () async {
      await store.upload({
        'logs/a': {'title': 'a'},
        'logs/a/days/2027-01-04': {'color': '5EAD42'},
        'logs/b': {'title': 'b'},
        'logs/b/days/2027-01-04': {'color': '5EAD42'},
      });
      await store.delete('logs/a');
      await pumpEventQueue();
      expect(await store.watch('logs/a/days').first, isEmpty);
      expect((await store.watch('logs').first).map((doc) => doc.id), ['b']);
      expect(await store.watch('logs/b/days').first, hasLength(1));
    });

    test('more records than fit in one batch are all uploaded', () async {
      await store.upload({
        for (var i = 0; i < 950; i++) 'logs/$i': {'title': '$i'},
      });
      expect(await store.watch('logs').first, hasLength(950));
    });

    // One of each kind of record, as in firebase/rules.test.js.
    final everything = <String, Fields>{
      'logs/a': {'title': 'a'},
      'logs/a/days/2027-01-04': {'color': '5EAD42'},
      'activities/gym': {'name': 'Gym'},
      'routines/2027-01-04': {'days': <String, Object?>{}},
      'routineDays/2027-01-04': {
        'done': {'gym': true},
      },
      'tasks/passport': {'name': 'Renew passport'},
      'focusDays/2027-01-04': {'sessions': <String, Object?>{}},
      'profile/score': {'deletedDays': 2},
      'timer/current': {'startedAt': 1},
    };

    test('reads back every kind of record', () async {
      await store.upload(everything);
      expect(await store.readAll(), everything);
    });

    test("deletes one person's records and nobody else's", () async {
      final other = FirestoreDocStore(db, 'you');
      await store.upload(everything);
      await store.upload({
        for (var i = 0; i < 950; i++) 'logs/a/days/$i': {'color': '5EAD42'},
      });
      await other.upload(everything);
      await store.deleteAll();
      expect(await store.readAll(), isEmpty);
      expect(await store.watch('logs/a/days').first, isEmpty);
      expect(await other.readAll(), everything);
    });

    test('people have separate records', () async {
      await store.merge('logs/a', {'title': 'a'});
      expect(await FirestoreDocStore(db, 'you').watch('logs').first, isEmpty);
    });
  });

  group('deleting the account', () {
    late FakeCloud cloud;
    late ProviderContainer container;
    setUp(() async {
      cloud = FakeCloud()..account = FakeCloud.me;
      await cloud.storeOf(FakeCloud.me).merge('logs/a', {'title': 'Mine'});
      container = ProviderContainer(
        overrides: [
          cloudProvider.overrideWithValue(cloud),
          localStoreProvider.overrideWithValue(MemoryDocStore()),
        ],
      );
      addTearDown(container.dispose);
      container.read(accountProvider);
    });

    Future<Map<String, Fields>> inCloud() =>
        cloud.storeOf(FakeCloud.me).readAll();

    test('deletes the records and signs out', () async {
      final keeper = container.read(accountProvider.notifier);
      await keeper.deleteAccount();
      expect(container.read(accountProvider), isNull);
      expect(cloud.account, isNull);
      expect(await inCloud(), isEmpty);
    });

    test('backing out at the Google prompt deletes nothing', () async {
      cloud.confirms = false;
      final keeper = container.read(accountProvider.notifier);
      await expectLater(keeper.deleteAccount(), throwsA(isA<GoogleStopped>()));
      expect(container.read(accountProvider), FakeCloud.me);
      expect(await inCloud(), hasLength(1));
    });

    test('a failure keeps the person signed in, to try again', () async {
      cloud.offline = true;
      final keeper = container.read(accountProvider.notifier);
      await expectLater(keeper.deleteAccount(), throwsException);
      expect(container.read(accountProvider), FakeCloud.me);
      expect(await inCloud(), hasLength(1));
    });
  });

  group('signing in', () {
    late FakeCloud cloud;
    late MemoryDocStore local;
    late ProviderContainer container;
    setUp(() {
      cloud = FakeCloud();
      local = MemoryDocStore({
        'logs/a': {'title': 'On this phone'},
      });
      container = ProviderContainer(
        overrides: [
          cloudProvider.overrideWithValue(cloud),
          localStoreProvider.overrideWithValue(local),
          todayProvider.overrideWithValue(DateTime(2027, 1, 4)),
        ],
      );
      addTearDown(container.dispose);
    });

    test('moves the records on the phone to the account', () async {
      await cloud.storeOf(FakeCloud.me).merge('logs/b', {'title': 'Older'});
      expect(container.read(docStoreProvider), same(local));
      await container.read(accountProvider.notifier).signIn();
      expect(local.docs, isEmpty);
      final logs = await container.read(docStoreProvider).watch('logs').first;
      expect(logs.map((doc) => doc.id), unorderedEquals(['a', 'b']));

      await container.read(accountProvider.notifier).signOut();
      expect(container.read(docStoreProvider), same(local));
    });

    test('says what it found', () async {
      Fields plan(String id) => {
        'days': {
          '1': [id],
        },
      };
      await cloud.storeOf(FakeCloud.me).upload({
        'activities/gym': {'name': 'Gym'},
        'routines/2026-01-01': plan('gym'),
      });
      local.docs.addAll({
        'activities/new': {'name': 'gym'},
        'routines/2027-01-04': plan('new'),
      });
      final keeper = container.read(accountProvider.notifier);
      expect(await keeper.signIn(), (hadCamp: true, combinedRoutines: true));
      final activities = await container
          .read(docStoreProvider)
          .watch('activities')
          .first;
      expect(activities.map((doc) => doc.id), ['gym']);

      await keeper.signOut();
      expect(await keeper.signIn(), (hadCamp: true, combinedRoutines: false));
    });

    test('a failed upload leaves everything on the phone', () async {
      cloud.offline = true;
      await expectLater(
        container.read(accountProvider.notifier).signIn(),
        throwsException,
      );
      expect(container.read(accountProvider), isNull);
      expect(cloud.account, isNull);
      expect(local.docs.keys, ['logs/a']);
    });

    test('a move cut short finishes when the app opens again', () async {
      cloud.account = FakeCloud.me;
      final logs = container.read(docStoreProvider).watch('logs');
      await pumpEventQueue();
      expect(local.docs, isEmpty);
      expect((await logs.first).map((doc) => doc.id), ['a']);
    });

    test('a move that still fails keeps the records on the phone', () async {
      cloud
        ..account = FakeCloud.me
        ..offline = true;
      container.read(docStoreProvider);
      await pumpEventQueue();
      expect(local.docs.keys, ['logs/a']);
    });
  });
}
