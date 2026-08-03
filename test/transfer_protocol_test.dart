import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:qrelay/core/transfer_protocol.dart';

void main() {
  group('CRC32', () {
    test('matches the standard IEEE check vector', () {
      expect(Crc32.toHex(Crc32.compute(ascii.encode('123456789'))), 'cbf43926');
      expect(Crc32.toHex(Crc32.compute(const <int>[])), '00000000');
    });
  });

  group('text transfer', () {
    test(
      'round-trips Unicode from unordered frames and ignores duplicates',
      () {
        const String source = '离线 QR | data \n 🔐 传输';
        final EncodedTransfer encoded = TransferEncoder.encodeText(
          source,
          chunkSize: 7,
        );

        expect(encoded.frames.length, greaterThan(1));
        expect(
          encoded.frames.every(
            (String frame) => frame.codeUnits.every((int unit) => unit < 128),
          ),
          isTrue,
        );
        expect(
          encoded.frames.every((String frame) => !frame.contains('=')),
          isTrue,
        );

        final TransferFrame parsedFirst = TransferFrame.parse(
          encoded.frames.first,
        );
        final Uint8List exposedChunk = parsedFirst.chunk;
        exposedChunk[0] ^= 0xff;
        expect(
          parsedFirst.toWire(),
          encoded.frames.first,
          reason: 'Parsed frame bytes must be immutable to callers.',
        );

        final TransferReceiver receiver = TransferReceiver();
        final List<String> reverse = encoded.frames.reversed.toList();
        receiver.add(reverse.first);
        final TransferProgress duplicate = receiver.add(reverse.first);
        expect(duplicate.duplicate, isTrue);
        expect(duplicate.receivedFrames, 1);

        TransferProgress? progress;
        for (final String frame in reverse.skip(1)) {
          progress = receiver.add(frame);
        }

        expect(progress, isNotNull);
        expect(progress!.isComplete, isTrue);
        expect(progress.fraction, 1);
        expect(progress.completedTransfer!.decodeText(), source);
        expect(
          progress.completedTransfer!.trustStatus,
          TransferTrustStatus.notApplicable,
        );
        expect(progress.completedTransfer!.warnings, isEmpty);
        expect(receiver.missingFrameIndexes, isEmpty);
      },
    );
  });

  group('file transfer', () {
    test('is binary-safe across all byte values', () {
      final Uint8List source = Uint8List.fromList(<int>[
        ...List<int>.generate(256, (int index) => index),
        0,
        255,
        128,
      ]);
      final EncodedTransfer encoded = TransferEncoder.encodeFile(
        source,
        fileName: '测试 | payload.bin',
        mimeType: 'application/octet-stream',
        chunkSize: 31,
      );

      final List<String> reordered = <String>[
        for (var index = 1; index < encoded.frames.length; index += 2)
          encoded.frames[index],
        for (var index = 0; index < encoded.frames.length; index += 2)
          encoded.frames[index],
      ];
      final TransferReceiver receiver = TransferReceiver();
      for (final String frame in reordered) {
        receiver.add(frame);
      }

      final CompletedTransfer result = receiver.completedTransfer!;
      expect(result.bytes, orderedEquals(source));
      expect(result.metadata.kind, TransferPayloadKind.file);
      expect(result.metadata.fileName, '测试 | payload.bin');
      expect(result.metadata.mimeType, 'application/octet-stream');

      final Uint8List callerCopy = result.bytes;
      callerCopy[0] = 99;
      expect(
        result.bytes.first,
        0,
        reason: 'Completed bytes must be immutable.',
      );
    });

    test('supports an empty payload as one frame', () {
      final EncodedTransfer encoded = TransferEncoder.encodeFile(
        const <int>[],
        fileName: 'empty.bin',
      );
      expect(encoded.frames, hasLength(1));

      final TransferFrame frame = TransferFrame.parse(encoded.frames.single);
      expect(frame.chunk, isEmpty);
      expect(frame.crc32, 0);

      final CompletedTransfer result = TransferReceiver()
          .add(encoded.frames.single)
          .completedTransfer!;
      expect(result.bytes, isEmpty);
      expect(
        result.sha256,
        'e3b0c44298fc1c149afbf4c8996fb924'
        '27ae41e4649b934ca495991b7852b855',
      );
    });
  });

  group('integrity and protocol errors', () {
    test('rejects a frame whose CRC does not match its payload', () {
      final String wire = TransferEncoder.encodeText('checksum').frames.single;
      final TransferFrame parsed = TransferFrame.parse(wire);
      final Uint8List changed = Uint8List.fromList(parsed.chunk)..[0] ^= 0xff;
      final String corrupted = _replacePayload(wire, changed, updateCrc: false);

      expect(
        () => TransferFrame.parse(corrupted),
        throwsA(isA<FrameChecksumException>()),
      );
    });

    test('rejects a reassembled package whose SHA-256 does not match', () {
      final EncodedTransfer encoded = TransferEncoder.encodeFile(
        List<int>.generate(20, (int index) => index),
        fileName: 'hash.bin',
        chunkSize: 10,
      );
      final TransferFrame second = TransferFrame.parse(encoded.frames[1]);
      final Uint8List changed = Uint8List.fromList(second.chunk)..[0] ^= 0xff;
      final String validCrcButChanged = _replacePayload(
        encoded.frames[1],
        changed,
        updateCrc: true,
      );

      final TransferReceiver receiver = TransferReceiver()
        ..add(encoded.frames[0]);
      expect(
        () => receiver.add(validCrcButChanged),
        throwsA(isA<TransferHashMismatchException>()),
      );
    });

    test('accepts identical duplicates but rejects conflicting duplicates', () {
      final EncodedTransfer encoded = TransferEncoder.encodeFile(
        List<int>.generate(30, (int index) => index),
        fileName: 'duplicate.bin',
        chunkSize: 10,
      );
      final TransferReceiver receiver = TransferReceiver()
        ..add(encoded.frames.first);
      expect(receiver.add(encoded.frames.first).duplicate, isTrue);

      final TransferFrame first = TransferFrame.parse(encoded.frames.first);
      final Uint8List changed = Uint8List.fromList(first.chunk)..[0] ^= 1;
      final String conflict = _replacePayload(
        encoded.frames.first,
        changed,
        updateCrc: true,
      );
      expect(
        () => receiver.add(conflict),
        throwsA(isA<DuplicateFrameConflictException>()),
      );
    });

    test('rejects conflicting metadata within one transfer', () {
      final EncodedTransfer encoded = TransferEncoder.encodeFile(
        List<int>.generate(20, (int index) => index),
        fileName: 'metadata.bin',
        chunkSize: 10,
      );
      final List<String> fields = encoded.frames[1].split('|');
      fields[10] = _base64UrlNoPadding(utf8.encode('application/x-changed'));

      final TransferReceiver receiver = TransferReceiver()
        ..add(encoded.frames.first);
      expect(
        () => receiver.add(fields.join('|')),
        throwsA(isA<TransferMismatchException>()),
      );
    });

    test('reports unsupported versions explicitly', () {
      final List<String> fields = TransferEncoder.encodeText(
        'v1',
      ).frames.single.split('|');
      fields[1] = '2';
      expect(
        () => TransferFrame.parse(fields.join('|')),
        throwsA(
          isA<UnsupportedProtocolVersionException>().having(
            (UnsupportedProtocolVersionException error) =>
                error.receivedVersion,
            'receivedVersion',
            2,
          ),
        ),
      );
    });

    test('rejects non-canonical URL-safe Base64', () {
      final List<String> fields = TransferEncoder.encodeText(
        'base64',
      ).frames.single.split('|');
      fields[15] = '${fields[15]}=';
      expect(
        () => TransferFrame.parse(fields.join('|')),
        throwsA(isA<MalformedFrameException>()),
      );
    });
  });

  group('capability packs', () {
    const Map<String, Object?> capability = <String, Object?>{
      'name': 'clipboard-cleanup',
      'actions': <Object?>[
        <String, Object?>{'type': 'replace', 'pattern': 'secret'},
      ],
    };

    test('is data-only and unsigned content is visibly untrusted', () {
      final EncodedTransfer encoded = TransferEncoder.encodeCapabilityPack(
        capability,
        manifest: 'qrelay.restricted-actions',
        version: '1.0.0',
        chunkSize: 10,
      );
      final TransferReceiver receiver = TransferReceiver();
      for (final String frame in encoded.frames.reversed) {
        receiver.add(frame);
      }

      final CompletedTransfer result = receiver.completedTransfer!;
      expect(result.trustStatus, TransferTrustStatus.untrusted);
      expect(
        result.warnings.map((TransferWarning warning) => warning.code),
        contains(TransferWarningCode.unsignedCapability),
      );
      final Map<String, dynamic> decoded = result.decodeCapabilityPack();
      expect(decoded['name'], 'clipboard-cleanup');
      final List<dynamic> actions = decoded['actions'] as List<dynamic>;
      expect(() => actions.add('run-code'), throwsUnsupportedError);
      final Map<String, dynamic> firstAction =
          actions.first as Map<String, dynamic>;
      expect(() => firstAction['type'] = 'execute', throwsUnsupportedError);
      expect(result.metadata.capabilityVersion, '1.0.0');
      expect(result.metadata.capabilityHash, result.sha256);
    });

    test('uses an injected verifier to mark a signed pack trusted', () {
      final EncodedTransfer encoded = TransferEncoder.encodeCapabilityPack(
        capability,
        manifest: 'qrelay.restricted-actions',
        version: '2.1.0',
        signature: const <int>[1, 2, 3, 4],
      );
      var verifierCalled = false;
      final TransferReceiver receiver = TransferReceiver(
        signatureVerifier: (CapabilityVerificationContext context) {
          verifierCalled = true;
          expect(context.signature, orderedEquals(<int>[1, 2, 3, 4]));
          expect(context.payloadHash, context.metadata.capabilityHash);
          final Object? signedFields = jsonDecode(
            utf8.decode(context.signedMessage),
          );
          expect(signedFields, <String, Object?>{
            'manifest': 'qrelay.restricted-actions',
            'version': '2.1.0',
            'hash': encoded.sha256,
          });
          return const CapabilitySignatureDecision.trusted(
            signer: 'local-test-key',
          );
        },
      );
      receiver.add(encoded.frames.single);

      expect(verifierCalled, isTrue);
      expect(
        receiver.completedTransfer!.trustStatus,
        TransferTrustStatus.trusted,
      );
      expect(receiver.completedTransfer!.warnings, isEmpty);
    });

    test('marks an invalid signature as modified with warning details', () {
      final EncodedTransfer encoded = TransferEncoder.encodeCapabilityPack(
        capability,
        manifest: 'qrelay.restricted-actions',
        version: '1.0.0',
        signature: const <int>[9, 9, 9],
      );
      final TransferReceiver receiver = TransferReceiver(
        signatureVerifier: (CapabilityVerificationContext context) =>
            const CapabilitySignatureDecision.invalid(
              signer: 'unknown-key',
              details: 'Signature bytes did not verify.',
            ),
      );
      receiver.add(encoded.frames.single);

      final CompletedTransfer result = receiver.completedTransfer!;
      expect(result.trustStatus, TransferTrustStatus.modified);
      final TransferWarning warning = result.warnings.single;
      expect(warning.code, TransferWarningCode.invalidSignature);
      expect(warning.details['signer'], 'unknown-key');
    });

    test('marks a changed declared capability hash as modified', () {
      final EncodedTransfer encoded = TransferEncoder.encodeCapabilityPack(
        capability,
        manifest: 'qrelay.restricted-actions',
        version: '1.0.0',
      );
      final List<String> fields = encoded.frames.single.split('|');
      fields[13] = '0' * 64;

      final CompletedTransfer result = TransferReceiver()
          .add(fields.join('|'))
          .completedTransfer!;
      expect(result.trustStatus, TransferTrustStatus.modified);
      expect(
        result.warnings.map((TransferWarning warning) => warning.code),
        contains(TransferWarningCode.capabilityHashMismatch),
      );
    });

    test('marks non-object JSON as modified instead of interpreting it', () {
      final Uint8List bytes = Uint8List.fromList(
        utf8.encode('["not", "a DSL"]'),
      );
      final String hash = TransferEncoder.sha256Hex(bytes);
      final EncodedTransfer encoded = TransferEncoder.encodeBytes(
        bytes,
        metadata: TransferMetadata.capabilityPack(
          capabilityManifest: 'qrelay.restricted-actions',
          capabilityVersion: '1.0.0',
          capabilityHash: hash,
        ),
      );

      final CompletedTransfer result = TransferReceiver()
          .add(encoded.frames.single)
          .completedTransfer!;
      expect(result.trustStatus, TransferTrustStatus.modified);
      expect(
        result.warnings.map((TransferWarning warning) => warning.code),
        contains(TransferWarningCode.invalidCapabilityPayload),
      );
      expect(() => result.decodeCapabilityPack(), throwsFormatException);
    });
  });
}

String _replacePayload(
  String wire,
  List<int> replacement, {
  required bool updateCrc,
}) {
  final List<String> fields = wire.split('|');
  fields[15] = _base64UrlNoPadding(replacement);
  if (updateCrc) fields[8] = Crc32.toHex(Crc32.compute(replacement));
  return fields.join('|');
}

String _base64UrlNoPadding(List<int> bytes) =>
    base64Url.encode(bytes).replaceAll('=', '');
