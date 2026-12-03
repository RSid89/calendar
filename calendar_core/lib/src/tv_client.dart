/// Client for talking to the TV app. Works in the phone app and in a web
/// browser (the web version is served by the TV itself).
library;

import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import 'sync.dart';

class TvException implements Exception {
  TvException(this.message, {this.unauthorized = false});
  final String message;
  final bool unauthorized;
  @override
  String toString() => message;
}

const _unreachable = "Can't reach the TV. Is it on, with Calendar App open?";

class TvClient {
  TvClient(this.host, {this.port = calendarPort, this.token});
  final String host;
  final int port;
  String? token;

  Future<Map<String, Object?>> info() async => _call('GET', '/info');

  Future<void> startPairing() async => _call('POST', '/pair/start');

  /// [code] is either the 4-digit code on the TV or an invite code from
  /// another phone.
  Future<String> finishPairing(String code, String device) async {
    final j =
        await _call('POST', '/pair/finish', {'code': code, 'device': device});
    return token = j['token'] as String;
  }

  /// Creates an invite code another phone can pair with (24 hours, once).
  Future<String> createInvite() async =>
      (await _call('POST', '/pair/invite'))['code'] as String;

  Future<CalendarData> fetch() async =>
      CalendarData.fromJson(await _call('GET', '/data'));

  Future<CalendarData> send(List<Map<String, Object?>> ops) async =>
      CalendarData.fromJson(await _call('POST', '/ops', {'ops': ops}));

  Future<Map<String, Object?>> _call(String method, String path,
      [Map<String, Object?>? body]) async {
    final req = http.Request(
        method, Uri(scheme: 'http', host: host, port: port, path: path));
    if (token != null) req.headers['Authorization'] = 'Bearer $token';
    if (body != null) {
      req.headers['Content-Type'] = 'application/json';
      req.body = jsonEncode(body);
    }
    final client = http.Client();
    try {
      final res = await http.Response.fromStream(
          await client.send(req).timeout(const Duration(seconds: 8)));
      final text = utf8.decode(res.bodyBytes);
      Map<String, Object?> json;
      try {
        json = text.isEmpty
            ? {}
            : (jsonDecode(text) as Map).cast<String, Object?>();
      } on FormatException {
        json = {};
      }
      if (res.statusCode == 401) {
        throw TvException('The TV no longer recognises this phone. Pair again.',
            unauthorized: true);
      }
      if (res.statusCode >= 400) {
        throw TvException(
            json['error'] as String? ?? 'The TV said: ${res.statusCode}');
      }
      return json;
    } on TvException {
      rethrow;
    } on TimeoutException {
      throw TvException(_unreachable);
    } on http.ClientException {
      throw TvException(_unreachable);
    } catch (e) {
      // dart:io SocketException etc. (not importable on the web)
      throw TvException(_unreachable);
    } finally {
      client.close();
    }
  }
}
