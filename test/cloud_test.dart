import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:habeat/account/account.dart';
import 'package:habeat/data/doc_store.dart';
import 'package:habeat/data/firestore_doc_store.dart';
import 'package:habeat/data/providers.dart';

class _FakeCloud implements Cloud {
  final db = FakeFirebaseFirestore();
  var offline = false;

  static const me = Account(uid: 'me', email: 'me@example.com');

  @override
  Account? account;

  @override
  Future<Account?> signIn() async => account = me;

  @override
  Future<void> signOut() async => account = null;

  @override
  Future<bool> isSynced() async => true;

  @override
  FirestoreDocStore storeOf(Account account) =>
      FirestoreDocStore(db, account.uid);

  @override
  Future<void> upload(Account account, Map<String, Fields> docs) async {
    if (offline) throw Exception('No connection');
    await storeOf(account).upload(docs);
  }
}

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

    test('people have separate records', () async {
      await store.merge('logs/a', {'title': 'a'});
      expect(await FirestoreDocStore(db, 'you').watch('logs').first, isEmpty);
    });
  });

  group('signing in', () {
    late _FakeCloud cloud;
    late MemoryDocStore local;
    late ProviderContainer container;
    setUp(() {
      cloud = _FakeCloud();
      local = MemoryDocStore({
        'logs/a': {'title': 'On this phone'},
      });
      container = ProviderContainer(
        overrides: [
          cloudProvider.overrideWithValue(cloud),
          localStoreProvider.overrideWithValue(local),
        ],
      );
      addTearDown(container.dispose);
    });

    test('moves the records on the phone to the account', () async {
      await cloud.storeOf(_FakeCloud.me).merge('logs/b', {'title': 'Older'});
      expect(container.read(docStoreProvider), same(local));
      expect(await container.read(accountProvider.notifier).signIn(), isTrue);
      expect(local.docs, isEmpty);
      final logs = await container.read(docStoreProvider).watch('logs').first;
      expect(logs.map((doc) => doc.id), unorderedEquals(['a', 'b']));

      await container.read(accountProvider.notifier).signOut();
      expect(container.read(docStoreProvider), same(local));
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
  });
}
