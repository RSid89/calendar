/// Reads iCalendar (.ics / webcal) feeds into calendar events.
///
/// Supports what family, school and sports calendars use: all-day, timed and
/// multi-day events, RRULE repeats (daily/weekly/monthly/yearly with
/// INTERVAL, COUNT, UNTIL, BYDAY, BYMONTHDAY), EXDATE and moved occurrences
/// (RECURRENCE-ID). Times in UTC are converted to local time; times with a
/// TZID are taken as local time (right for feeds in your own time zone).
library;

import 'models.dart';

class IcsEvent {
  IcsEvent({
    required this.uid,
    required this.summary,
    required this.start,
    required this.allDay,
    this.end,
    this.rrule,
    this.exdates = const [],
    this.recurrenceId,
    this.cancelled = false,
  });
  final String uid, summary;
  final DateTime start;
  final DateTime? end;
  final bool allDay;
  final String? rrule;
  final List<DateTime> exdates;
  final DateTime? recurrenceId;
  final bool cancelled;
}

/// "webcal://…" -> "https://…".
Uri feedUri(String url) {
  var u = url.trim();
  if (u.toLowerCase().startsWith('webcal://')) u = 'https://${u.substring(9)}';
  if (!u.contains('://')) u = 'https://$u';
  return Uri.parse(u);
}

class _Prop {
  _Prop(this.name, this.params, this.value);
  final String name;
  final Map<String, String> params;
  final String value;
}

_Prop? _parseLine(String line) {
  // NAME;PARAM=VAL;PARAM="V:AL":VALUE (colon inside quotes is not the split)
  var inQuote = false;
  var colon = -1;
  for (var i = 0; i < line.length; i++) {
    final c = line[i];
    if (c == '"') inQuote = !inQuote;
    if (c == ':' && !inQuote) {
      colon = i;
      break;
    }
  }
  if (colon < 0) return null;
  final head = line.substring(0, colon).split(';');
  final params = <String, String>{};
  for (final p in head.skip(1)) {
    final eq = p.indexOf('=');
    if (eq > 0)
      params[p.substring(0, eq).toUpperCase()] =
          p.substring(eq + 1).replaceAll('"', '');
  }
  return _Prop(head.first.toUpperCase(), params, line.substring(colon + 1));
}

String _unescape(String s) => s
    .replaceAll(r'\n', ' ')
    .replaceAll(r'\N', ' ')
    .replaceAll(r'\,', ',')
    .replaceAll(r'\;', ';')
    .replaceAll(r'\\', r'\')
    .trim();

/// Parses a DATE or DATE-TIME value. Returns (time, allDay).
(DateTime, bool)? _parseDate(String v, Map<String, String> params) {
  v = v.trim();
  final m = RegExp(r'^(\d{4})(\d{2})(\d{2})(?:T(\d{2})(\d{2})(\d{2})?(Z)?)?$')
      .firstMatch(v);
  if (m == null) return null;
  final y = int.parse(m[1]!), mo = int.parse(m[2]!), d = int.parse(m[3]!);
  if (m[4] == null || params['VALUE'] == 'DATE')
    return (DateTime(y, mo, d), true);
  final h = int.parse(m[4]!), mi = int.parse(m[5]!), s = int.parse(m[6] ?? '0');
  if (m[7] == 'Z') return (DateTime.utc(y, mo, d, h, mi, s).toLocal(), false);
  return (DateTime(y, mo, d, h, mi, s), false);
}

Duration? _parseDuration(String v) {
  final m = RegExp(
          r'^([+-])?P(?:(\d+)W)?(?:(\d+)D)?(?:T(?:(\d+)H)?(?:(\d+)M)?(?:(\d+)S)?)?$')
      .firstMatch(v.trim());
  if (m == null) return null;
  int n(int i) => int.tryParse(m[i] ?? '') ?? 0;
  final d = Duration(
      days: n(2) * 7 + n(3), hours: n(4), minutes: n(5), seconds: n(6));
  return m[1] == '-' ? -d : d;
}

List<IcsEvent> parseIcs(String text) {
  // Unfold continuation lines.
  final lines = <String>[];
  for (final raw
      in text.replaceAll('\r\n', '\n').replaceAll('\r', '\n').split('\n')) {
    if ((raw.startsWith(' ') || raw.startsWith('\t')) && lines.isNotEmpty) {
      lines[lines.length - 1] += raw.substring(1);
    } else if (raw.isNotEmpty) {
      lines.add(raw);
    }
  }
  final out = <IcsEvent>[];
  Map<String, _Prop>? cur;
  List<DateTime> exdates = [];
  var depth = 0; // nested components inside VEVENT (VALARM)
  for (final line in lines) {
    final upper = line.toUpperCase();
    if (upper == 'BEGIN:VEVENT') {
      cur = {};
      exdates = [];
      depth = 0;
      continue;
    }
    if (cur == null) continue;
    if (upper.startsWith('BEGIN:')) {
      depth++;
      continue;
    }
    if (upper.startsWith('END:') && upper != 'END:VEVENT') {
      depth--;
      continue;
    }
    if (upper == 'END:VEVENT') {
      final e = _toEvent(cur, exdates);
      if (e != null) out.add(e);
      cur = null;
      continue;
    }
    if (depth > 0) continue;
    final p = _parseLine(line);
    if (p == null) continue;
    if (p.name == 'EXDATE') {
      for (final v in p.value.split(',')) {
        final d = _parseDate(v, p.params);
        if (d != null) exdates.add(d.$1);
      }
    } else {
      cur[p.name] = p;
    }
  }
  return out;
}

IcsEvent? _toEvent(Map<String, _Prop> p, List<DateTime> exdates) {
  final ds = p['DTSTART'];
  if (ds == null) return null;
  final start = _parseDate(ds.value, ds.params);
  if (start == null) return null;
  DateTime? end;
  final de = p['DTEND'];
  if (de != null) {
    end = _parseDate(de.value, de.params)?.$1;
  } else if (p['DURATION'] != null) {
    final dur = _parseDuration(p['DURATION']!.value);
    if (dur != null) end = start.$1.add(dur);
  }
  final rid = p['RECURRENCE-ID'];
  return IcsEvent(
    uid: p['UID']?.value.trim() ?? '${ds.value}-${p['SUMMARY']?.value}',
    summary: _unescape(p['SUMMARY']?.value ?? '(No title)'),
    start: start.$1,
    allDay: start.$2,
    end: end,
    rrule: p['RRULE']?.value,
    exdates: exdates,
    recurrenceId: rid == null ? null : _parseDate(rid.value, rid.params)?.$1,
    cancelled: (p['STATUS']?.value.trim().toUpperCase() ?? '') == 'CANCELLED',
  );
}

const _days = {'MO': 1, 'TU': 2, 'WE': 3, 'TH': 4, 'FR': 5, 'SA': 6, 'SU': 7};

/// Start times of every occurrence of [e] that begins on or before [to].
List<DateTime> occurrences(IcsEvent e, DateTime to, {int limit = 2000}) {
  if (e.rrule == null) return [e.start];
  final r = <String, String>{};
  for (final part in e.rrule!.split(';')) {
    final eq = part.indexOf('=');
    if (eq > 0)
      r[part.substring(0, eq).toUpperCase()] =
          part.substring(eq + 1).toUpperCase();
  }
  final freq = r['FREQ'];
  final interval = int.tryParse(r['INTERVAL'] ?? '') ?? 1;
  final count = int.tryParse(r['COUNT'] ?? '');
  // UNTIL is taken as the end of that calendar day: feeds usually write it in
  // UTC, and times with a TZID are read as local time, so comparing exact
  // times could drop the last occurrence for viewers in other time zones.
  final untilRaw = r['UNTIL'];
  final untilDay = untilRaw == null || untilRaw.length < 8
      ? null
      : _parseDate(untilRaw.substring(0, 8), const {})?.$1;
  final until = untilDay == null
      ? null
      : DateTime(untilDay.year, untilDay.month, untilDay.day, 23, 59, 59);
  final byDay =
      (r['BYDAY'] ?? '').split(',').where((s) => s.isNotEmpty).toList();
  final byMonthDay = (r['BYMONTHDAY'] ?? '')
      .split(',')
      .map(int.tryParse)
      .whereType<int>()
      .toList();
  final s = e.start;
  DateTime at(int y, int m, int d) =>
      DateTime(y, m, d, s.hour, s.minute, s.second);

  final out = <DateTime>[];
  bool add(DateTime d) {
    // Returns false when generation should stop.
    if (d.isBefore(s)) return true;
    if (until != null && d.isAfter(until)) {
      return false;
    }
    if (d.isAfter(to)) return false;
    if (count != null && out.length >= count) return false;
    out.add(d);
    return out.length < limit;
  }

  switch (freq) {
    case 'DAILY':
      for (var i = 0;; i += interval) {
        if (!add(at(s.year, s.month, s.day + i))) break;
      }
    case 'WEEKLY':
      final days = byDay.isEmpty
          ? [s.weekday]
          : [
              for (final b in byDay)
                _days[b.substring(b.length - 2)] ?? s.weekday
            ]
        ..sort();
      final weekStart =
          DateTime(s.year, s.month, s.day - (s.weekday - 1)); // Monday
      outer:
      for (var w = 0;; w += interval) {
        for (final wd in days) {
          final d = DateTime(
              weekStart.year, weekStart.month, weekStart.day + w * 7 + wd - 1);
          if (!add(at(d.year, d.month, d.day))) break outer;
        }
      }
    case 'MONTHLY':
      outer:
      for (var m = 0;; m += interval) {
        final first = DateTime(s.year, s.month + m, 1);
        final dim = daysInMonth(first.year, first.month);
        final dates = <int>[];
        if (byDay.isNotEmpty) {
          for (final b in byDay) {
            final wd = _days[b.substring(b.length - 2)];
            final n = int.tryParse(b.substring(0, b.length - 2)) ?? 0;
            if (wd == null) continue;
            final matches = [
              for (var d = 1; d <= dim; d++)
                if (DateTime(first.year, first.month, d).weekday == wd) d
            ];
            if (n == 0) {
              dates.addAll(matches);
            } else if (n > 0 && n <= matches.length) {
              dates.add(matches[n - 1]);
            } else if (n < 0 && -n <= matches.length) {
              dates.add(matches[matches.length + n]);
            }
          }
        } else {
          for (final md in byMonthDay.isEmpty ? [s.day] : byMonthDay) {
            final d = md < 0 ? dim + md + 1 : md;
            if (d >= 1 && d <= dim) dates.add(d);
          }
        }
        dates.sort();
        for (final d in dates) {
          if (!add(at(first.year, first.month, d))) break outer;
        }
        if (first.isAfter(to)) break;
      }
    case 'YEARLY':
      for (var y = 0;; y += interval) {
        final yr = s.year + y;
        if (s.day > daysInMonth(yr, s.month)) {
          if (DateTime(yr, s.month).isAfter(to)) break;
          continue; // Feb 29 in a non-leap year
        }
        if (!add(at(yr, s.month, s.day))) break;
      }
    default:
      return [e.start];
  }
  return out;
}

/// Turns a parsed feed into calendar events between [from] and [to].
List<CalendarEvent> icsToEvents(List<IcsEvent> events,
    {required String idPrefix,
    required String source,
    required DateTime from,
    required DateTime to}) {
  // Moved or cancelled single occurrences replace the generated ones.
  final overrides = <String, Set<DateTime>>{};
  for (final e in events) {
    if (e.recurrenceId != null)
      overrides.putIfAbsent(e.uid, () => {}).add(e.recurrenceId!);
  }
  final out = <CalendarEvent>[];
  for (final e in events) {
    if (e.cancelled) continue;
    final length = e.end == null ? Duration.zero : e.end!.difference(e.start);
    final skip = {
      ...e.exdates,
      if (e.recurrenceId == null) ...?overrides[e.uid]
    };
    for (final occ in e.recurrenceId != null ? [e.start] : occurrences(e, to)) {
      if (skip.any((x) =>
          x.isAtSameMomentAs(occ) ||
          (e.allDay && dateOnly(x) == dateOnly(occ)))) continue;
      final end = occ.add(length);
      if (end.isBefore(from) && occ.isBefore(from)) continue;
      final startDay = dateOnly(occ);
      // All-day ends are exclusive (an event on the 5th ends on the 6th).
      var lastDay = e.allDay
          ? dateOnly(end).subtract(const Duration(days: 1))
          : dateOnly(end);
      if (!e.allDay && end.hour == 0 && end.minute == 0 && end.isAfter(occ)) {
        lastDay = lastDay.subtract(const Duration(days: 1));
      }
      final multi = lastDay.isAfter(startDay);
      TimeOfDayMinutes? t(DateTime d) =>
          e.allDay ? null : TimeOfDayMinutes.hm(d.hour, d.minute);
      out.add(CalendarEvent(
        id: '$idPrefix${e.uid}:${occ.year}${occ.month}${occ.day}${occ.hour}${occ.minute}',
        date: startDay,
        endDate: multi ? lastDay : null,
        title: e.summary,
        start: t(occ),
        end: e.allDay || length == Duration.zero ? null : t(end),
        source: source,
      ));
    }
  }
  return out;
}
