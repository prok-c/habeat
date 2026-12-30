import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/pixel.dart';
import '../core/theme.dart';
import 'sound_effects.dart';
import 'sound_settings.dart';

/// Turns sounds on and off, and sets how loud they are.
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
              const Text('Background'),
              const SizedBox(height: 4),
              const BackgroundPicker(),
              if (settings.background != Background.off)
                _VolumeSlider(
                  'Background',
                  volume: settings.backgroundVolume,
                  onChanged: notifier.setBackgroundVolume,
                ),
              const SizedBox(height: 8),
              const Text(
                'The browns are steady noise, from deep to bright. Background '
                'sound plays while Habeat is open, and with the screen off '
                'while you focus. Breaks are quiet.',
                style: quietStyle,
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

/// Chooses what plays in the background. Also on the Pomodoro tab.
class BackgroundPicker extends ConsumerWidget {
  const BackgroundPicker({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final chosen = ref.watch(soundSettingsProvider.select((s) => s.background));
    return Wrap(
      spacing: 8,
      children: [
        for (final background in Background.values)
          ChoiceChip(
            label: Text(background.label),
            selected: background == chosen,
            onSelected: (_) => ref
                .read(soundSettingsProvider.notifier)
                .setBackground(background),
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
        _VolumeSlider(
          label,
          volume: level.volume,
          onChanged: (volume) => onChanged(level.copyWith(volume: volume)),
          onSettled: onSettled,
        ),
    ],
  );
}

class _VolumeSlider extends StatelessWidget {
  const _VolumeSlider(
    this.label, {
    required this.volume,
    required this.onChanged,
    this.onSettled,
  });

  final String label;
  final int volume;
  final ValueChanged<int> onChanged;

  /// Called once a choice is made.
  final VoidCallback? onSettled;

  @override
  Widget build(BuildContext context) => Slider(
    value: volume.toDouble(),
    max: SoundLevel.maxVolume.toDouble(),
    divisions: SoundLevel.maxVolume,
    label: '$volume',
    semanticFormatterCallback: (volume) => '$label volume ${volume.round()}',
    onChanged: (volume) => onChanged(volume.round()),
    onChangeEnd: (_) => onSettled?.call(),
  );
}
