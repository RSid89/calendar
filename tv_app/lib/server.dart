import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:calendar_core/calendar_core.dart';
import 'package:flutter/foundation.dart';

import 'tv_store.dart';

/// Small HTTP server phones on the home Wi-Fi talk to (see calendar_core's
/// sync.dart for the protocol).
class CalendarServer {
  CalendarServer(this.store, {this.name = 'Calendar App TV'});
  final TvStore store;
  final String name;
  HttpServer? _server;

  /// The 4-digit code currently shown on screen while a phone pairs.
  final pairingCode = ValueNotifier<String?>(null);
  Timer? _pairTimer;
  int _wrongTries = 0;

  int get port => _server?.port ?? 0;

  Future<void> start(
      {int port = calendarPort, InternetAddress? address}) async {
    _server = await HttpServer.bind(address ?? InternetAddress.anyIPv4, port,
        shared: true);
    _server!.listen((r) => _handle(r).catchError((Object e) {
          debugPrint('request failed: $e');
        }));
  }

  Future<void> stop() async {
    _pairTimer?.cancel();
    await _server?.close(force: true);
  }

  Future<void> _handle(HttpRequest req) async {
    final path = req.uri.path, method = req.method;
    try {
      if (method == 'GET' && path == '/info') {
        return await _send(req, 200, {
          'app': 'calendar-app',
          'name': name,
          'protocol': calendarProtocol
        });
      }
      if (method == 'POST' && path == '/pair/start') {
        _wrongTries = 0;
        pairingCode.value = (1000 + Random.secure().nextInt(9000)).toString();
        _pairTimer?.cancel();
        _pairTimer =
            Timer(const Duration(minutes: 2), () => pairingCode.value = null);
        return await _send(req, 200, {'ok': true});
      }
      if (method == 'POST' && path == '/pair/finish') {
        final body = await _body(req);
        final code = pairingCode.value;
        if (code == null)
          return await _send(
              req, 400, {'error': 'Pairing timed out. Start again.'});
        if (body['code'] != code) {
          if (++_wrongTries >= 5) pairingCode.value = null;
          return await _send(req, 403,
              {'error': 'That code is wrong. Check the TV and try again.'});
        }
        pairingCode.value = null;
        _pairTimer?.cancel();
        final token =
            await store.addPhone((body['device'] as String?) ?? 'Phone');
        return await _send(req, 200, {'token': token});
      }

      final auth = req.headers.value(HttpHeaders.authorizationHeader) ?? '';
      final token = auth.startsWith('Bearer ') ? auth.substring(7) : '';
      if (!store.phones.containsKey(token)) {
        return await _send(req, 401, {'error': 'Not paired'});
      }
      if (method == 'GET' && path == '/data') {
        return await _send(req, 200, store.data.toJson());
      }
      if (method == 'POST' && path == '/ops') {
        final ops = ((await _body(req))['ops'] as List? ?? const [])
            .map((o) => (o as Map).cast<String, Object?>())
            .toList();
        await store.apply(ops);
        return await _send(req, 200, store.data.toJson());
      }
      return await _send(req, 404, {'error': 'Not found'});
    } on FormatException {
      return await _send(req, 400, {'error': 'Bad request'});
    }
  }

  Future<Map<String, Object?>> _body(HttpRequest req) async {
    final text = await utf8.decoder.bind(req).join();
    if (text.isEmpty) return {};
    return (jsonDecode(text) as Map).cast<String, Object?>();
  }

  Future<void> _send(
      HttpRequest req, int status, Map<String, Object?> json) async {
    final bytes = utf8.encode(jsonEncode(json));
    req.response
      ..statusCode = status
      ..headers.contentType = ContentType.json
      ..contentLength = bytes.length
      ..add(bytes);
    await req.response.close();
  }
}
