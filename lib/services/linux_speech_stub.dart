/// Stub for non-IO platforms (Web).
bool get isLinuxPlatform => false;

Future<bool> speakOnLinux(String text, {String accent = 'en-US'}) async =>
    false;

Future<void> stopOnLinux() async {}
