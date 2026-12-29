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

  /// The log everybody has. It is only stored once a day in it is, so its id
  /// has to be the same on every phone.
  Log.mood(this.year) : id = 'mood-$year', title = 'Mood', position = 0;

  final String id;
  final String title;
  final int year;
  final int position;

  bool get isMood => title.trim().toLowerCase() == 'mood';
}

/// Adds this year's Mood log at the front, unless there already is one.
List<Log> withMood(List<Log> logs, int year) =>
    logs.any((log) => log.isMood && log.year == year)
    ? logs
    : [Log.mood(year), ...logs];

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
