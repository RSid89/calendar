/// Phone-side HTTP client for talking to the TV app.
library;

import 'dart:convert';
import 'dart:io';

import 'sync.dart';

class TvException implements Exception {
  TvException(this.message, {this.unauthorized = false});
  final String message;
  final bool unauthorized;
  @override
  String toString() => message;
}

class TvClient {
  TvClient(this.host, {this.port = calendarPort, this.token});
  final String host;
  final int port;
  String? token;

  Future<Map<String, Object?>> info() async => _call('GET', '/info');

  Future<void> startPairing() async => _call('POST', '/pair/start');

  Future<String> finishPairing(String code, String device) async {
    final j =
        await _call('POST', '/pair/finish', {'code': code, 'device': device});
    return token = j['token'] as String;
  }

  Future<CalendarData> fetch() async =>
      CalendarData.fromJson(await _call('GET', '/data'));

  Future<CalendarData> send(List<Map<String, Object?>> ops) async =>
      CalendarData.fromJson(await _call('POST', '/ops', {'ops': ops}));

  Future<Map<String, Object?>> _call(String method, String path,
      [Map<String, Object?>? body]) async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 4);
    try {
      final req = await client.openUrl(
          method, Uri(scheme: 'http', host: host, port: port, path: path));
      if (token != null)
        req.headers.set(HttpHeaders.authorizationHeader, 'Bearer $token');
      if (body != null) {
        final bytes = utf8.encode(jsonEncode(body));
        req.headers.contentType = ContentType.json;
        req.contentLength = bytes.length;
        req.add(bytes);
      }
      final res = await req.close().timeout(const Duration(seconds: 8));
      final text = await res.transform(utf8.decoder).join();
      final json = text.isEmpty
          ? <String, Object?>{}
          : (jsonDecode(text) as Map).cast<String, Object?>();
      if (res.statusCode == 401) {
        throw TvException('The TV no longer recognises this phone. Pair again.',
            unauthorized: true);
      }
      if (res.statusCode >= 400) {
        throw TvException(
            json['error'] as String? ?? 'The TV said: ${res.statusCode}');
      }
      return json;
    } on SocketException {
      throw TvException(
          "Can't reach the TV. Is it on, with Calendar App open?");
    } on HttpException {
      throw TvException(
          "Can't reach the TV. Is it on, with Calendar App open?");
    } finally {
      client.close(force: true);
    }
  }
}
