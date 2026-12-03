import 'dart:async';
import 'dart:convert';

import 'package:calendar_core/calendar_core.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'google_tasks.dart';
import 'platform.dart';

export 'found_tv.dart';
export 'platform.dart' show discoverTvs, isWebVersion, requestLocalNetwork;

enum Link { notPaired, connecting, connected, offline }

/// The phone's copy of the calendar, kept in sync with the TV.
///
/// Changes are applied here straight away and queued; the queue is sent to
/// the TV whenever it can be reached, so nothing is lost while the TV is off.
class PhoneStore extends ChangeNotifier {
  PhoneStore._(
      this._prefs, this.data, this.pending, this.host, this.token, this.tvName)
      : link = token == null ? Link.notPaired : Link.connecting;

  static Future<PhoneStore> load() async {
    final p = await SharedPreferences.getInstance();
    final raw = p.getString('data');
    final origin = servedByTv;
    final store = PhoneStore._(
      p,
      raw == null
          ? CalendarData()
          : CalendarData.fromJson((jsonDecode(raw) as Map).cast()),
      [
        for (final o in jsonDecode(p.getString('pending') ?? '[]') as List)
          (o as Map).cast<String, Object?>()
      ],
      origin?.host ?? p.getString('host'),
      p.getString('token'),
      p.getString('tvName') ?? 'TV',
    );
    if (origin != null) store.port = origin.port;
    return store;
  }

  final SharedPreferences _prefs;
  CalendarData data;
  final List<Map<String, Object?>> pending;
  String? host, token;
  int port = calendarPort;
  String tvName;
  Link link;
  String? lastError;

  List<CalendarEvent> get events => data.events;
  List<NoteItem> get notes => data.notes;
  bool get paired => token != null;

  String _newId() =>
      '${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}${identityHashCode(this) % 997}';

  // ---- changes ------------------------------------------------------------

  /// Adds a new event, or replaces the event with the same [id] (editing).
  void saveEvent({
    String? id,
    required String title,
    required DateTime date,
    DateTime? endDate,
    TimeOfDayMinutes? start,
    TimeOfDayMinutes? end,
    Repeat repeat = Repeat.none,
    DateTime? repeatUntil,
  }) {
    final multi = endDate != null && dateOnly(endDate).isAfter(dateOnly(date));
    _change(Ops.addEvent(CalendarEvent(
      id: id ?? _newId(),
      date: dateOnly(date),
      endDate: multi ? dateOnly(endDate) : null,
      title: title,
      start: start,
      end: end,
      repeat: multi ? Repeat.none : repeat,
      repeatUntil: !multi && repeat != Repeat.none && repeatUntil != null
          ? dateOnly(repeatUntil)
          : null,
    )));
  }

  void addEvent({
    required String title,
    required DateTime date,
    TimeOfDayMinutes? start,
    TimeOfDayMinutes? end,
    Repeat repeat = Repeat.none,
  }) =>
      saveEvent(
          title: title, date: date, start: start, end: end, repeat: repeat);

  void deleteEvent(String id) => _change(Ops.deleteEvent(id));
  void addNote(String text) =>
      _change(Ops.addNote(NoteItem(id: _newId(), text: text)));
  void toggleNote(String id) {
    final n = notes.where((n) => n.id == id).firstOrNull;
    if (n != null) _change(Ops.setNoteDone(id, !n.done));
  }

  void deleteNote(String id) => _change(Ops.deleteNote(id));
  void clearDone() => _change(Ops.clearDoneNotes());
  void setPlace(String place) => _change(Ops.setPlace(place));
  void setKeepAwake(bool on) => _change(Ops.setKeepAwake(on));

  List<CalendarEvent> get allEvents => data.allEvents;

  // ---- maintenance ----------------------------------------------------------

  String newId() => _newId();
  void saveMaintenance(MaintenanceTask t) => _change(Ops.saveMaintenance(t));
  void deleteMaintenance(String id) => _change(Ops.deleteMaintenance(id));
  void maintenanceDone(MaintenanceTask t) {
    _change(Ops.maintenanceDone(t.id, DateTime.now()));
    if (t.isGoogle) syncGoogle(); // tick it off in Google straight away
  }

  // ---- subscribed calendars -----------------------------------------------

  void addSubscription(String url, String name) =>
      _change(Ops.addSubscription(Subscription(
          id: _newId(),
          url: url.trim(),
          name: name.trim().isEmpty ? 'Calendar' : name.trim())));
  void removeSubscription(String id) => _change(Ops.removeSubscription(id));

  // ---- Google Tasks (Android phone only) -------------------------------------

  final google = GoogleTasksBridge();
  bool get googleLinked => _prefs.getBool('googleLinked') ?? false;
  String? get googleAccount => _prefs.getString('googleAccount');
  String? googleError;
  bool googleBusy = false;
  Future<void>? _googleRun;

  /// Sign in (from a button press) and do a first sync.
  Future<void> connectGoogle() async {
    googleError = null;
    notifyListeners();
    try {
      final email = await google.connect();
      if (email == null) return; // cancelled
      await _prefs.setBool('googleLinked', true);
      await _prefs.setString('googleAccount', email);
      notifyListeners();
      await syncGoogle();
    } catch (e) {
      googleError =
          "Couldn't connect to Google: ${'$e'.replaceFirst('Exception: ', '')}";
      notifyListeners();
    }
  }

  Future<void> disconnectGoogle() async {
    try {
      await google.disconnect();
    } catch (_) {}
    await _prefs.remove('googleLinked');
    await _prefs.remove('googleAccount');
    _change(Ops.googleTasks(const [])); // remove Google tasks from the TV
  }

  /// Ticks off tasks marked done on the TV/phones, then copies every open
  /// Google task to the TV. Runs when the app opens, every few minutes while
  /// it's open, and after Done.
  Future<void> syncGoogle() {
    if (!GoogleTasksBridge.available || !googleLinked) return Future.value();
    return _googleRun ??= _syncGoogle().whenComplete(() => _googleRun = null);
  }

  Future<void> _syncGoogle() async {
    googleBusy = true;
    notifyListeners();
    try {
      await sync(); // pick up Done presses from the TV first
      var token = await google.token();
      if (token == null) {
        googleError = 'Google needs you to connect again.';
        return;
      }
      Future<T> withRetry<T>(Future<T> Function(String t) f) async {
        try {
          return await f(token!);
        } on GoogleAuthExpired {
          await google.forgetToken(token!);
          token = await google.token();
          if (token == null) rethrow;
          return f(token!);
        }
      }

      for (final t in data.maintenance
          .where((t) => t.isGoogle && t.doneRequested)
          .toList()) {
        await withRetry(
            (tk) => google.complete(tk, t.googleListId!, t.googleTaskId!));
      }
      final tasks = await withRetry(google.fetchAll);
      _change(Ops.googleTasks(tasks));
      googleError = null;
    } on GoogleAuthExpired {
      googleError = 'Google needs you to connect again.';
    } catch (e) {
      googleError = "Couldn't reach Google Tasks: $e";
    } finally {
      googleBusy = false;
      notifyListeners();
    }
  }

  void _change(Map<String, Object?> op) {
    applyOp(data, op);
    pending.add(op);
    _save();
    notifyListeners();
    sync();
  }

  // ---- syncing ------------------------------------------------------------

  Future<void>? _running;

  /// Sends queued changes and fetches the latest from the TV. Calls made while
  /// a sync is running wait for it; it keeps going until the queue is empty.
  Future<void> sync() {
    if (token == null || host == null) return Future.value();
    return _running ??= _run().whenComplete(() => _running = null);
  }

  Future<void> _run() async {
    try {
      do {
        await _syncOnce(host!);
      } while (pending.isNotEmpty);
    } on TvException catch (e) {
      if (e.unauthorized) {
        _unpair();
      } else if (!await _tryNewAddress()) {
        link = Link.offline;
        lastError = e.message;
      }
    } finally {
      await _save();
      notifyListeners();
    }
  }

  Future<void> _syncOnce(String h) async {
    final client = TvClient(h, port: port, token: token);
    final sending = List.of(pending);
    var fresh =
        sending.isEmpty ? await client.fetch() : await client.send(sending);
    pending.removeRange(0, sending.length);
    for (final op in pending) {
      applyOp(fresh, op); // changes made while the request was in flight
    }
    data = fresh;
    link = Link.connected;
    lastError = null;
  }

  /// The TV's address can change (Wi-Fi routers hand them out); look again.
  Future<bool> _tryNewAddress() async {
    try {
      final tvs = await discoverTvs(wait: const Duration(seconds: 3));
      final match = tvs.where((t) => t.name == tvName).firstOrNull ??
          (tvs.length == 1 ? tvs.single : null);
      if (match == null || match.host == host) return false;
      host = match.host;
      await _syncOnce(host!);
      return true;
    } catch (_) {
      return false;
    }
  }

  // ---- pairing ------------------------------------------------------------

  /// Step 1: the TV shows a code. Returns a client to finish with.
  Future<TvClient> startPairing(String tvHost,
      {int port = calendarPort}) async {
    await requestLocalNetwork();
    final client = TvClient(tvHost.trim(), port: port);
    final info = await client.info();
    if (info['app'] != 'calendar-app') {
      throw TvException("That address isn't a TV running Calendar App.");
    }
    tvName = info['name'] as String? ?? 'TV';
    await client.startPairing();
    return client;
  }

  /// Step 2: send the code; on success the phone is paired.
  Future<void> finishPairing(TvClient client, String code) async {
    token = await client.finishPairing(code.trim(), deviceName);
    host = client.host;
    port = client.port;
    // Anything typed before pairing goes to the TV now.
    if (data.events.isNotEmpty || data.notes.isNotEmpty) {
      pending
        ..clear()
        ..addAll([
          for (final e in data.events) Ops.addEvent(e),
          for (final n in data.notes) ...[
            Ops.addNote(n),
            if (n.done) Ops.setNoteDone(n.id, true)
          ],
        ]);
    }
    link = Link.connecting;
    await _save();
    notifyListeners();
    await sync();
  }

  /// Pairs using an invite code from another phone (no TV code needed).
  Future<void> pairWithInvite(String tvHost, String code,
      {int port = calendarPort}) async {
    final client = TvClient(tvHost.trim(), port: port);
    final info = await client.info();
    tvName = info['name'] as String? ?? 'TV';
    await finishPairing(client, code);
  }

  /// Makes an invite code to pair another phone, valid for 24 hours.
  Future<String> createInvite() =>
      TvClient(host!, port: port, token: token).createInvite();

  void forgetTv() => _unpair();

  void _unpair() {
    token = null;
    link = Link.notPaired;
    _save();
    notifyListeners();
  }

  Future<void> _save() async {
    await _prefs.setString('data', jsonEncode(data.toJson()));
    await _prefs.setString('pending', jsonEncode(pending));
    await _prefs.setString('tvName', tvName);
    if (host != null) await _prefs.setString('host', host!);
    token == null
        ? await _prefs.remove('token')
        : await _prefs.setString('token', token!);
  }
}
