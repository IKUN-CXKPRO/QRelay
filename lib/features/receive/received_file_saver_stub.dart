import 'package:flutter/foundation.dart';

Future<String> saveReceivedFileToApplicationStorage({
  required Uint8List bytes,
  required String fileName,
  required TargetPlatform platform,
}) {
  throw UnsupportedError(
    'Application storage is unavailable on this platform.',
  );
}
