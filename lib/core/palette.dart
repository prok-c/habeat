/// The color picker from the Figma design, as `RRGGBB` hex.
const palette = {
  'Bright': {
    'red': 'F60D0D',
    'yellow': 'FFE100',
    'orange': 'FF9500',
    'green': '44FF00',
    'blue': '000BFF',
    'white': 'FFFFFF',
  },
  'Mellow': {
    'red': 'FF4E4E',
    'yellow': 'FFE837',
    'orange': 'FFAE3E',
    'green': '5EAD42',
    'blue': '00BBFF',
    'gray': '8B8B8B',
  },
  'Quiet': {
    'red': 'FFAAAA',
    'yellow': 'FFF082',
    'orange': 'FFC779',
    'green': 'AAFF8B',
    'blue': '89E0FF',
    'black': '000000',
  },
};

/// Turns typed text such as `#5ead42` into `5EAD42`, or null if it isn't a
/// six-digit hex color.
String? normalizeHex(String input) {
  final hex = input.trim().replaceFirst('#', '').toUpperCase();
  return RegExp(r'^[0-9A-F]{6}$').hasMatch(hex) ? hex : null;
}

/// A name for screen readers, such as "mellow green".
String colorName(String hex) {
  for (final MapEntry(key: shade, value: colors) in palette.entries) {
    for (final MapEntry(key: name, value: value) in colors.entries) {
      if (value == hex) return '${shade.toLowerCase()} $name';
    }
  }
  return 'color $hex';
}
