import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import '../../core/file_safety.dart';

const int _maximumNameAttempts = 10000;

Future<String> saveReceivedFileToApplicationStorage({
  required Uint8List bytes,
  required String fileName,
  required TargetPlatform platform,
}) async {
  final Directory directory = await _applicationSaveDirectory(platform);
  return saveReceivedFileInDirectory(
    bytes: bytes,
    fileName: fileName,
    directoryPath: directory.path,
  );
}

@visibleForTesting
Future<String> saveReceivedFileInDirectory({
  required Uint8List bytes,
  required String fileName,
  required String directoryPath,
}) async {
  if (directoryPath.trim().isEmpty) {
    throw ArgumentError.value(
      directoryPath,
      'directoryPath',
      'Directory path cannot be empty.',
    );
  }
  final Directory directory = Directory(directoryPath);
  await directory.create(recursive: true);

  for (var copyIndex = 0; copyIndex < _maximumNameAttempts; copyIndex++) {
    final String candidateName = receivedFileNameForCopy(fileName, copyIndex);
    final String path = joinReceivedFilePath(
      directory.path,
      candidateName,
      separator: Platform.pathSeparator,
    );
    final File file = File(path);
    try {
      await file.create(exclusive: true);
    } on FileSystemException {
      if (await file.exists()) continue;
      rethrow;
    }

    try {
      await file.writeAsBytes(bytes, flush: true);
      return path;
    } on Object {
      // The file was created exclusively above, so cleanup cannot remove a
      // pre-existing user file.
      try {
        if (await file.exists()) await file.delete();
      } on Object {
        // Preserve the original write failure for the UI.
      }
      rethrow;
    }
  }

  throw FileSystemException('无法为接收文件找到可用名称。', directory.path);
}

@visibleForTesting
String receivedFileNameForCopy(String fileName, int copyIndex) {
  if (copyIndex < 0) {
    throw RangeError.range(copyIndex, 0, null, 'copyIndex');
  }
  final String safeName = safeReceivedFileName(fileName);
  if (copyIndex == 0) return safeName;

  final int dot = safeName.lastIndexOf('.');
  if (dot <= 0 || dot == safeName.length - 1) {
    return '$safeName ($copyIndex)';
  }
  return '${safeName.substring(0, dot)} ($copyIndex)${safeName.substring(dot)}';
}

@visibleForTesting
String joinReceivedFilePath(
  String directoryPath,
  String fileName, {
  required String separator,
}) {
  if (directoryPath.isEmpty || separator.isEmpty) {
    throw ArgumentError('Directory path and separator cannot be empty.');
  }
  final String safeName = safeReceivedFileName(fileName);
  return directoryPath.endsWith(separator)
      ? '$directoryPath$safeName'
      : '$directoryPath$separator$safeName';
}

Future<Directory> _applicationSaveDirectory(TargetPlatform platform) async {
  if (platform == TargetPlatform.android) {
    try {
      final Directory? downloads = await getDownloadsDirectory();
      if (downloads != null) {
        await downloads.create(recursive: true);
        return downloads;
      }
    } on Object {
      // Some Android devices do not expose app-specific Downloads storage.
      // The private documents directory below remains available offline.
    }
  }

  final Directory documents = await getApplicationDocumentsDirectory();
  await documents.create(recursive: true);
  return documents;
}
