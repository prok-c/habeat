import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/doc_store.dart';
import '../data/providers.dart';
import '../game/progress.dart';
import '../game/progress_provider.dart';
import 'camper.dart';
import 'camper_art.dart';

const camperPath = 'profile/me';

class CamperRepository {
  const CamperRepository(this._store);

  final DocStore _store;

  Stream<Camper> watch() => _store
      .watch('profile')
      .map(
        (docs) => Camper.fromFields({
          for (final doc in docs)
            if (doc.id == 'me') ...doc.fields,
        }),
      );

  Future<void> setHair(Hair hair) => _set({'hair': hair.name});

  /// The suit comes in its own color, which can then be changed.
  Future<void> setSuit(Suit suit) => _set({
    'suit': suit.name,
    if (suit != Suit.none) '${Part.suit.name}Color': suit.usual,
  });

  Future<void> setHat(Hat hat) => _set({'hat': hat.name});
  Future<void> setScarf({required bool isOn}) =>
      _set({'scarf': isOn ? 'on' : 'off'});

  Future<void> setColor(Part part, String hex) =>
      _set({'${part.name}Color': hex});

  Future<void> _set(Map<String, String> looks) =>
      _store.merge(camperPath, {'looks': looks});
}

final camperRepositoryProvider = Provider(
  (ref) => CamperRepository(ref.watch(docStoreProvider)),
);

final _chosenProvider = StreamProvider(
  (ref) => ref.watch(camperRepositoryProvider).watch(),
);

/// How many quests were ever done, for what they bring.
final questsDoneProvider = Provider<int?>(
  (ref) =>
      ref.watch(progressProvider.select((now) => now?.amountOf(Feat.quests))),
);

/// The camper as it is dressed now. Null until the records are loaded.
final camperProvider = Provider<Camper?>((ref) {
  final quests = ref.watch(questsDoneProvider);
  final chosen = ref.watch(_chosenProvider).value;
  return quests == null ? null : chosen?.after(quests);
});

/// Its drawings, shared by every screen that shows it.
final camperArtProvider = Provider<CamperArt?>((ref) {
  final camper = ref.watch(camperProvider);
  return camper == null ? null : CamperArt(camper);
});
