import 'dart:ui';

/// The moving parts of the campsite, drawn as text: one letter is one pixel.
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
};

class PixelArt {
  PixelArt(this.rows);

  final List<String> rows;

  int get width => rows.first.length;

  late final Picture _picture = () {
    final recorder = PictureRecorder();
    final canvas = Canvas(recorder);
    final paint = Paint()..isAntiAlias = false;
    for (final (y, row) in rows.indexed) {
      for (var x = 0; x < row.length; x++) {
        final color = _colors[row[x]];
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

  void draw(Canvas canvas, int x, int y, {bool flipped = false}) {
    canvas
      ..save()
      ..translate(x + (flipped ? width + 0.0 : 0.0), y + 0.0)
      ..scale(flipped ? -1 : 1, 1)
      ..drawPicture(_picture)
      ..restore();
  }
}

final fireFrames = [
  for (final flame in const [
    [
      '......r.........',
      '......rr........',
      '.....rrr..r.....',
      '.....roor.rr....',
      '....rroorrrr....',
      '....roooorrr....',
      '...rrooyoorr....',
      '...rooyyyoorr...',
      '...rooyyyyoor...',
      '...rooywwyoor...',
      '....rooywyor....',
    ],
    [
      '................',
      '.......r........',
      '......rr........',
      '.....rrrr.r.....',
      '.....roorrrr....',
      '....rrooorrr....',
      '....roooyorr....',
      '...rrooyyoorr...',
      '...rooyyyyoor...',
      '...rooywwyoor...',
      '....rooywyor....',
    ],
    [
      '.........r......',
      '........rr......',
      '.....r..rrr.....',
      '....rr.roor.....',
      '....rrrroorr....',
      '....rrroooor....',
      '....rrooyoorr...',
      '...rrooyyyoor...',
      '...rooyyyyoor...',
      '...rooywwyoor...',
      '....royywoor....',
    ],
    [
      '................',
      '........r.......',
      '........rr......',
      '.....r.rrrr.....',
      '....rrrroor.....',
      '....rrrooorr....',
      '....rroyooor....',
      '...rrooyyoorr...',
      '...rooyyyyoor...',
      '...rooywwyoor...',
      '....royywoor....',
    ],
  ])
    PixelArt([
      ...flame,
      '..bb.rooyor.bb..',
      '..BBbb.oo.bbBB..',
      '....bBBbbBBb....',
      '..bbBB.bb.BBbb..',
      '..bb........bb..',
    ]),
];

const _fox = [
  '......f......f..',
  '......ff....ff..',
  '......fkf..fkf..',
  '......ffffffff..',
  '.....fffffffff..',
  '.....ffkffffkf..',
  '.....fwwffffww..',
  '......fwwkwww...',
  'ff....ffwwww....',
  'fff.ffffffff....',
  'ffffffffffww....',
  'fFFfffffffww....',
  '.wwFffffffww....',
  '..wwffffffff....',
  '.....kkff.kk....',
  '................',
];

final foxSitting = PixelArt(_fox);
final foxBlinking = PixelArt([..._fox]..[5] = '.....ffFffffFf..');
final foxWagging = PixelArt([
  ..._fox.take(7),
  'ff....fwwkwww...',
  'fff...ffwwww....',
  'ffffffffffff....',
  'wwffffffffww....',
  '.wwFffffffww....',
  '....ffffffww....',
  '....ffffffff....',
  ..._fox.skip(14),
]);

/// Running to the right.
final foxRunning = [
  PixelArt(const [
    '................f..f..',
    '................ffff..',
    'fff.............fkfff.',
    'wffff...ffffffffffffwk',
    'wwfffffffffffffffwww..',
    '..ffffffffffffffff....',
    '......fffffffffff.....',
    '......fwwwwwwwff......',
    '.....ff.......fff.....',
    '...ff...........ff....',
    '..kk.............kk...',
    '......................',
  ]),
  PixelArt(const [
    '................f..f..',
    '................ffff..',
    '................fkfff.',
    '.ffff...ffffffffffffwk',
    'wffffffffffffffffwww..',
    'wwffffffffffffffff....',
    '......fffffffffff.....',
    '......fwwwwwwwff......',
    '.......fff..fff.......',
    '........fff.ff........',
    '........kk.kk.........',
    '......................',
  ]),
];

/// Pops up over the fox when it is startled.
final surprise = PixelArt(const ['yy', 'yy', 'yy', '..', 'yy']);

const _owl = [
  '................',
  '...b......b.....',
  '...bb....bb.....',
  '...bBBBBBBb.....',
  '..bBwwBBwwBb....',
  '..bwyywwyywb....',
  '..bwykwwykwb....',
  '..bBwwoowwBb....',
  '..bBBBooBBBb....',
  '..bBtBtBtBBb....',
  '..bbBtBtBtbb....',
  '..bbtBtBtBbb....',
  '...bbBtBtbb.....',
  '....bbbbbb......',
  '.....o..o.......',
  '................',
];

final owlAwake = PixelArt(_owl);
final owlAsleep = PixelArt([
  ..._owl.take(5),
  '..bBBBBBBBBb....',
  '..bBkkBBkkBb....',
  ..._owl.skip(7),
]);

/// Its wings up, then down.
final owlFlying = [
  PixelArt(const [
    '........................',
    'bb......b......b......bb',
    'bBb.....bb....bb.....bBb',
    'bBBb....bBBBBBBb....bBBb',
    'bBBBb..bBwwBBwwBb..bBBBb',
    '.bBBBb.bwyywwyywb.bBBBb.',
    '.bBtBBbbwykwwykwbbBBtBb.',
    '..bBtBBbBwwoowwBbBBtBb..',
    '...bBBBbBBBooBBBbBBBb...',
    '.....bbbBtBtBtBBbbb.....',
    '.......bbBtBtBtbb.......',
    '.......bbtBtBtBbb.......',
    '........bbBtBtbb........',
    '.........bbbbbb.........',
    '..........o..o..........',
    '........................',
  ]),
  PixelArt(const [
    '........................',
    '........b......b........',
    '........bb....bb........',
    '........bBBBBBBb........',
    '.....bbbBwwBBwwBbbb.....',
    '...bbBBbwyywwyywbBBbb...',
    '..bBBBBbwykwwykwbBBBBb..',
    '.bBBtBBbBwwoowwBbBBtBBb.',
    '.bBtBBbbBBBooBBBbbBBtBb.',
    'bBBBb..bBtBtBtBBb..bBBBb',
    'bBBb...bbBtBtBtbb...bBBb',
    'bBb....bbtBtBtBbb....bBb',
    'bb......bbBtBtbb......bb',
    '.........bbbbbb.........',
    '..........o..o..........',
    '........................',
  ]),
];

const _stag = [
  '.T..T....T..T...',
  '.TT.T....T.TT...',
  '..TTT....TTT....',
  '....TT..TT......',
  '.....BBBB.......',
  '...BBBBBBBB.....',
  '....BkBBkB......',
  '....BBBBBB......',
  '.....BttB.......',
  '.....BkkB.......',
  '.....BBBB.......',
  '....BBBBBBBB....',
  '....BwwBBBBBB...',
  '....BwwBBBBBw...',
  '....B.B...B.B...',
  '....b.b...b.b...',
];

final stagStanding = PixelArt(_stag);
final stagBlinking = PixelArt([..._stag]..[6] = '....BbBBbB......');

/// Flicks an ear.
final stagListening = PixelArt([
  ..._stag.take(4),
  '...B.BBBB.......',
  '....BBBBBBB.....',
  ..._stag.skip(6),
]);

/// Leaping to the left, its legs together and then stretched.
final stagLeaping = [
  PixelArt([
    ..._stag.take(13),
    '....BBBBBBBBw...',
    '.....BB.BB......',
    '......b.b.......',
  ]),
  PixelArt([
    ..._stag.take(13),
    '....BBBBBBBBw...',
    '..BB......BB....',
    '.b..........b...',
  ]),
];

/// The birds that cross a daytime sky.
final birdFlying = [
  PixelArt(const ['k...k', '.k.k.', '..k..']),
  PixelArt(const ['.....', '.kkk.', 'k...k']),
];

final clouds = [
  PixelArt(const [
    '......cccc..........',
    '...cccccccccc.......',
    '.cccccccccccccccc...',
    'cccccccccccccccccccc',
    '..CCCCCCCCCCCCCCC...',
  ]),
  PixelArt(const [
    '....ccccc.....',
    '.cccccccccccc.',
    'cccccccccccccc',
    '..CCCCCCCCC...',
  ]),
];
