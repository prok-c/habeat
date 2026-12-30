import 'dart:math';
import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter/widgets.dart';

/// The letters used in drawings, one for each color.
const _colors = {
  'k': Color(0xFF1B1426),
  'r': Color(0xFFE8443A),
  'o': Color(0xFFFF8A2B),
  'y': Color(0xFFFFD35C),
  'w': Color(0xFFFFF1D6),
  'b': Color(0xFF6B4226),
  'B': Color(0xFF8F5A33),
  'f': Color(0xFFE8742C),
  'F': Color(0xFFB84F1D),
  't': Color(0xFFC9A26B),
  'T': Color(0xFF8A6A45),
  'c': Color(0xFFF1F7F4),
  'C': Color(0xFFCFE3EA),
  'p': Color(0xFFE9A0A8),
  'a': Color(0xFFF0A040),
  'A': Color(0xFFC46A24),
  'e': Color(0xFF7F9FD0),
  'E': Color(0xFF5675AB),
  'q': Color(0xFF89E0FF),
};

/// A picture written as text: one letter is one pixel.
class PixelArt {
  PixelArt(this.rows, {this.colors = const {}});

  final List<String> rows;

  /// Colors of its own, which go before the shared ones.
  final Map<String, Color> colors;

  int get width => rows.first.length;
  int get height => rows.length;

  late final Picture _picture = () {
    final recorder = PictureRecorder();
    final canvas = Canvas(recorder);
    final paint = Paint()..isAntiAlias = false;
    for (final (y, row) in rows.indexed) {
      for (var x = 0; x < row.length; x++) {
        final color = colors[row[x]] ?? _colors[row[x]];
        if (color == null) continue;
        // One rectangle for each run of the same color.
        final start = x;
        while (x + 1 < row.length && row[x + 1] == row[start]) {
          x++;
        }
        canvas.drawRect(
          Rect.fromLTRB(start + 0.0, y + 0.0, x + 1.0, y + 1.0),
          paint..color = color,
        );
      }
    }
    return recorder.endRecording();
  }();

  Future<Uint8List> toPng() async {
    final image = await _picture.toImage(width, height);
    final data = await image.toByteData(format: ImageByteFormat.png);
    image.dispose();
    return Uint8List.sublistView(data!);
  }

  void draw(Canvas canvas, int x, int y, {bool flipped = false}) {
    canvas
      ..save()
      ..translate(x + (flipped ? width + 0.0 : 0.0), y + 0.0)
      ..scale(flipped ? -1 : 1, 1)
      ..drawPicture(_picture)
      ..restore();
  }
}

/// A [PixelArt] as a square widget, like a sprite. One that isn't square stands
/// in the middle of the bottom.
class PixelPicture extends StatelessWidget {
  const PixelPicture(
    this.art, {
    super.key,
    required this.size,
    this.silhouette,
  });

  final PixelArt art;
  final double size;

  /// Fills the whole shape with one color.
  final Color? silhouette;

  @override
  Widget build(BuildContext context) {
    final picture = CustomPaint(
      size: Size.square(size),
      painter: _PicturePainter(art),
    );
    return switch (silhouette) {
      final color? => ColorFiltered(
        colorFilter: ColorFilter.mode(color, BlendMode.srcIn),
        child: picture,
      ),
      null => picture,
    };
  }
}

class _PicturePainter extends CustomPainter {
  const _PicturePainter(this.art);

  final PixelArt art;

  @override
  void paint(Canvas canvas, Size size) {
    final pixel = min(size.width / art.width, size.height / art.height);
    canvas
      ..translate(
        (size.width - art.width * pixel) / 2,
        size.height - art.height * pixel,
      )
      ..scale(pixel);
    art.draw(canvas, 0, 0);
  }

  @override
  bool shouldRepaint(_PicturePainter old) => art != old.art;
}
