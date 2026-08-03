import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart';

import '../../core/file_safety.dart';
import 'received_file_saver_stub.dart'
    if (dart.library.io) 'received_file_saver_io.dart'
    as local_storage;

enum ReceivedFileSaveMode {
  browserDownload,
  nativeSaveDialog,
  applicationStorage,
}

ReceivedFileSaveMode receivedFileSaveMode({
  required bool isWeb,
  required TargetPlatform platform,
}) {
  if (isWeb) return ReceivedFileSaveMode.browserDownload;
  return switch (platform) {
    TargetPlatform.macOS ||
    TargetPlatform.windows ||
    TargetPlatform.linux => ReceivedFileSaveMode.nativeSaveDialog,
    TargetPlatform.android ||
    TargetPlatform.iOS ||
    TargetPlatform.fuchsia => ReceivedFileSaveMode.applicationStorage,
  };
}

class ReceivedFileSaveResult {
  const ReceivedFileSaveResult._({
    required this.fileName,
    required this.cancelled,
    required this.browserDownload,
    this.path,
  });

  const ReceivedFileSaveResult.saved({
    required String fileName,
    required String path,
  }) : this._(
         fileName: fileName,
         path: path,
         cancelled: false,
         browserDownload: false,
       );

  const ReceivedFileSaveResult.browserDownload({required String fileName})
    : this._(fileName: fileName, cancelled: false, browserDownload: true);

  const ReceivedFileSaveResult.cancelled({required String fileName})
    : this._(fileName: fileName, cancelled: true, browserDownload: false);

  final String fileName;
  final String? path;
  final bool cancelled;
  final bool browserDownload;
}

class ReceivedFileSaveException implements Exception {
  const ReceivedFileSaveException(this.message, {this.cause});

  final String message;
  final Object? cause;

  @override
  String toString() => message;
}

/// Saves received bytes without any network-capable dependency.
class ReceivedFileSaver {
  const ReceivedFileSaver();

  Future<ReceivedFileSaveResult> save({
    required Uint8List bytes,
    required String fileName,
    required String mimeType,
  }) async {
    final String safeName = safeReceivedFileName(fileName);
    final XFile file = XFile.fromData(
      Uint8List.fromList(bytes),
      mimeType: mimeType,
      name: safeName,
    );
    final ReceivedFileSaveMode mode = receivedFileSaveMode(
      isWeb: kIsWeb,
      platform: defaultTargetPlatform,
    );

    switch (mode) {
      case ReceivedFileSaveMode.browserDownload:
        try {
          // cross_file ignores the path on Web and uses XFile.name for the
          // browser download. No server or remote URL is involved.
          await file.saveTo(safeName);
          return ReceivedFileSaveResult.browserDownload(fileName: safeName);
        } on Object catch (error) {
          throw ReceivedFileSaveException('浏览器未能启动本地下载。', cause: error);
        }
      case ReceivedFileSaveMode.nativeSaveDialog:
        final FileSaveLocation? location;
        try {
          location = await getSaveLocation(
            suggestedName: safeName,
            confirmButtonText: '保存',
            canCreateDirectories: true,
          );
        } on Object catch (error) {
          throw ReceivedFileSaveException('无法打开系统保存对话框。', cause: error);
        }
        if (location == null) {
          return ReceivedFileSaveResult.cancelled(fileName: safeName);
        }
        try {
          await file.saveTo(location.path);
          return ReceivedFileSaveResult.saved(
            fileName: safeName,
            path: location.path,
          );
        } on Object catch (error) {
          throw ReceivedFileSaveException('无法写入选定的保存位置。', cause: error);
        }
      case ReceivedFileSaveMode.applicationStorage:
        try {
          final String path = await local_storage
              .saveReceivedFileToApplicationStorage(
                bytes: bytes,
                fileName: safeName,
                platform: defaultTargetPlatform,
              );
          return ReceivedFileSaveResult.saved(fileName: safeName, path: path);
        } on Object catch (error) {
          throw ReceivedFileSaveException('无法写入应用的本地文件目录。', cause: error);
        }
    }
  }
}
