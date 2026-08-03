import 'package:flutter_test/flutter_test.dart';
import 'package:qrelay/core/file_safety.dart';

void main() {
  test('keeps a normal basename', () {
    expect(safeReceivedFileName('report.pdf'), 'report.pdf');
  });

  test('replaces traversal and platform device names', () {
    expect(safeReceivedFileName('../../payload.apk'), fallbackReceivedFileName);
    expect(safeReceivedFileName(r'..\payload.exe'), fallbackReceivedFileName);
    expect(safeReceivedFileName('CON.txt'), fallbackReceivedFileName);
  });

  test('recognizes application installers across supported targets', () {
    for (final String name in <String>[
      'update.apk',
      'setup.MSIX',
      'QRelay.dmg',
      'qrelay.AppImage',
      'qrelay.deb',
    ]) {
      expect(isInstallerFileName(name), isTrue, reason: name);
    }
    expect(isInstallerFileName('notes.txt'), isFalse);
  });
}
