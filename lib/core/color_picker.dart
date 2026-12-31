import 'package:material_ui/material_ui.dart';

import 'palette.dart';
import 'pixel.dart';
import 'theme.dart';

/// The palette and a field for any other color, as `RRGGBB` hex.
class ColorPicker extends StatefulWidget {
  const ColorPicker({
    super.key,
    required this.selected,
    required this.onPick,
    this.natural,
  });

  final String? selected;
  final ValueChanged<String> onPick;

  /// Colors shown above the palette, for what usually has one of these.
  final List<String>? natural;

  @override
  State<ColorPicker> createState() => _ColorPickerState();
}

class _ColorPickerState extends State<ColorPicker> {
  final _hex = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _hex.dispose();
    super.dispose();
  }

  void _submit(String text) {
    final hex = normalizeHex(text);
    setState(() => _error = hex == null ? 'Use six digits: 5EAD42' : null);
    if (hex != null) widget.onPick(hex);
  }

  Widget _row(String name, Iterable<String> colors) => Row(
    children: [
      SizedBox(width: 64, child: Text(name, style: quietStyle)),
      for (final hex in colors)
        Expanded(
          child: ColorDot(
            hex: hex,
            selected: hex == widget.selected,
            onTap: () => widget.onPick(hex),
          ),
        ),
    ],
  );

  @override
  Widget build(BuildContext context) => Column(
    children: [
      if (widget.natural case final colors?) _row('Natural', colors),
      for (final MapEntry(key: shade, value: colors) in palette.entries)
        _row(shade, colors.values),
      const SizedBox(height: 8),
      SizedBox(
        width: 200,
        child: TextField(
          controller: _hex,
          textAlign: TextAlign.center,
          onSubmitted: _submit,
          decoration: InputDecoration(
            isDense: true,
            hintText: 'Enter hex',
            errorText: _error,
          ),
        ),
      ),
    ],
  );
}

class ColorDot extends StatelessWidget {
  const ColorDot({
    super.key,
    required this.hex,
    required this.selected,
    required this.onTap,
  });

  final String hex;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: selected,
    label: colorName(hex),
    child: InkResponse(
      key: ValueKey('color-$hex'),
      radius: 24,
      onTap: onTap,
      child: SizedBox(
        height: 44,
        child: Center(
          child: Swatch(color: hexColor(hex), size: 32, selected: selected),
        ),
      ),
    ),
  );
}
