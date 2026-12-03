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

import 'maintenance.dart';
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
    List<MaintenanceTask>? maintenance,
    Map<String, DateTime>? snoozed,
    List<Subscription>? subscriptions,
    List<CalendarEvent>? subscribed,
    Map<String, String>? subscriptionStatus,
    this.googleSyncedAt,
  })  : events = events ?? [],
        notes = notes ?? [],
        maintenance = maintenance ?? [],
        snoozed = snoozed ?? {},
        subscriptions = subscriptions ?? [],
        subscribed = subscribed ?? [],
        subscriptionStatus = subscriptionStatus ?? {};

  final List<CalendarEvent> events;
  final List<NoteItem> notes;
  String place; // what the user typed, e.g. "Guelph, ON"
  String placeResolved; // what the TV found, e.g. "Guelph, Ontario, Canada"
  double? latitude, longitude;

  final List<MaintenanceTask> maintenance;

  /// TV only: maintenance pop-ups hidden until this date (Snooze).
  final Map<String, DateTime> snoozed;

  /// Calendar feeds (webcal / .ics links) the TV reads.
  final List<Subscription> subscriptions;

  /// Read-only events from those feeds, filled in by the TV.
  List<CalendarEvent> subscribed;

  /// Per feed: how the last download went, e.g. "12 events · 3:05pm".
  final Map<String, String> subscriptionStatus;

  /// When a phone last brought in Google Tasks.
  DateTime? googleSyncedAt;

  /// Own events plus those from subscribed calendars.
  List<CalendarEvent> get allEvents => [...events, ...subscribed];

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
        'maintenance': [for (final t in maintenance) t.toJson()],
        'snoozed': {
          for (final e in snoozed.entries) e.key: e.value.toIso8601String()
        },
        'subscriptions': [for (final s in subscriptions) s.toJson()],
        'subscribed': [for (final e in subscribed) e.toJson()],
        'subscriptionStatus': subscriptionStatus,
        'googleSyncedAt': googleSyncedAt?.toIso8601String(),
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
        maintenance: [
          for (final t in (j['maintenance'] as List? ?? const []))
            MaintenanceTask.fromJson((t as Map).cast())
        ],
        snoozed: {
          for (final e in ((j['snoozed'] as Map?) ?? const {}).entries)
            e.key as String: DateTime.parse(e.value as String)
        },
        subscriptions: [
          for (final s in (j['subscriptions'] as List? ?? const []))
            Subscription.fromJson((s as Map).cast())
        ],
        subscribed: [
          for (final e in (j['subscribed'] as List? ?? const []))
            CalendarEvent.fromJson((e as Map).cast())
        ],
        subscriptionStatus: ((j['subscriptionStatus'] as Map?) ?? const {})
            .cast<String, String>(),
        googleSyncedAt: j['googleSyncedAt'] == null
            ? null
            : DateTime.parse(j['googleSyncedAt'] as String),
      );
}

/// A calendar feed to show on the TV (read-only).
class Subscription {
  const Subscription({required this.id, required this.url, required this.name});
  final String id, url, name;
  Map<String, Object?> toJson() => {'id': id, 'url': url, 'name': name};
  factory Subscription.fromJson(Map<String, Object?> j) => Subscription(
      id: j['id'] as String,
      url: j['url'] as String,
      name: j['name'] as String? ?? 'Calendar');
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
  static Map<String, Object?> saveMaintenance(MaintenanceTask t) =>
      {'op': 'saveMaintenance', 'task': t.toJson()};
  static Map<String, Object?> deleteMaintenance(String id) =>
      {'op': 'deleteMaintenance', 'id': id};
  static Map<String, Object?> maintenanceDone(String id, DateTime on) => {
        'op': 'maintenanceDone',
        'id': id,
        'on': '${on.year}-${on.month}-${on.day}'
      };
  static Map<String, Object?> snoozeMaintenance(String id, DateTime until) =>
      {'op': 'snoozeMaintenance', 'id': id, 'until': until.toIso8601String()};

  /// Everything currently on the Google Tasks lists (replaces the last copy).
  static Map<String, Object?> googleTasks(List<MaintenanceTask> tasks) => {
        'op': 'googleTasks',
        'tasks': [for (final t in tasks) t.toJson()],
        'at': DateTime.now().toIso8601String()
      };
  static Map<String, Object?> addSubscription(Subscription s) =>
      {'op': 'addSubscription', 'sub': s.toJson()};
  static Map<String, Object?> removeSubscription(String id) =>
      {'op': 'removeSubscription', 'id': id};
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
    case 'saveMaintenance':
      final t = MaintenanceTask.fromJson((op['task'] as Map).cast());
      final i = d.maintenance.indexWhere((x) => x.id == t.id);
      i >= 0 ? d.maintenance[i] = t : d.maintenance.add(t);
    case 'deleteMaintenance':
      d.maintenance.removeWhere((x) => x.id == op['id']);
      d.snoozed.remove(op['id']);
    case 'maintenanceDone':
      final i = d.maintenance.indexWhere((x) => x.id == op['id']);
      if (i >= 0) {
        final t = d.maintenance[i];
        final p = (op['on'] as String).split('-').map(int.parse).toList();
        final on = DateTime(p[0], p[1], p[2]);
        d.snoozed.remove(t.id);
        if (t.isGoogle) {
          d.maintenance[i] = t.copyWith(doneRequested: true);
        } else {
          final next = t.nextDueAfter(on);
          if (next == null) {
            d.maintenance.removeAt(i);
          } else {
            d.maintenance[i] = t.copyWith(due: next, lastDone: on);
          }
        }
      }
    case 'snoozeMaintenance':
      d.snoozed[op['id'] as String] = DateTime.parse(op['until'] as String);
    case 'googleTasks':
      final waiting = {
        for (final t in d.maintenance)
          if (t.isGoogle && t.doneRequested) t.id
      };
      final incoming = [
        for (final t in (op['tasks'] as List? ?? const []))
          MaintenanceTask.fromJson((t as Map).cast())
      ];
      d.maintenance
        ..removeWhere((t) => t.isGoogle)
        ..addAll([
          for (final t in incoming)
            waiting.contains(t.id) ? t.copyWith(doneRequested: true) : t
        ]);
      d.googleSyncedAt =
          DateTime.tryParse(op['at'] as String? ?? '') ?? DateTime.now();
    case 'addSubscription':
      final s = Subscription.fromJson((op['sub'] as Map).cast());
      d.subscriptions
        ..removeWhere((x) => x.id == s.id)
        ..add(s);
    case 'removeSubscription':
      d.subscriptions.removeWhere((x) => x.id == op['id']);
      d.subscribed.removeWhere((e) => e.id.startsWith('sub:${op['id']}:'));
      d.subscriptionStatus.remove(op['id']);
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
