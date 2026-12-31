import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/doc_store.dart';
import '../../data/providers.dart';
import '../../game/progress.dart';
import '../../game/progress_provider.dart';
import '../camp_look.dart';
import 'all_visitors.dart';
import 'visitor.dart';

/// Who is at camp, out of those who have [arrived], the latest one last. When more could stay than
/// fit, the latest to arrive do, so a new visitor always shows up.
List<Visitor> visitorsAtCamp(
  Iterable<String> arrived,
  Iterable<String> away, {
  int room = maxAtCamp,
}) {
  final here = [
    for (final name in arrived)
      if (!away.contains(name))
        allVisitors.firstWhere((visitor) => visitor.name == name),
  ];
  return here.skip(here.length > room ? here.length - room : 0).toList();
}

class VisitorChoice {
  const VisitorChoice(this._store);

  final DocStore _store;

  /// Names of the visitors that were sent away.
  Stream<Set<String>> watchAway() => _store
      .watch('profile')
      .map(
        (docs) => {
          for (final doc in docs)
            if (doc.id == 'camp')
              ...(doc.fields['away'] as List? ?? const []).cast<String>(),
        },
      );

  Future<void> setAway(Iterable<String> names) =>
      _store.merge('profile/camp', {'away': names.toList()});
}

final visitorChoiceProvider = Provider(
  (ref) => VisitorChoice(ref.watch(docStoreProvider)),
);

final _awayProvider = StreamProvider(
  (ref) => ref.watch(visitorChoiceProvider).watchAway(),
);

/// How many visitors the camp has room for.
final roomAtCampProvider = Provider<int>(
  (ref) => ref.watch(campLookProvider).terrain.tall == null
      ? maxAtCamp
      : allVisitors.length,
);

/// The visitors at camp, as they look there, the latest one last. Empty until the records are loaded.
final atCampProvider = Provider<List<Visitor>>((ref) {
  final progress = ref.watch(progressProvider);
  final away = ref.watch(_awayProvider).value;
  if (progress == null || away == null) return const [];
  final look = ref.watch(campLookProvider);
  return [
    for (final visitor in visitorsAtCamp(
      progress.arrivedVisitors,
      away,
      room: ref.watch(roomAtCampProvider),
    ))
      look.lookOf(visitor),
  ];
});

/// Sends [visitor] away or calls it back. Does nothing and gives back false when
/// the camp is full.
bool toggleAtCamp(WidgetRef ref, Progress progress, Visitor visitor) {
  final here = {for (final v in ref.read(atCampProvider)) v.name};
  if (!here.remove(visitor.name)) {
    if (here.length >= ref.read(roomAtCampProvider)) return false;
    here.add(visitor.name);
  }
  ref.read(visitorChoiceProvider).setAway([
    for (final name in progress.arrivedVisitors)
      if (!here.contains(name)) name,
  ]);
  return true;
}
