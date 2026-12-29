import '../data/doc_store.dart';

const maxTitleLength = 40;
const maxNoteLength = 255;
const maxTags = 10;
const maxTagLength = 24;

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
  const DayEntry({this.color, this.note = '', this.tags = const []});

  DayEntry.fromDoc(Doc doc)
    : color = doc.fields['color'] as String?,
      note = doc.fields['note'] as String? ?? '',
      tags = (doc.fields['tags'] as List? ?? const []).cast<String>();

  static const empty = DayEntry();

  /// `RRGGBB`, or null when the day has no color.
  final String? color;
  final String note;
  final List<String> tags;

  bool get hasText => note.isNotEmpty || tags.isNotEmpty;
  bool get isEmpty => color == null && !hasText;
}
