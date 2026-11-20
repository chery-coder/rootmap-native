import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';

import 'linux_speech_stub.dart'
    if (dart.library.io) 'linux_speech_io.dart';

/// Cross-platform English word pronunciation service.
///
/// Uses `flutter_tts` on Web (Web Speech API), Android, iOS, macOS, and
/// Windows, with a graceful `espeak-ng` / `espeak` / `spd-say` fallback on
/// Linux desktop.
class SpeechService {
  SpeechService._() {
    if (!isLinuxPlatform) {
      _tts.setCompletionHandler(() => speakingKey.value = null);
      _tts.setCancelHandler(() => speakingKey.value = null);
      _tts.setErrorHandler((_) => speakingKey.value = null);
    }
  }

  static final SpeechService instance = SpeechService._();

  final FlutterTts _tts = FlutterTts();

  /// Currently speaking identifier (`"<word>|<accent>"`), or null when idle.
  final ValueNotifier<String?> speakingKey = ValueNotifier<String?>(null);

  static String keyFor(String word, String accent) => '$word|$accent';

  Future<void> speak(String word, {String accent = 'en-US'}) async {
    final clean = word.trim();
    if (clean.isEmpty) return;

    final key = keyFor(clean, accent);
    speakingKey.value = key;

    try {
      if (isLinuxPlatform) {
        await speakOnLinux(clean, accent: accent);
        if (speakingKey.value == key) speakingKey.value = null;
        return;
      }

      await _tts.stop();
      await _tts.setLanguage(accent);
      // Web Speech API uses 1.0 as normal speed; mobile/desktop native TTS
      // uses ~0.45–0.5 for clear normal speed.
      await _tts.setSpeechRate(kIsWeb ? 0.9 : 0.45);
      await _tts.setVolume(1.0);
      await _tts.setPitch(1.0);
      await _tts.speak(clean);
    } catch (_) {
      if (speakingKey.value == key) speakingKey.value = null;
    }
  }

  Future<void> stop() async {
    speakingKey.value = null;
    try {
      if (isLinuxPlatform) {
        await stopOnLinux();
      } else {
        await _tts.stop();
      }
    } catch (_) {}
  }
}
