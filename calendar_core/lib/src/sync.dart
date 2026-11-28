/// The data the TV keeps, and the changes ("ops") phones send to it.
///
/// Wire protocol (HTTP + JSON on port [calendarPort], found over mDNS as
/// [calendarServiceType]); any phone platform can implement it:
///   GET  /info                      -> {app, name, protocol}
///   POST /pair/start                -> TV shows a 4-digit code
///   POST /pair/finish {code,device} -> {token}
///   GET  /data          (Bearer)    -> CalendarData JSON
///   POST /ops {ops:[…]} (Bearer)    -> CalendarData JSON after applying
library;

import 'models.dart';

const calendarPort = 8787;
const calendarServiceType = '_calendarapp._tcp';
const calendarProtocol = 1;

class CalendarData {
  CalendarData({
    List<CalendarEvent>? events,
    List<NoteItem>? notes,
    this.place = '',
    this.placeResolved = '',
    this.latitude,
    this.longitude,
    this.keepAwake = true,
  })  : events = events ?? [],
        notes = notes ?? [];

  final List<CalendarEvent> events;
  final List<NoteItem> notes;
  String place; // what the user typed, e.g. "Guelph, ON"
  String placeResolved; // what the TV found, e.g. "Guelph, Ontario, Canada"
  double? latitude, longitude;

  /// true: the calendar stays on screen. false: the Streamer's screensaver
  /// (Ambient mode) may come on over it after the Streamer's idle time.
  bool keepAwake;

  Map<String, Object?> toJson() => {
        'events': [for (final e in events) e.toJson()],
        'notes': [for (final n in notes) n.toJson()],
        'place': place,
        'placeResolved': placeResolved,
        'latitude': latitude,
        'longitude': longitude,
        'keepAwake': keepAwake,
      };

  factory CalendarData.fromJson(Map<String, Object?> j) => CalendarData(
        events: [
          for (final e in (j['events'] as List? ?? const []))
            CalendarEvent.fromJson((e as Map).cast())
        ],
        notes: [
          for (final n in (j['notes'] as List? ?? const []))
            NoteItem.fromJson((n as Map).cast())
        ],
        place: j['place'] as String? ?? '',
        placeResolved: j['placeResolved'] as String? ?? '',
        latitude: (j['latitude'] as num?)?.toDouble(),
        longitude: (j['longitude'] as num?)?.toDouble(),
        keepAwake: j['keepAwake'] as bool? ?? true,
      );
}

/// Builders for the changes a phone can make.
abstract final class Ops {
  static Map<String, Object?> addEvent(CalendarEvent e) =>
      {'op': 'addEvent', 'event': e.toJson()};
  static Map<String, Object?> deleteEvent(String id) =>
      {'op': 'deleteEvent', 'id': id};
  static Map<String, Object?> addNote(NoteItem n) =>
      {'op': 'addNote', 'note': n.toJson()};
  static Map<String, Object?> setNoteDone(String id, bool done) =>
      {'op': 'setNoteDone', 'id': id, 'done': done};
  static Map<String, Object?> deleteNote(String id) =>
      {'op': 'deleteNote', 'id': id};
  static Map<String, Object?> clearDoneNotes() => {'op': 'clearDoneNotes'};
  static Map<String, Object?> setPlace(String place) =>
      {'op': 'setPlace', 'place': place};
  static Map<String, Object?> setKeepAwake(bool on) =>
      {'op': 'setKeepAwake', 'on': on};
}

/// Applies one change. Unknown or stale changes are ignored, so replaying a
/// queued change twice is harmless. Returns true if the place changed.
bool applyOp(CalendarData d, Map<String, Object?> op) {
  switch (op['op']) {
    case 'addEvent':
      final e = CalendarEvent.fromJson((op['event'] as Map).cast());
      d.events.removeWhere((x) => x.id == e.id);
      d.events.add(e);
    case 'deleteEvent':
      d.events.removeWhere((x) => x.id == op['id']);
    case 'addNote':
      final n = NoteItem.fromJson((op['note'] as Map).cast());
      if (!d.notes.any((x) => x.id == n.id)) d.notes.add(n);
    case 'setNoteDone':
      final i = d.notes.indexWhere((x) => x.id == op['id']);
      if (i >= 0) d.notes[i] = d.notes[i].copyWith(done: op['done'] == true);
    case 'deleteNote':
      d.notes.removeWhere((x) => x.id == op['id']);
    case 'clearDoneNotes':
      d.notes.removeWhere((x) => x.done);
    case 'setKeepAwake':
      d.keepAwake = op['on'] != false;
    case 'setPlace':
      final p = (op['place'] as String? ?? '').trim();
      if (p == d.place) return false;
      d
        ..place = p
        ..placeResolved = ''
        ..latitude = null
        ..longitude = null;
      return true;
  }
  return false;
}
