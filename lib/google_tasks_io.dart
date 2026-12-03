import 'dart:convert';

import 'package:calendar_core/calendar_core.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:http/http.dart' as http;

class GoogleAuthExpired implements Exception {}

/// Signs in to Google on the Android phone and reads/updates Google Tasks.
///
/// Needs a Google Cloud project with the Tasks API on, an Android OAuth
/// client (this app's package name + signing key SHA-1) and a Web OAuth
/// client whose ID is built in as GOOGLE_WEB_CLIENT_ID (see docs/GOOGLE_SETUP.md).
class GoogleTasksBridge {
  static const available = true;
  static const scopes = ['https://www.googleapis.com/auth/tasks'];
  static const webClientId = String.fromEnvironment('GOOGLE_WEB_CLIENT_ID');
  static const configured = webClientId != '';

  static bool _ready = false;
  final http.Client _http;
  GoogleTasksBridge({http.Client? client}) : _http = client ?? http.Client();

  Future<void> _init() async {
    if (_ready) return;
    await GoogleSignIn.instance
        .initialize(serverClientId: configured ? webClientId : null);
    _ready = true;
  }

  /// Interactive sign-in and permission to use Google Tasks. Returns the
  /// account's email (or '' if unknown). Must be called from a button press.
  Future<String?> connect() async {
    await _init();
    GoogleSignInAccount? account;
    try {
      account = await GoogleSignIn.instance.authenticate(scopeHint: scopes);
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled) return null;
      throw Exception(
          'sign-in failed (${e.code.name}): ${e.description ?? ''}');
    }
    try {
      await account.authorizationClient.authorizeScopes(scopes);
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled) return null;
      throw Exception(
          'Tasks permission failed (${e.code.name}): ${e.description ?? ''}');
    }
    return account.email;
  }

  /// A current access token without showing anything, or null if the user
  /// needs to connect again.
  Future<String?> token() async {
    await _init();
    final authz = await GoogleSignIn.instance.authorizationClient
        .authorizationForScopes(scopes);
    return authz?.accessToken;
  }

  Future<void> forgetToken(String token) async {
    await _init();
    await GoogleSignIn.instance.authorizationClient
        .clearAuthorizationToken(accessToken: token);
  }

  Future<Map<String, Object?>> _get(String token, String path,
      [Map<String, String>? query]) async {
    final res = await _http.get(Uri.https('tasks.googleapis.com', path, query),
        headers: {'Authorization': 'Bearer $token'});
    if (res.statusCode == 401) throw GoogleAuthExpired();
    if (res.statusCode >= 400)
      throw Exception('Google Tasks: ${res.statusCode}');
    return (jsonDecode(res.body) as Map).cast<String, Object?>();
  }

  /// Every open task on every list.
  Future<List<MaintenanceTask>> fetchAll(String token) async {
    final out = <MaintenanceTask>[];
    final lists =
        await _get(token, '/tasks/v1/users/@me/lists', {'maxResults': '100'});
    for (final l in (lists['items'] as List? ?? const []).cast<Map>()) {
      String? page;
      do {
        final json = await _get(token, '/tasks/v1/lists/${l['id']}/tasks', {
          'showCompleted': 'false',
          'showHidden': 'false',
          'maxResults': '100',
          if (page != null) 'pageToken': page,
        });
        out.addAll(parseGoogleTasks(
            l['id'] as String, l['title'] as String? ?? 'Tasks', json));
        page = json['nextPageToken'] as String?;
      } while (page != null);
    }
    return out;
  }

  /// Ticks a task off in Google Tasks.
  Future<void> complete(String token, String listId, String taskId) async {
    final res = await _http.patch(
      Uri.https(
          'tasks.googleapis.com', '/tasks/v1/lists/$listId/tasks/$taskId'),
      headers: {
        'Authorization': 'Bearer $token',
        'Content-Type': 'application/json'
      },
      body: jsonEncode({'status': 'completed'}),
    );
    if (res.statusCode == 401) throw GoogleAuthExpired();
    if (res.statusCode == 404) return; // already gone
    if (res.statusCode >= 400)
      throw Exception('Google Tasks: ${res.statusCode}');
  }

  Future<void> disconnect() async {
    await _init();
    await GoogleSignIn.instance.disconnect();
  }
}
