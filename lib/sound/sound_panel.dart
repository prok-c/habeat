import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/pixel.dart';
import '../core/theme.dart';
import 'sound_effects.dart';
import 'sound_settings.dart';

/// Turns sounds and music on and off, and sets how loud they are.
class SoundPanel extends ConsumerWidget {
  const SoundPanel({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(soundSettingsProvider);
    final notifier = ref.watch(soundSettingsProvider.notifier);
    void sample() => ref.read(soundsProvider).play(SoundEffect.tick);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionTitle('Sound'),
        Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _LevelControl(
                'Sound effects',
                level: settings.effects,
                onChanged: notifier.setEffects,
                onSettled: sample,
              ),
              const SizedBox(height: 8),
              _LevelControl(
                'Music',
                level: settings.music,
                onChanged: notifier.setMusic,
              ),
              const SizedBox(height: 8),
              const Text(
                "The timer's alerts follow your phone's notification volume.",
                style: quietStyle,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _LevelControl extends StatelessWidget {
  const _LevelControl(
    this.label, {
    required this.level,
    required this.onChanged,
    this.onSettled,
  });

  final String label;
  final SoundLevel level;
  final ValueChanged<SoundLevel> onChanged;

  /// Called once a choice is made, to let the person hear it.
  final VoidCallback? onSettled;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      MergeSemantics(
        child: Row(
          children: [
            Expanded(child: Text(label)),
            Switch(
              value: level.isOn,
              onChanged: (isOn) {
                onChanged(level.copyWith(isOn: isOn));
                onSettled?.call();
              },
            ),
          ],
        ),
      ),
      if (level.isOn)
        Slider(
          value: level.volume.toDouble(),
          max: SoundLevel.maxVolume.toDouble(),
          divisions: SoundLevel.maxVolume,
          label: '${level.volume}',
          semanticFormatterCallback: (volume) =>
              '$label volume ${volume.round()}',
          onChanged: (volume) =>
              onChanged(level.copyWith(volume: volume.round())),
          onChangeEnd: (_) => onSettled?.call(),
        ),
    ],
  );
}
