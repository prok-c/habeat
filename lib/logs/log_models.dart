import '../data/doc_store.dart';

const maxTitleLength = 40;
const maxNoteLength = 255;
const maxScore = 10;

class Log {
  const Log({
    required this.id,
    required this.title,
    required this.year,
    required this.position,
  });

  Log.fromDoc(Doc doc)
    : id = doc.id,
      title = doc.fields['title'] as String? ?? '',
      year = doc.fields['year'] as int? ?? 0,
      position = doc.fields['position'] as int? ?? 0;

  final String id;
  final String title;
  final int year;
  final int position;
}

class DayEntry {
  const DayEntry({this.color, this.score, this.note = ''});

  DayEntry.fromDoc(Doc doc)
    : color = doc.fields['color'] as String?,
      score = doc.fields['score'] as int?,
      note = doc.fields['note'] as String? ?? '';

  static const empty = DayEntry();

  /// `RRGGBB`, or null when the day has no color.
  final String? color;

  /// From 1 to [maxScore], or null when the day has none.
  final int? score;
  final String note;

  bool get isEmpty => color == null && score == null && note.isEmpty;
}
