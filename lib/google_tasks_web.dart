import 'package:calendar_core/calendar_core.dart';

class GoogleAuthExpired implements Exception {}

/// The web version (iPhone) can't sign in to Google; the Android phone syncs.
class GoogleTasksBridge {
  static const available = false;
  static const configured = false;
  Future<String?> connect() async => null;
  Future<String?> token() async => null;
  Future<List<MaintenanceTask>> fetchAll(String token) async => const [];
  Future<void> complete(String token, String listId, String taskId) async {}
  Future<void> forgetToken(String token) async {}
  Future<void> disconnect() async {}
}
