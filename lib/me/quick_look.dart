import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/color_picker.dart';
import '../core/palette.dart';
import '../sound/sound_effects.dart';
import 'camper.dart';
import 'camper_repository.dart';

/// The three choices that make it look like the person, for the guide.
class QuickLook extends ConsumerWidget {
  const QuickLook({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final camper = ref.watch(camperProvider);
    return Column(
      children: [
        for (final (part, colors) in [
          (Part.skin, Part.skin.natural!),
          (Part.hair, Part.hair.natural!),
          (Part.clothes, palette['Mellow']!.values),
        ])
          Row(
            children: [
              for (final hex in colors)
                Expanded(
                  child: ColorDot(
                    hex: hex,
                    selected: hex == camper?.colorOf(part),
                    onTap: () {
                      ref.read(soundsProvider).play(SoundEffect.tap);
                      ref.read(camperRepositoryProvider).setColor(part, hex);
                    },
                  ),
                ),
            ],
          ),
      ],
    );
  }
}
