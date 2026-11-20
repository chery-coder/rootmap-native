import 'dart:io';

bool get isLinuxPlatform => Platform.isLinux;

Process? _linuxSpeechProcess;

Future<void> stopOnLinux() async {
  _linuxSpeechProcess?.kill();
  _linuxSpeechProcess = null;
}

/// Best-effort CLI speech synthesis on Linux desktop (`espeak-ng`, `espeak`,
/// or `spd-say`), since `flutter_tts` does not ship a Linux plugin.
Future<bool> speakOnLinux(String text, {String accent = 'en-US'}) async {
  await stopOnLinux();
  final voice = accent == 'en-GB' ? 'en-gb' : 'en-us';
  final candidates = <({String cmd, List<String> args})>[
    (cmd: 'espeak-ng', args: ['-v', voice, text]),
    (cmd: 'espeak', args: ['-v', voice, text]),
    (cmd: 'spd-say', args: ['-l', 'en', text]),
  ];
  for (final c in candidates) {
    try {
      final proc = await Process.start(c.cmd, c.args);
      _linuxSpeechProcess = proc;
      await proc.exitCode;
      if (_linuxSpeechProcess == proc) _linuxSpeechProcess = null;
      return true;
    } on ProcessException {
      continue;
    }
  }
  return false;
}
