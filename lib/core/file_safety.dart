const String fallbackReceivedFileName = 'qrelay-received.bin';

const Set<String> _installerExtensions = <String>{
  'apk',
  'aab',
  'apks',
  'exe',
  'msi',
  'msix',
  'appx',
  'dmg',
  'pkg',
  'appimage',
  'deb',
  'rpm',
};

String safeReceivedFileName(String? candidate) {
  if (candidate == null || candidate.trim().isEmpty) {
    return fallbackReceivedFileName;
  }
  final String normalized = candidate.trim().replaceAll('\\', '/');
  final List<String> parts = normalized.split('/');
  final String basename = parts.last;
  if (parts.length != 1 ||
      basename == '.' ||
      basename == '..' ||
      basename.contains('..') ||
      RegExp(r'[<>:"/\\|?*\x00-\x1f]').hasMatch(basename)) {
    return fallbackReceivedFileName;
  }

  final String windowsStem = basename.split('.').first.toUpperCase();
  const Set<String> windowsDevices = <String>{
    'CON',
    'PRN',
    'AUX',
    'NUL',
    'COM1',
    'COM2',
    'COM3',
    'COM4',
    'COM5',
    'COM6',
    'COM7',
    'COM8',
    'COM9',
    'LPT1',
    'LPT2',
    'LPT3',
    'LPT4',
    'LPT5',
    'LPT6',
    'LPT7',
    'LPT8',
    'LPT9',
  };
  if (windowsDevices.contains(windowsStem)) return fallbackReceivedFileName;
  return basename;
}

bool isInstallerFileName(String fileName) {
  final int dot = fileName.lastIndexOf('.');
  if (dot < 0 || dot == fileName.length - 1) return false;
  return _installerExtensions.contains(
    fileName.substring(dot + 1).toLowerCase(),
  );
}
