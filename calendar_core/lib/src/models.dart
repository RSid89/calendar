/// Data shared between the TV and the phone: events, notes and weather.
library;

DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

String _ymd(DateTime d) => '${d.year}-${d.month}-${d.day}';
DateTime? _parseYmd(Object? s) {
  if (s is! String || s.isEmpty) return null;
  final p = s.split('-').map(int.parse).toList();
  return DateTime(p[0], p[1], p[2]);
}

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
    this.endDate,
    this.repeatUntil,
    this.source,
  });

  /// Name of the subscribed calendar it came from (read-only); null for
  /// events added in the app.
  final String? source;

  final String id;
  final DateTime date; // first (or only) day, date only
  final String title;
  final TimeOfDayMinutes? start; // on the first day
  final TimeOfDayMinutes? end; // on the last day
  final Repeat repeat;

  /// Last day of a multi-day event (inclusive); null for a one-day event.
  final DateTime? endDate;

  /// Last day a repeating event can happen (inclusive); null = no end.
  final DateTime? repeatUntil;

  bool get isMultiDay => endDate != null && endDate!.isAfter(date);

  bool occursOn(DateTime day) {
    final d = dateOnly(day);
    if (d.isBefore(date)) return false;
    if (isMultiDay) return !d.isAfter(endDate!);
    if (repeatUntil != null && d.isAfter(repeatUntil!)) return false;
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

  /// Text at the start of a multi-day bar, e.g. "8:35am Winnipeg".
  String get barLabel => start == null ? title : '${start!.format()} $title';

  Map<String, Object?> toJson() => {
        'id': id,
        'date': _ymd(date),
        'title': title,
        'start': start?.minutes,
        'end': end?.minutes,
        'repeat': repeat.name,
        'endDate': endDate == null ? null : _ymd(endDate!),
        'repeatUntil': repeatUntil == null ? null : _ymd(repeatUntil!),
        if (source != null) 'source': source,
      };

  factory CalendarEvent.fromJson(Map<String, Object?> j) => CalendarEvent(
        id: j['id'] as String,
        date: _parseYmd(j['date'])!,
        title: j['title'] as String,
        start: j['start'] == null ? null : TimeOfDayMinutes(j['start'] as int),
        end: j['end'] == null ? null : TimeOfDayMinutes(j['end'] as int),
        repeat: Repeat.values.byName(j['repeat'] as String? ?? 'none'),
        endDate: _parseYmd(j['endDate']),
        repeatUntil: _parseYmd(j['repeatUntil']),
        source: j['source'] as String?,
      );
}

/// Everything on [day], multi-day events first, then by start time.
List<CalendarEvent> eventsOn(List<CalendarEvent> all, DateTime day) {
  int key(CalendarEvent e) => e.isMultiDay ? -2 : (e.start?.minutes ?? -1);
  return all.where((e) => e.occursOn(day)).toList()
    ..sort((a, b) => key(a).compareTo(key(b)));
}

/// One-day events on [day] (multi-day events are drawn as bars instead).
List<CalendarEvent> singleDayEventsOn(List<CalendarEvent> all, DateTime day) =>
    eventsOn(all, day).where((e) => !e.isMultiDay).toList();

class NoteItem {
  const NoteItem({required this.id, required this.text, this.done = false});
  final String id;
  final String text;
  final bool done;

  NoteItem copyWith({bool? done}) =>
      NoteItem(id: id, text: text, done: done ?? this.done);

  Map<String, Object?> toJson() => {'id': id, 'text': text, 'done': done};
  factory NoteItem.fromJson(Map<String, Object?> j) => NoteItem(
      id: j['id'] as String,
      text: j['text'] as String,
      done: j['done'] == true);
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
