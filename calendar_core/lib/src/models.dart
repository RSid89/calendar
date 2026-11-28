/// Data shared between the TV and the phone: events, notes and weather.
library;

DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);
int daysInMonth(int year, int month) => DateTime(year, month + 1, 0).day;

enum Repeat { none, weekly }

/// A time of day, stored as minutes after midnight.
class TimeOfDayMinutes {
  const TimeOfDayMinutes(this.minutes);
  const TimeOfDayMinutes.hm(int h, int m) : minutes = h * 60 + m;
  final int minutes;
  int get hour => minutes ~/ 60;
  int get minute => minutes % 60;

  /// "9am", "10:30am", "6:45pm".
  String format({bool suffix = true}) {
    final h12 = hour % 12 == 0 ? 12 : hour % 12;
    final mm = minute == 0 ? '' : ':${minute.toString().padLeft(2, '0')}';
    return '$h12$mm${suffix ? (hour < 12 ? 'am' : 'pm') : ''}';
  }
}

class CalendarEvent {
  const CalendarEvent({
    required this.id,
    required this.date,
    required this.title,
    this.start,
    this.end,
    this.repeat = Repeat.none,
  });

  final String id;
  final DateTime date; // first (or only) day, date only
  final String title;
  final TimeOfDayMinutes? start, end;
  final Repeat repeat;

  bool occursOn(DateTime day) {
    final d = dateOnly(day);
    if (d.isBefore(date)) return false;
    return switch (repeat) {
      Repeat.none => d == date,
      Repeat.weekly => d.weekday == date.weekday,
    };
  }

  /// Short text for a calendar square, e.g. "10:30–11:30am Swimming".
  String get label {
    final s = start, e = end;
    if (s == null) return title;
    if (e == null) return '${s.format()} $title';
    final sameHalf = (s.hour < 12) == (e.hour < 12);
    return '${s.format(suffix: !sameHalf)}–${e.format()} $title';
  }

  Map<String, Object?> toJson() => {
        'id': id,
        'date': '${date.year}-${date.month}-${date.day}',
        'title': title,
        'start': start?.minutes,
        'end': end?.minutes,
        'repeat': repeat.name,
      };

  factory CalendarEvent.fromJson(Map<String, Object?> j) {
    final p = (j['date'] as String).split('-').map(int.parse).toList();
    return CalendarEvent(
      id: j['id'] as String,
      date: DateTime(p[0], p[1], p[2]),
      title: j['title'] as String,
      start: j['start'] == null ? null : TimeOfDayMinutes(j['start'] as int),
      end: j['end'] == null ? null : TimeOfDayMinutes(j['end'] as int),
      repeat: Repeat.values.byName(j['repeat'] as String? ?? 'none'),
    );
  }
}

List<CalendarEvent> eventsOn(List<CalendarEvent> all, DateTime day) {
  final list = all.where((e) => e.occursOn(day)).toList()
    ..sort((a, b) => (a.start?.minutes ?? -1).compareTo(b.start?.minutes ?? -1));
  return list;
}

class NoteItem {
  const NoteItem({required this.id, required this.text, this.done = false});
  final String id;
  final String text;
  final bool done;

  NoteItem copyWith({bool? done}) =>
      NoteItem(id: id, text: text, done: done ?? this.done);

  Map<String, Object?> toJson() => {'id': id, 'text': text, 'done': done};
  factory NoteItem.fromJson(Map<String, Object?> j) => NoteItem(
      id: j['id'] as String, text: j['text'] as String, done: j['done'] == true);
}

/// Simplified weather conditions (from WMO weather codes).
enum Sky { clear, partlyCloudy, cloudy, fog, drizzle, rain, snow, thunder }

Sky skyFromWmo(int code) => switch (code) {
      0 => Sky.clear,
      1 || 2 => Sky.partlyCloudy,
      3 => Sky.cloudy,
      45 || 48 => Sky.fog,
      >= 51 && <= 57 => Sky.drizzle,
      >= 61 && <= 67 || >= 80 && <= 82 => Sky.rain,
      >= 71 && <= 77 || 85 || 86 => Sky.snow,
      >= 95 => Sky.thunder,
      _ => Sky.cloudy,
    };

class DayWeather {
  const DayWeather({required this.high, required this.low, required this.sky});
  final int high, low; // °C
  final Sky sky;
}

class CurrentWeather {
  const CurrentWeather({required this.temp, required this.sky});
  final int temp; // °C
  final Sky sky;
}
