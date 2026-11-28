import 'dart:convert';
import 'dart:io';

/// Talks to a Vizio SmartCast TV over its local HTTPS API.
///
/// The TV listens on port 7345 (newer firmware) or 9000 (older firmware) and
/// uses a self-signed certificate, which we accept only for the TV's own address.
class VizioTv {
  VizioTv({required this.host, this.port = 7345, this.authToken});

  final String host;
  int port;
  String? authToken;

  static const candidatePorts = [7345, 9000];

  // Key codes from the SmartCast "power" code set (11).
  static const _powerCodeset = 11;
  static const _powerOff = 0;
  static const _powerOn = 1;
  static const _powerToggle = 2;

  /// Finds which port the TV is listening on. Throws if neither answers.
  Future<int> detectPort() async {
    for (final p in candidatePorts) {
      try {
        final s = await Socket.connect(host, p,
            timeout: const Duration(seconds: 2));
        s.destroy();
        port = p;
        return p;
      } catch (_) {}
    }
    throw VizioException(
        'Could not reach a Vizio TV at $host. Check the IP address and that '
        'the phone and TV are on the same Wi-Fi network.');
  }

  /// Step 1 of pairing: the TV shows a 4-digit PIN on screen.
  Future<PairingChallenge> startPairing(String deviceId, String deviceName) async {
    final json = await _request('PUT', '/pairing/start',
        {'DEVICE_ID': deviceId, 'DEVICE_NAME': deviceName});
    final item = json['ITEM'] as Map<String, dynamic>;
    return PairingChallenge(
      token: item['PAIRING_REQ_TOKEN'] as int,
      challengeType: (item['CHALLENGE_TYPE'] as int?) ?? 1,
    );
  }

  /// Step 2 of pairing: send the PIN, get back a permanent auth token.
  Future<String> finishPairing(
      String deviceId, PairingChallenge challenge, String pin) async {
    final json = await _request('PUT', '/pairing/pair', {
      'DEVICE_ID': deviceId,
      'CHALLENGE_TYPE': challenge.challengeType,
      'RESPONSE_VALUE': pin.trim(),
      'PAIRING_REQ_TOKEN': challenge.token,
    });
    final token = (json['ITEM'] as Map<String, dynamic>)['AUTH_TOKEN'] as String;
    authToken = token;
    return token;
  }

  /// Returns true if the TV reports it is on.
  Future<bool> isOn() async {
    final json = await _request('GET', '/state/device/power_mode');
    final items = json['ITEMS'] as List<dynamic>;
    return (items.first as Map<String, dynamic>)['VALUE'] == 1;
  }

  Future<void> powerOn() => _key(_powerCodeset, _powerOn);
  Future<void> powerOff() => _key(_powerCodeset, _powerOff);
  Future<void> powerToggle() => _key(_powerCodeset, _powerToggle);

  Future<void> _key(int codeset, int code) => _request('PUT', '/key_command/', {
        'KEYLIST': [
          {'CODESET': codeset, 'CODE': code, 'ACTION': 'KEYPRESS'}
        ]
      });

  Future<Map<String, dynamic>> _request(String method, String path,
      [Map<String, dynamic>? body]) async {
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 4)
      // The TV's certificate is self-signed; trust it only for this host.
      ..badCertificateCallback = (cert, h, p) => h == host;
    try {
      final req = await client.openUrl(
          method, Uri(scheme: 'https', host: host, port: port, path: path));
      req.headers.contentType = ContentType.json;
      if (authToken != null) req.headers.set('AUTH', authToken!);
      if (body != null) {
        final bytes = utf8.encode(jsonEncode(body));
        req.contentLength = bytes.length;
        req.add(bytes);
      }
      final res = await req.close().timeout(const Duration(seconds: 6));
      final text = await res.transform(utf8.decoder).join();
      final json = jsonDecode(text) as Map<String, dynamic>;
      final result =
          ((json['STATUS'] as Map<String, dynamic>?)?['RESULT'] as String?)
              ?.toUpperCase();
      if (result != null && result != 'SUCCESS') {
        throw VizioException(_explain(result));
      }
      return json;
    } on SocketException catch (e) {
      throw VizioException('Network error talking to the TV: ${e.message}');
    } finally {
      client.close(force: true);
    }
  }

  static String _explain(String result) => switch (result) {
        'INVALID_PIN' || 'CHALLENGE_INCORRECT' => 'That PIN was wrong. Try again.',
        'BLOCKED' => 'The TV is busy with another pairing request. Wait a moment.',
        'REQUIRES_PAIRING' || 'INVALID_AUTH' || 'UNAUTHORIZED' =>
          'The TV no longer recognises this phone. Forget the TV and pair again.',
        _ => 'The TV returned: $result',
      };
}

class PairingChallenge {
  PairingChallenge({required this.token, required this.challengeType});
  final int token;
  final int challengeType;
}

class VizioException implements Exception {
  VizioException(this.message);
  final String message;
  @override
  String toString() => message;
}
