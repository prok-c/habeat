import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/color_picker.dart';
import '../core/pixel.dart';
import '../core/theme.dart';
import '../profile/profile_button.dart';
import '../sound/sound_effects.dart';
import 'camper.dart';
import 'camper_art.dart';
import 'camper_picture.dart';
import 'camper_repository.dart';

/// The wardrobe: how the camper looks.
class MeScreen extends ConsumerStatefulWidget {
  const MeScreen({super.key});

  @override
  ConsumerState<MeScreen> createState() => _MeScreenState();
}

class _MeScreenState extends ConsumerState<MeScreen> {
  var _part = Part.skin;

  void _change(void Function(CamperRepository) change) {
    ref.read(soundsProvider).play(SoundEffect.tap);
    change(ref.read(camperRepositoryProvider));
  }

  @override
  Widget build(BuildContext context) {
    final camper = ref.watch(camperProvider);
    final quests = ref.watch(questsDoneProvider);
    if (camper == null || quests == null) {
      return const Center(child: CircularProgressIndicator());
    }
    final nextGift = Gift.values.where((gift) => quests < gift.quests);
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
      children: [
        const TabTitle('Me'),
        const SizedBox(height: 12),
        const _Stage(),
        const SizedBox(height: 12),
        if (nextGift.isNotEmpty) ...[
          Text(
            nextGift.first.wait,
            textAlign: TextAlign.center,
            style: quietStyle,
          ),
          const SizedBox(height: 12),
        ],
        _Choices([
          for (final part in Part.values)
            PickButton(
              part.label,
              selected: part == _part,
              onTap: () => setState(() => _part = part),
            ),
        ]),
        const SizedBox(height: 12),
        Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 12,
            children: [
              ..._choicesFor(camper, quests),
              if (camper.wears(_part)) _colors(camper),
            ],
          ),
        ),
      ],
    );
  }

  /// What there is to choose from, besides the color.
  List<Widget> _choicesFor(Camper camper, int quests) => switch (_part) {
    Part.skin || Part.clothes => const [],
    Part.hair => [
      _Choices(perRow: 2, [
        for (final hair in Hair.values)
          _pick(
            hair.label,
            selected: hair == camper.hair,
            change: (camper) => camper.setHair(hair),
          ),
      ]),
    ],
    Part.suit => [
      _Choices([
        for (final suit in Suit.values)
          _pick(
            suit.label,
            selected: suit == camper.suit,
            change: (camper) => camper.setSuit(suit),
          ),
      ]),
    ],
    Part.hat => [
      _Choices(perRow: 2, [
        for (final hat in Hat.values)
          if (hat != Hat.knitted || quests >= Gift.knittedHat.quests)
            _pick(
              hat.label,
              selected: hat == camper.hat,
              change: (camper) => camper.setHat(hat),
            ),
      ]),
      if (quests < Gift.knittedHat.quests)
        Text(Gift.knittedHat.wait, style: quietStyle),
    ],
    Part.scarf when quests < Gift.scarf.quests => [Text(Gift.scarf.wait)],
    Part.scarf => [
      _Choices(perRow: 2, [
        for (final isOn in const [false, true])
          _pick(
            isOn ? 'On' : 'Off',
            selected: isOn == camper.scarf,
            change: (camper) => camper.setScarf(isOn: isOn),
          ),
      ]),
    ],
  };

  Widget _pick(
    String label, {
    required bool selected,
    required void Function(CamperRepository) change,
  }) => PickButton(label, selected: selected, onTap: () => _change(change));

  Widget _colors(Camper camper) => ColorPicker(
    // Each part starts with an empty field.
    key: ValueKey(_part),
    selected: camper.colorOf(_part),
    natural: _part.natural,
    onPick: (hex) => _change((camper) => camper.setColor(_part, hex)),
  );
}

/// The camper on the grass, from all sides.
class _Stage extends StatelessWidget {
  const _Stage();

  @override
  Widget build(BuildContext context) => const DecoratedBox(
    decoration: ShapeDecoration(color: _grass, shape: PixelBorder()),
    child: Padding(
      padding: EdgeInsets.fromLTRB(12, 12, 12, 16),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            CamperPicture(size: 96, view: CamperView.back),
            CamperPicture(size: 144),
            CamperPicture(size: 96, view: CamperView.side),
          ],
        ),
      ),
    ),
  );
}

const _grass = Color(0xFF4C9244);

/// Buttons side by side, all as wide as each other.
class _Choices extends StatelessWidget {
  const _Choices(this.buttons, {this.perRow = 3});

  final List<Widget> buttons;
  final int perRow;

  @override
  Widget build(BuildContext context) => Column(
    spacing: 8,
    children: [
      for (var first = 0; first < buttons.length; first += perRow)
        Row(
          spacing: 8,
          children: [
            for (var i = first; i < first + perRow; i++)
              Expanded(
                child: i < buttons.length ? buttons[i] : const SizedBox(),
              ),
          ],
        ),
    ],
  );
}
