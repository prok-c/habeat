import '../data/doc_store.dart';

/// The parts of the camper that have a color of their own.
enum Part {
  skin('D69C6C'),
  hair('2B2130'),
  clothes('FFAE3E'),
  suit('B07A48'),
  hat('5EAD42'),
  scarf('FF4E4E');

  const Part(this.usual);

  /// Its color, as `RRGGBB` hex, until the person picks another.
  final String usual;

  String get label => name[0].toUpperCase() + name.substring(1);

  /// The colors it usually has, for those where the palette isn't enough.
  List<String>? get natural => switch (this) {
    skin => const ['F9DCC0', 'EEC09A', 'D69C6C', 'B0713F', '83502F', '5B3825'],
    hair => const ['2B2130', '5A3524', 'A85A2A', 'E8B84E', '9A93A8', 'D86FA8'],
    _ => null,
  };
}

enum Hair {
  short,
  long,
  curly,
  bun;

  String get label => name[0].toUpperCase() + name.substring(1);
}

enum Suit {
  none('Off', 'B07A48'),
  bear('Bear', 'B07A48'),
  bunny('Bunny', 'F4EEE6'),
  fox('Fox', 'E8742C'),
  frog('Frog', '6CBF55'),
  cat('Cat', '8B93B8');

  const Suit(this.label, this.usual);

  final String label;

  /// The color it comes in.
  final String usual;
}

enum Hat {
  none('Off'),
  knitted('Knitted'),
  turban('Turban'),
  headscarf('Headscarf');

  const Hat(this.label);

  final String label;

  /// Worn in place of the hood of a suit, and not over it.
  bool get coversHead => this == turban || this == headscarf;
}

/// What the first quests bring. Everything else can be worn from the start.
enum Gift {
  scarf('scarf', 1),
  knittedHat('knitted hat', 3),
  lantern('lantern', 6);

  const Gift(this.label, this.quests);

  final String label;

  /// How many quests it takes.
  final int quests;

  String get wait => quests == 1
      ? 'Your first quest brings a $label.'
      : 'The $label comes at $quests quests.';
}

/// The little person at camp, who stands for the one using the app.
class Camper {
  const Camper({
    this.hair = Hair.short,
    this.suit = Suit.none,
    this.hat,
    this.scarf,
    this.hasLantern = false,
    this.colors = const {},
  });

  /// Reads it leniently, so that a newer app's choices don't break this one.
  factory Camper.fromFields(Fields fields) {
    final looks = fields['looks'] as Map? ?? const {};
    return Camper(
      hair: Hair.values.asNameMap()[looks['hair']] ?? Hair.short,
      suit: Suit.values.asNameMap()[looks['suit']] ?? Suit.none,
      hat: Hat.values.asNameMap()[looks['hat']],
      scarf: switch (looks['scarf']) {
        'on' => true,
        'off' => false,
        _ => null,
      },
      colors: {
        for (final part in Part.values)
          if (looks['${part.name}Color'] case final String hex
              when _hex.hasMatch(hex))
            part: hex,
      },
    );
  }

  static final _hex = RegExp(r'^[0-9A-Fa-f]{6}$');

  final Hair hair;
  final Suit suit;

  /// Null until the person chooses, which puts on what the quests bring.
  final Hat? hat;
  final bool? scarf;

  /// Carried after dark.
  final bool hasLantern;

  /// Those that were picked.
  final Map<Part, String> colors;

  String colorOf(Part part) => colors[part] ?? part.usual;

  /// Whether it has [part] on. It always has skin, hair and clothes.
  bool wears(Part part) => switch (part) {
    Part.suit => suit != Suit.none,
    Part.hat => (hat ?? Hat.none) != Hat.none,
    Part.scarf => scarf ?? false,
    _ => true,
  };

  /// Wearing only what [quests] have brought.
  Camper after(int quests) {
    final hasHat = quests >= Gift.knittedHat.quests;
    return Camper(
      hair: hair,
      suit: suit,
      hat: switch (hat) {
        null || Hat.knitted => hasHat ? Hat.knitted : Hat.none,
        final hat => hat,
      },
      scarf: quests >= Gift.scarf.quests && (scarf ?? true),
      hasLantern: quests >= Gift.lantern.quests,
      colors: colors,
    );
  }
}
