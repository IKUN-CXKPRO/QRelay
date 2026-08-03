import 'package:flutter_test/flutter_test.dart';
import 'package:qrelay/core/transfer_protocol.dart';
import 'package:qrelay/features/updates/capability_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  test('unsigned capability requires explicit risk acceptance', () async {
    final CompletedTransfer transfer = _completeCapability(_validPack());
    final CapabilityStore store = CapabilityStore();

    await expectLater(
      store.install(transfer, allowUntrusted: false),
      throwsFormatException,
    );

    final InstalledCapabilityPack installed = await store.install(
      transfer,
      allowUntrusted: true,
    );
    expect(installed.requiresRiskWarning, isTrue);
    expect(installed.quickMessages, <String>['设备已就绪']);
  });

  test('installed trust warning survives a store reload', () async {
    final CapabilityStore first = CapabilityStore();
    await first.install(
      _completeCapability(_validPack()),
      allowUntrusted: true,
    );

    final CapabilityStore reloaded = CapabilityStore();
    await reloaded.load();

    expect(reloaded.installed?.name, '本地快捷操作');
    expect(reloaded.installed?.requiresRiskWarning, isTrue);
  });

  test('executable or unknown capability fields are rejected', () async {
    final Map<String, Object?> unsafe = _validPack()
      ..['script'] = 'run("payload")';
    final CapabilityStore store = CapabilityStore();

    await expectLater(
      store.install(_completeCapability(unsafe), allowUntrusted: true),
      throwsFormatException,
    );
  });
}

Map<String, Object?> _validPack() => <String, Object?>{
  'schema': capabilitySchema,
  'id': 'local.quick-actions',
  'name': '本地快捷操作',
  'version': '1.0.0',
  'publisher': 'Local build',
  'content': <String, Object?>{
    'quickMessages': <String>['设备已就绪'],
    'notice': '离线同步',
  },
};

CompletedTransfer _completeCapability(Map<String, Object?> payload) {
  final EncodedTransfer encoded = TransferEncoder.encodeCapabilityPack(
    payload,
    manifest: payload['id']! as String,
    version: payload['version']! as String,
    chunkSize: 32,
  );
  final TransferReceiver receiver = TransferReceiver();
  TransferProgress? progress;
  for (final String frame in encoded.frames.reversed) {
    progress = receiver.add(frame);
  }
  return progress!.completedTransfer!;
}
