/// A single line of Quick Note text that can prefill the event editor.
class QuickNoteEventDraft {
  const QuickNoteEventDraft._({
    required this.title,
    required this.date,
    required this.startMinutes,
    required this.endMinutes,
  });

  final String title;
  final DateTime date;
  final int startMinutes;
  final int endMinutes;

  static final _datePrefix = RegExp(
    r'^(?:(?:thứ|thu)\s*([2-7])|(chủ\s+nhật|chu\s+nhat)|'
    r'(hôm\s+nay|hom\s+nay)|(ngày\s+mai|ngay\s+mai))(?=\s|:|$)\s*:?\s*',
    caseSensitive: false,
    unicode: true,
  );

  static const _clock = r'([0-9]{1,2})(?:\s*(?:h|:)\s*([0-9]{2})|\s*h)?';
  static final _timeRange = RegExp(
    r'\s+(?:(?:lúc|luc|từ|tu)\s+)?' +
        _clock +
        r'\s*(?:[-–—]|tới|toi|đến|den)\s*' +
        _clock +
        r'$',
    caseSensitive: false,
    unicode: true,
  );

  static QuickNoteEventDraft? parse(
    String text, {
    required DateTime today,
  }) {
    // Older entries in the same note should never be imported again by accident.
    final note = text.trim();
    final line = note.substring(note.lastIndexOf('\n') + 1).trim();
    final prefix = _datePrefix.firstMatch(line);
    final entry = line.substring(prefix?.end ?? 0);
    final range = _timeRange.firstMatch(entry);
    if (range == null) return null;

    final title = entry.substring(0, range.start).trim();
    final start = _minutes(range[1]!, range[2]);
    final end = _minutes(range[3]!, range[4]);
    if (title.isEmpty || start == null || end == null || end <= start) {
      return null;
    }

    final numberedDay = prefix?[1];
    final weekday = numberedDay != null
        ? int.parse(numberedDay) - 1
        : prefix?[2] != null
        ? DateTime.sunday
        : null;
    final offset = weekday != null
        ? (weekday - today.weekday) % 7
        : prefix?[4] != null
        ? 1
        : 0;
    return QuickNoteEventDraft._(
      title: title,
      date: DateTime(today.year, today.month, today.day + offset),
      startMinutes: start,
      endMinutes: end,
    );
  }

  static int? _minutes(String hours, String? minutes) {
    final hour = int.parse(hours);
    final minute = int.parse(minutes ?? '0');
    return hour < 24 && minute < 60 ? hour * 60 + minute : null;
  }
}
