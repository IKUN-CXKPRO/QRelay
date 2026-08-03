import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qrelay/core/file_safety.dart';
import 'package:qrelay/features/receive/received_file_saver.dart';
import 'package:qrelay/features/receive/received_file_saver_io.dart';

void main() {
  group('received file save strategy', () {
    test('uses a browser download on Web regardless of host platform', () {
      for (final TargetPlatform platform in TargetPlatform.values) {
        expect(
          receivedFileSaveMode(isWeb: true, platform: platform),
          ReceivedFileSaveMode.browserDownload,
        );
      }
    });

    test('uses native dialogs on desktop and app storage on mobile', () {
      for (final TargetPlatform platform in <TargetPlatform>[
        TargetPlatform.macOS,
        TargetPlatform.windows,
        TargetPlatform.linux,
      ]) {
        expect(
          receivedFileSaveMode(isWeb: false, platform: platform),
          ReceivedFileSaveMode.nativeSaveDialog,
        );
      }
      for (final TargetPlatform platform in <TargetPlatform>[
        TargetPlatform.android,
        TargetPlatform.iOS,
      ]) {
        expect(
          receivedFileSaveMode(isWeb: false, platform: platform),
          ReceivedFileSaveMode.applicationStorage,
        );
      }
    });
  });

  group('mobile save paths', () {
    test('adds copy suffixes before a normal extension', () {
      expect(receivedFileNameForCopy('report.pdf', 0), 'report.pdf');
      expect(receivedFileNameForCopy('report.pdf', 1), 'report (1).pdf');
      expect(receivedFileNameForCopy('.env', 2), '.env (2)');
      expect(receivedFileNameForCopy('archive.', 3), 'archive. (3)');
    });

    test('sanitizes names before joining them to a local directory', () {
      expect(
        joinReceivedFilePath(
          '/safe/documents',
          '../../payload.apk',
          separator: '/',
        ),
        '/safe/documents/$fallbackReceivedFileName',
      );
      expect(
        joinReceivedFilePath('C:\\QRelay\\', 'payload.apk', separator: '\\'),
        'C:\\QRelay\\payload.apk',
      );
    });

    test('writes without replacing an existing file', () async {
      final Directory directory = await Directory.systemTemp.createTemp(
        'qrelay-received-file-test-',
      );
      addTearDown(() async {
        if (await directory.exists()) {
          await directory.delete(recursive: true);
        }
      });
      final File existing = File(
        '${directory.path}${Platform.pathSeparator}report.bin',
      );
      await existing.writeAsBytes(<int>[9, 9, 9], flush: true);

      final String savedPath = await saveReceivedFileInDirectory(
        bytes: Uint8List.fromList(<int>[0, 1, 2, 255]),
        fileName: 'report.bin',
        directoryPath: directory.path,
      );

      expect(savedPath, endsWith('report (1).bin'));
      expect(await existing.readAsBytes(), orderedEquals(<int>[9, 9, 9]));
      expect(
        await File(savedPath).readAsBytes(),
        orderedEquals(<int>[0, 1, 2, 255]),
      );
    });
  });
}
