import 'dart:ui';

import '../core/pixel_art.dart';
import '../core/theme.dart';
import 'camper.dart';
import 'camper_rows.dart';

enum CamperView { front, side, back }

enum CamperPose { standing, blinking, waving, sitting }

/// Draws a [Camper], keeping each drawing for the next time.
///
/// Letters: S skin, H hair, O clothes, P trousers, B boots, N suit, g hat,
/// r scarf, each with its shade in the other case. k eyes, p cheeks, C the
/// belly of a suit, T and y the lantern, w white.
class CamperArt {
  CamperArt(this.camper);

  /// Every drawing is this large. The feet are on its last row.
  static const width = 20;
  static const height = 24;

  final Camper camper;
  final _drawn = <Object, PixelArt>{};

  late final Map<String, Color> _colors = () {
    Color color(Part part) => hexColor(camper.colorOf(part));
    final (skin, suit) = (color(Part.skin), color(Part.suit));
    final hair = color(Part.hair);
    final isDeep = skin.computeLuminance() < 0.15;
    return {
      'S': skin,
      's': _shade(skin),
      'p': Color.lerp(skin, const Color(0xFFF0504C), isDeep ? 0.35 : 0.5)!,
      'k': _dark,
      'H': hair,
      'h': hair.computeLuminance() > 0.6
          ? Color.lerp(hair, const Color(0xFF8A5A32), 0.18)!
          : Color.lerp(hair, _white, 0.2)!,
      'O': color(Part.clothes),
      'o': _shade(color(Part.clothes)),
      'P': const Color(0xFF3D4C7A),
      'B': const Color(0xFF4A2E22),
      'N': suit,
      'n': _shade(suit),
      'C': Color.lerp(suit, const Color(0xFFFFF1D6), 0.72)!,
      'g': color(Part.hat),
      'G': _shade(color(Part.hat)),
      'r': color(Part.scarf),
      'R': _shade(color(Part.scarf)),
    };
  }();

  /// [step] is 0 standing, and 1 or 2 walking.
  PixelArt draw(
    CamperView view, {
    int step = 0,
    CamperPose pose = CamperPose.standing,
    bool withLantern = false,
  }) => _drawn[(view, step, pose, withLantern)] ??= _draw(
    view,
    step,
    pose,
    withLantern,
  );

  PixelArt _draw(CamperView view, int step, CamperPose pose, bool withLantern) {
    final grid = [for (var y = 0; y < height; y++) List.filled(width, '.')];
    final isSitting = pose == CamperPose.sitting;
    final down = 4 + (isSitting ? 2 : (step > 0 ? -1 : 0));

    void put(int x, int y, String letter, [int w = 1, int h = 1]) {
      for (var row = y; row < y + h; row++) {
        grid[row + down].fillRange(x + 3, x + 3 + w, letter);
      }
    }

    /// Rows from [from] up to [to] of a drawing that starts at row [top].
    void lay(List<String> rows, {int top = 0, int from = 0, int to = 20}) {
      for (final (i, row) in rows.indexed) {
        final y = top + i;
        if (y < from || y >= to) continue;
        for (var x = 0; x < row.length; x++) {
          if (row[x] != '.') put(x, y, row[x]);
        }
      }
    }

    List<String> seen(Views views) => switch (view) {
      CamperView.front => views.front,
      CamperView.side => views.side,
      CamperView.back => views.back,
    };

    final hat = camper.hat ?? Hat.none;
    final hasSuit = camper.suit != Suit.none;
    final hasHood = hasSuit && !hat.coversHead;
    final isSide = view == CamperView.side;
    final (cloth, boot) = hasSuit ? ('N', 'n') : ('P', 'B');
    final (ears, tail) = _suits[camper.suit] ?? (null, const <(int, int)>[]);

    if (isSide) {
      for (final (y, w) in tail) {
        put(2 - w, y, 'N', w + 1);
      }
    }
    if (isSitting) {
      if (isSide) {
        put(4, 17, cloth, 7);
        put(11, 16, boot, 2, 2);
      } else {
        put(3, 16, cloth, 8);
        put(3, 17, boot, 2);
        put(9, 17, boot, 2);
      }
    } else {
      final legs = hasSuit ? suitLegRows : legRows;
      lay((isSide ? legs.side : legs.front)[step], top: step > 0 ? 18 : 17);
      if (step > 0) {
        isSide
            ? put(4, 17, cloth, 4)
            : put(hasSuit ? 3 : 4, 17, cloth, hasSuit ? 8 : 6);
      }
    }

    final head = seen(hasHood ? suitRows : bodyRows);
    lay(pose == CamperPose.blinking ? _blink(head) : head, to: 12);
    lay(seen(hasSuit ? suitRows : bodyRows), from: 12);
    if (hasHood) {
      lay(seen(ears!));
    } else if (hat != Hat.headscarf) {
      lay(
        seen(_hair[camper.hair]!),
        from: switch (hat) {
          Hat.turban => view == CamperView.front ? 8 : 7,
          Hat.knitted => 5,
          _ => 0,
        },
      );
    }
    switch (hat) {
      case Hat.turban:
        lay(seen(turbanRows));
      case Hat.headscarf:
        lay(seen(headscarfRows));
      case _:
    }
    if (view == CamperView.back) {
      for (final (y, w) in tail) {
        put(7 - w, y, 'n', w * 2);
      }
    }
    if (hat == Hat.knitted) {
      if (hasHood) {
        put(5, 2, 'g', 4, 2);
        put(4, 4, 'w', 6);
      } else {
        put(4, 2, 'g', 6);
        put(3, 3, 'g', 8);
        put(2, 4, 'g', 8);
        put(10, 4, 'G', 2);
        put(2, 5, 'w', 10);
      }
      put(6, 1, 'w', 2);
    }
    if (camper.scarf ?? false) {
      put(3, 12, 'r', isSide ? 7 : 8);
      put(3, 13, 'R', isSide ? 7 : 8);
      if (isSide) {
        put(1, 12, 'r', 2, 2);
        put(0, 13, 'R', 1, 2);
      } else {
        put(view == CamperView.back ? 4 : 8, 14, 'r', 2, 3);
      }
    }
    if (pose == CamperPose.waving) {
      final sleeve = hasSuit ? 'N' : 'O';
      put(12, 13, sleeve, 1, 2);
      put(13, 11, sleeve, 1, 2);
      put(13, 9, hasSuit ? 'N' : 'S', 2, 2);
    }
    if (withLantern) {
      final x = isSide ? 9 : 12;
      put(x, 15, 'T', 3);
      put(x, 16, 'y', 3, 2);
      put(x + 1, 16, 'w');
    }
    return PixelArt([for (final row in grid) row.join()], colors: _colors);
  }
}

const _dark = Color(0xFF1B1426);
const _white = Color(0xFFFFFFFF);

/// Darker, or lighter for a color that is nearly black.
Color _shade(Color color) => color.computeLuminance() < 0.02
    ? Color.lerp(color, _white, 0.2)!
    : Color.lerp(color, _dark, 0.25)!;

/// Closes the eyes, leaving their lower half as a line.
List<String> _blink(List<String> rows) => [
  for (final (y, row) in rows.indexed)
    row.replaceAll(
      'k',
      y + 1 < rows.length && rows[y + 1].contains('k') ? 'S' : 's',
    ),
];

const _hair = {
  Hair.short: shortHair,
  Hair.long: longHair,
  Hair.curly: curlyHair,
  Hair.bun: bunHair,
};

/// The ears of each suit, and the rows of its tail with half their width.
const _suits = {
  Suit.bear: (bearEars, [(15, 1), (16, 1)]),
  Suit.bunny: (bunnyEars, [(15, 1), (16, 1)]),
  Suit.fox: (foxEars, [(13, 2), (14, 3), (15, 3)]),
  Suit.frog: (frogEars, <(int, int)>[]),
  Suit.cat: (catEars, [(12, 1), (13, 1), (14, 1), (15, 2)]),
};
