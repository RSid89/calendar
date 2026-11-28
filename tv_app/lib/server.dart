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
  CalendarServer(this.store,
      {this.name = 'Calendar App TV', this.webFiles = const {}});
  final TvStore store;
  final String name;
  HttpServer? _server;

  /// The web version of the phone app (path -> bytes), served at "/".
  final Map<String, List<int>> webFiles;

  /// Invite codes made by a paired phone: code -> expiry.
  final _invites = <String, DateTime>{};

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
        final given = (body['code'] as String? ?? '').trim().toUpperCase();
        _invites.removeWhere((_, expiry) => expiry.isBefore(DateTime.now()));
        if (_invites.remove(given) != null) {
          final token =
              await store.addPhone((body['device'] as String?) ?? 'Phone');
          return await _send(req, 200, {'token': token});
        }
        final code = pairingCode.value;
        if (code == null) {
          return await _send(req, 400, {
            'error': given.length > 4
                ? 'That invite code is wrong or expired. Ask for a new one.'
                : 'Pairing timed out. Start again.'
          });
        }
        if (given != code) {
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

      if (method == 'GET' && !_apiPaths.contains(path)) {
        return await _sendFile(
            req, path == '/' ? 'index.html' : path.substring(1));
      }

      final auth = req.headers.value(HttpHeaders.authorizationHeader) ?? '';
      final token = auth.startsWith('Bearer ') ? auth.substring(7) : '';
      if (!store.phones.containsKey(token)) {
        return await _send(req, 401, {'error': 'Not paired'});
      }
      if (method == 'POST' && path == '/pair/invite') {
        const letters = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789'; // no 0/O or 1/I
        final r = Random.secure();
        final code =
            List.generate(6, (_) => letters[r.nextInt(letters.length)]).join();
        _invites[code] = DateTime.now().add(const Duration(hours: 24));
        return await _send(req, 200, {'code': code});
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

  static const _apiPaths = {'/info', '/data'};

  static const _types = {
    'html': 'text/html; charset=utf-8',
    'js': 'text/javascript; charset=utf-8',
    'mjs': 'text/javascript; charset=utf-8',
    'json': 'application/json',
    'wasm': 'application/wasm',
    'png': 'image/png',
    'ico': 'image/x-icon',
    'otf': 'font/otf',
    'ttf': 'font/ttf',
    'css': 'text/css',
  };

  Future<void> _sendFile(HttpRequest req, String name) async {
    final bytes = webFiles[name];
    if (bytes == null) {
      return _send(req, 404, {
        'error': webFiles.isEmpty
            ? 'This TV app was built without the web version.'
            : 'Not found'
      });
    }
    final ext = name.contains('.') ? name.split('.').last.toLowerCase() : '';
    req.response
      ..statusCode = 200
      ..headers.set(HttpHeaders.contentTypeHeader,
          _types[ext] ?? 'application/octet-stream')
      ..headers.set(
          HttpHeaders.cacheControlHeader,
          name == 'index.html' || name.endsWith('bootstrap.js')
              ? 'no-cache'
              : 'max-age=3600')
      ..contentLength = bytes.length
      ..add(bytes);
    await req.response.close();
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
