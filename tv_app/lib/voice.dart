import 'package:flutter/services.dart';

const _voice = MethodChannel('calendar_app/voice');

class VoiceUnavailable implements Exception {
  const VoiceUnavailable();
}

/// Opens Google's voice input (it listens through the remote's microphone)
/// and returns what was said, or null if cancelled.
Future<String?> listenForSpeech({String prompt = 'Speak now'}) async {
  try {
    return await _voice.invokeMethod<String>('listen', {'prompt': prompt});
  } on MissingPluginException {
    throw const VoiceUnavailable();
  } on PlatformException {
    throw const VoiceUnavailable();
  }
}
