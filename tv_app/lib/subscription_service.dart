import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:calendar_core/calendar_core.dart';
import 'package:flutter/foundation.dart';

import 'tv_store.dart';

/// Downloads subscribed calendars (webcal / .ics links) every hour, and
/// straight away when one is added.
class SubscriptionService {
  SubscriptionService(this.store) {
    // Start from the copy saved last time, so a failed download still shows events.
    for (final e in store.data.subscribed) {
      final id = e.id.split(':').elementAtOrNull(1);
      if (id != null) _cache.putIfAbsent(id, () => []).add(e);
    }
    _known = _ids();
    store.addListener(_onChange);
    _timer = Timer.periodic(const Duration(hours: 1), (_) => refresh());
    refresh();
  }

  final TvStore store;
  Timer? _timer;
  late String _known;
  bool _busy = false, _again = false;
  final _cache =
      <String, List<CalendarEvent>>{}; // per subscription, last good copy

  String _ids() =>
      store.data.subscriptions.map((s) => '${s.id}|${s.url}').join(',');

  void _onChange() {
    final now = _ids();
    if (now != _known) {
      _known = now;
      refresh();
    }
  }

  Future<void> refresh() async {
    if (_busy) {
      _again = true; // something changed mid-download: go round once more
      return;
    }
    _busy = true;
    _again = false;
    try {
      final today = DateTime.now();
      final from = DateTime(today.year, today.month - 2, 1);
      final to = DateTime(today.year + 1, today.month + 1, 1);
      final status = <String, String>{};
      final subs = List.of(store.data.subscriptions);
      final events = <CalendarEvent>[];
      for (final s in subs) {
        try {
          final text = await _download(feedUri(s.url));
          final evs = icsToEvents(parseIcs(text),
              idPrefix: 'sub:${s.id}:', source: s.name, from: from, to: to);
          _cache[s.id] = evs;
          status[s.id] =
              '${evs.length} events · updated ${_time(DateTime.now())}';
        } catch (e) {
          debugPrint('subscription ${s.url} failed: $e');
          status[s.id] =
              "Couldn't download (${_time(DateTime.now())}). Check the link.";
        }
        events.addAll(
            _cache[s.id] ?? const []); // last good copy if this one failed
      }
      await store.setSubscribed(events, status);
    } finally {
      _busy = false;
    }
    if (_again) await refresh();
  }

  static String _time(DateTime t) {
    final h = t.hour % 12 == 0 ? 12 : t.hour % 12;
    return '$h:${t.minute.toString().padLeft(2, '0')}${t.hour < 12 ? 'am' : 'pm'}';
  }

  Future<String> _download(Uri url) async {
    try {
      return await _get(url);
    } catch (_) {
      if (url.scheme != 'https') rethrow;
      return _get(
          url.replace(scheme: 'http')); // some webcal hosts are http only
    }
  }

  Future<String> _get(Uri url) async {
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 15);
    try {
      final req = await client.getUrl(url);
      req.headers.set(HttpHeaders.acceptHeader, 'text/calendar, */*');
      final res = await req.close().timeout(const Duration(seconds: 30));
      if (res.statusCode >= 400) throw HttpException('HTTP ${res.statusCode}');
      final text =
          await res.transform(const Utf8Decoder(allowMalformed: true)).join();
      if (!text.contains('BEGIN:VCALENDAR'))
        throw const FormatException('not a calendar');
      return text;
    } finally {
      client.close(force: true);
    }
  }

  void dispose() {
    _timer?.cancel();
    store.removeListener(_onChange);
  }
}
