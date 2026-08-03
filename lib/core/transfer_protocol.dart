import 'dart:collection';
import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart' as crypto;

/// Raw bytes per frame by default. With Base64 and headers this normally keeps
/// a frame near 1 KB, which is substantially easier to scan than a full QR.
const int defaultQrChunkSize = 700;

/// Defensive limit for metadata supplied by an untrusted scanner.
const int maximumProtocolFrameCount = 1000000;

const String _protocolMagic = 'QRTX';
const int _currentProtocolVersion = 1;
const String _delimiter = '|';

final RegExp _transferIdPattern = RegExp(r'^[A-Za-z0-9_-]{8,64}$');
final RegExp _base64UrlPattern = RegExp(r'^[A-Za-z0-9_-]*$');
final RegExp _sha256Pattern = RegExp(r'^[a-fA-F0-9]{64}$');
final RegExp _decimalPattern = RegExp(r'^(0|[1-9][0-9]*)$');
final RegExp _crc32Pattern = RegExp(r'^[a-fA-F0-9]{8}$');

/// Kinds understood by the offline transfer protocol.
enum TransferPayloadKind {
  text('text'),
  file('file'),
  capabilityPack('capability');

  const TransferPayloadKind(this.wireName);

  final String wireName;
}

/// Trust state is deliberately separate from transport integrity.
///
/// A frame can pass CRC/SHA checks and still be untrusted because it is
/// unsigned or signed by an unknown identity.
enum TransferTrustStatus { notApplicable, trusted, untrusted, modified }

enum TransferWarningCode {
  invalidCapabilityPayload,
  capabilityHashMismatch,
  unsignedCapability,
  signatureVerifierUnavailable,
  untrustedSigner,
  invalidSignature,
  signatureVerificationFailed,
}

enum CapabilitySignatureStatus { trusted, untrustedSigner, invalid }

/// Result returned by an app-provided signature verifier.
class CapabilitySignatureDecision {
  const CapabilitySignatureDecision({
    required this.status,
    this.signer,
    this.details,
  });

  const CapabilitySignatureDecision.trusted({this.signer, this.details})
    : status = CapabilitySignatureStatus.trusted;

  const CapabilitySignatureDecision.untrustedSigner({this.signer, this.details})
    : status = CapabilitySignatureStatus.untrustedSigner;

  const CapabilitySignatureDecision.invalid({this.signer, this.details})
    : status = CapabilitySignatureStatus.invalid;

  final CapabilitySignatureStatus status;
  final String? signer;
  final String? details;
}

/// Structured context for a platform-specific trust store or verifier.
class CapabilityVerificationContext {
  CapabilityVerificationContext({
    required this.metadata,
    required this.payloadHash,
  }) : assert(metadata.kind == TransferPayloadKind.capabilityPack);

  final TransferMetadata metadata;
  final String payloadHash;

  Uint8List get signature => metadata.capabilitySignature!;

  /// Canonical bytes covered by a capability signature.
  ///
  /// Capability JSON is intentionally not executed by this protocol. The
  /// signature covers its declared manifest, semantic version, and hash.
  Uint8List get signedMessage => Uint8List.fromList(
    utf8.encode(
      jsonEncode(<String, String>{
        'manifest': metadata.capabilityManifest!,
        'version': metadata.capabilityVersion!,
        'hash': metadata.capabilityHash!,
      }),
    ),
  );
}

typedef CapabilitySignatureVerifier =
    CapabilitySignatureDecision Function(CapabilityVerificationContext context);

class TransferWarning {
  TransferWarning({
    required this.code,
    required this.message,
    Map<String, String> details = const <String, String>{},
  }) : details = UnmodifiableMapView<String, String>(
         Map<String, String>.of(details),
       );

  final TransferWarningCode code;
  final String message;
  final Map<String, String> details;
}

/// Metadata repeated in every frame so scanning may begin at any point in the
/// sender's QR cycle.
class TransferMetadata {
  TransferMetadata._({
    required this.kind,
    required this.mimeType,
    this.fileName,
    this.capabilityManifest,
    this.capabilityVersion,
    this.capabilityHash,
    List<int>? capabilitySignature,
  }) : _capabilitySignature = capabilitySignature == null
           ? null
           : Uint8List.fromList(capabilitySignature) {
    _validate();
  }

  factory TransferMetadata.text({
    String mimeType = 'text/plain;charset=utf-8',
  }) => TransferMetadata._(kind: TransferPayloadKind.text, mimeType: mimeType);

  factory TransferMetadata.file({
    required String fileName,
    String mimeType = 'application/octet-stream',
  }) => TransferMetadata._(
    kind: TransferPayloadKind.file,
    mimeType: mimeType,
    fileName: fileName,
  );

  /// [capabilityManifest] is a short manifest/DSL identifier, not executable
  /// code. [capabilityHash] is the lowercase SHA-256 of the JSON payload.
  factory TransferMetadata.capabilityPack({
    required String capabilityManifest,
    required String capabilityVersion,
    required String capabilityHash,
    List<int>? capabilitySignature,
    String mimeType = 'application/vnd.qrelay.capability+json',
  }) => TransferMetadata._(
    kind: TransferPayloadKind.capabilityPack,
    mimeType: mimeType,
    capabilityManifest: capabilityManifest,
    capabilityVersion: capabilityVersion,
    capabilityHash: capabilityHash.toLowerCase(),
    capabilitySignature: capabilitySignature,
  );

  final TransferPayloadKind kind;
  final String mimeType;
  final String? fileName;
  final String? capabilityManifest;
  final String? capabilityVersion;
  final String? capabilityHash;
  final Uint8List? _capabilitySignature;

  Uint8List? get capabilitySignature => _capabilitySignature == null
      ? null
      : Uint8List.fromList(_capabilitySignature);

  bool get isSigned => _capabilitySignature?.isNotEmpty ?? false;

  void _validate() {
    if (mimeType.isEmpty || utf8.encode(mimeType).length > 255) {
      throw ArgumentError.value(
        mimeType,
        'mimeType',
        'Must contain 1 to 255 UTF-8 bytes.',
      );
    }

    switch (kind) {
      case TransferPayloadKind.text:
        if (fileName != null ||
            capabilityManifest != null ||
            capabilityVersion != null ||
            capabilityHash != null ||
            _capabilitySignature != null) {
          throw ArgumentError(
            'Text metadata contains fields for another kind.',
          );
        }
      case TransferPayloadKind.file:
        if (fileName == null ||
            fileName!.isEmpty ||
            utf8.encode(fileName!).length > 1024) {
          throw ArgumentError.value(
            fileName,
            'fileName',
            'Must contain 1 to 1024 UTF-8 bytes.',
          );
        }
        if (capabilityManifest != null ||
            capabilityVersion != null ||
            capabilityHash != null ||
            _capabilitySignature != null) {
          throw ArgumentError('File metadata contains capability fields.');
        }
      case TransferPayloadKind.capabilityPack:
        if (fileName != null) {
          throw ArgumentError(
            'Capability metadata cannot contain a file name.',
          );
        }
        if (capabilityManifest == null ||
            capabilityManifest!.isEmpty ||
            utf8.encode(capabilityManifest!).length > 255) {
          throw ArgumentError.value(
            capabilityManifest,
            'capabilityManifest',
            'Must contain 1 to 255 UTF-8 bytes.',
          );
        }
        if (capabilityVersion == null ||
            capabilityVersion!.isEmpty ||
            utf8.encode(capabilityVersion!).length > 128) {
          throw ArgumentError.value(
            capabilityVersion,
            'capabilityVersion',
            'Must contain 1 to 128 UTF-8 bytes.',
          );
        }
        if (capabilityHash == null ||
            !_sha256Pattern.hasMatch(capabilityHash!)) {
          throw ArgumentError.value(
            capabilityHash,
            'capabilityHash',
            'Must be a 64-character SHA-256 hex digest.',
          );
        }
        if (_capabilitySignature != null && _capabilitySignature.isEmpty) {
          throw ArgumentError.value(
            _capabilitySignature,
            'capabilitySignature',
            'Use null for an unsigned capability pack.',
          );
        }
    }
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is TransferMetadata &&
          kind == other.kind &&
          mimeType == other.mimeType &&
          fileName == other.fileName &&
          capabilityManifest == other.capabilityManifest &&
          capabilityVersion == other.capabilityVersion &&
          capabilityHash == other.capabilityHash &&
          _bytesEqual(_capabilitySignature, other._capabilitySignature);

  @override
  int get hashCode => Object.hash(
    kind,
    mimeType,
    fileName,
    capabilityManifest,
    capabilityVersion,
    capabilityHash,
    Object.hashAll(_capabilitySignature ?? const <int>[]),
  );
}

/// A complete encoded transfer ready to cycle through a QR renderer.
class EncodedTransfer {
  EncodedTransfer({
    required this.transferId,
    required this.metadata,
    required this.byteLength,
    required this.sha256,
    required List<String> frames,
  }) : frames = List<String>.unmodifiable(frames);

  final String transferId;
  final TransferMetadata metadata;
  final int byteLength;
  final String sha256;
  final List<String> frames;
}

/// Stateless helpers for creating a transfer.
abstract final class TransferEncoder {
  static EncodedTransfer encodeText(
    String text, {
    String mimeType = 'text/plain;charset=utf-8',
    int chunkSize = defaultQrChunkSize,
    String? transferId,
  }) => encodeBytes(
    utf8.encode(text),
    metadata: TransferMetadata.text(mimeType: mimeType),
    chunkSize: chunkSize,
    transferId: transferId,
  );

  static EncodedTransfer encodeFile(
    List<int> bytes, {
    required String fileName,
    String mimeType = 'application/octet-stream',
    int chunkSize = defaultQrChunkSize,
    String? transferId,
  }) => encodeBytes(
    bytes,
    metadata: TransferMetadata.file(fileName: fileName, mimeType: mimeType),
    chunkSize: chunkSize,
    transferId: transferId,
  );

  /// Encodes a JSON data/DSL object. This method never evaluates its content.
  static EncodedTransfer encodeCapabilityPack(
    Map<String, Object?> capabilityPack, {
    required String manifest,
    required String version,
    List<int>? signature,
    String mimeType = 'application/vnd.qrelay.capability+json',
    int chunkSize = defaultQrChunkSize,
    String? transferId,
  }) {
    final Uint8List bytes = Uint8List.fromList(
      utf8.encode(jsonEncode(capabilityPack)),
    );
    final String hash = sha256Hex(bytes);
    return encodeBytes(
      bytes,
      metadata: TransferMetadata.capabilityPack(
        capabilityManifest: manifest,
        capabilityVersion: version,
        capabilityHash: hash,
        capabilitySignature: signature,
        mimeType: mimeType,
      ),
      chunkSize: chunkSize,
      transferId: transferId,
    );
  }

  static EncodedTransfer encodeBytes(
    List<int> bytes, {
    required TransferMetadata metadata,
    int chunkSize = defaultQrChunkSize,
    String? transferId,
  }) {
    if (chunkSize <= 0) {
      throw ArgumentError.value(chunkSize, 'chunkSize', 'Must be positive.');
    }
    _validateByteList(bytes, 'bytes');
    final Uint8List data = Uint8List.fromList(bytes);
    final String packageHash = sha256Hex(data);

    if (metadata.kind == TransferPayloadKind.capabilityPack &&
        metadata.capabilityHash != packageHash) {
      throw ArgumentError.value(
        metadata.capabilityHash,
        'metadata.capabilityHash',
        'Must equal the SHA-256 of the capability JSON payload.',
      );
    }

    final int frameCount = data.isEmpty
        ? 1
        : (data.length + chunkSize - 1) ~/ chunkSize;
    if (frameCount > maximumProtocolFrameCount) {
      throw ArgumentError.value(
        frameCount,
        'frameCount',
        'Exceeds the defensive protocol limit.',
      );
    }

    final String id =
        transferId ??
        _deriveTransferId(
          metadata: metadata,
          byteLength: data.length,
          packageHash: packageHash,
        );
    _validateTransferId(id);

    final List<String> frames = <String>[];
    for (var index = 0; index < frameCount; index++) {
      final int start = index * chunkSize;
      final int end = (start + chunkSize).clamp(0, data.length);
      final Uint8List chunk = Uint8List.fromList(data.sublist(start, end));
      frames.add(
        TransferFrame(
          version: _currentProtocolVersion,
          transferId: id,
          index: index,
          totalFrames: frameCount,
          byteLength: data.length,
          sha256: packageHash,
          crc32: Crc32.compute(chunk),
          metadata: metadata,
          chunk: chunk,
        ).toWire(),
      );
    }

    return EncodedTransfer(
      transferId: id,
      metadata: metadata,
      byteLength: data.length,
      sha256: packageHash,
      frames: frames,
    );
  }

  static String sha256Hex(List<int> bytes) {
    _validateByteList(bytes, 'bytes');
    return crypto.sha256.convert(bytes).toString();
  }
}

/// Parsed, integrity-checked representation of one QR frame.
class TransferFrame {
  TransferFrame({
    required this.version,
    required this.transferId,
    required this.index,
    required this.totalFrames,
    required this.byteLength,
    required this.sha256,
    required this.crc32,
    required this.metadata,
    required List<int> chunk,
  }) : _chunk = Uint8List.fromList(chunk) {
    _validateFields();
    final int actualCrc = Crc32.compute(_chunk);
    if (actualCrc != crc32) {
      throw FrameChecksumException(
        frameIndex: index,
        expected: crc32,
        actual: actualCrc,
      );
    }
  }

  factory TransferFrame.parse(String wire) {
    final List<String> fields = wire.split(_delimiter);
    if (fields.length != 16) {
      throw MalformedFrameException(
        'Expected 16 fields, received ${fields.length}.',
      );
    }
    if (fields[0] != _protocolMagic) {
      throw MalformedFrameException('Unknown protocol magic.');
    }

    final int version = _parseDecimal(fields[1], 'version');
    if (version != _currentProtocolVersion) {
      throw UnsupportedProtocolVersionException(
        receivedVersion: version,
        supportedVersion: _currentProtocolVersion,
      );
    }

    try {
      final TransferPayloadKind kind = _payloadKindFromWire(fields[5]);
      final String fileName = _decodeUtf8Token(fields[9], 'fileName');
      final String mimeType = _decodeUtf8Token(fields[10], 'mimeType');
      final String manifest = _decodeUtf8Token(fields[11], 'manifest');
      final String capabilityVersion = _decodeUtf8Token(
        fields[12],
        'capabilityVersion',
      );
      final Uint8List signature = _decodeBase64Url(fields[14], 'signature');

      final TransferMetadata metadata;
      switch (kind) {
        case TransferPayloadKind.text:
          if (fileName.isNotEmpty ||
              manifest.isNotEmpty ||
              capabilityVersion.isNotEmpty ||
              fields[13].isNotEmpty ||
              signature.isNotEmpty) {
            throw const FormatException(
              'Unexpected metadata for text payload.',
            );
          }
          metadata = TransferMetadata.text(mimeType: mimeType);
        case TransferPayloadKind.file:
          if (manifest.isNotEmpty ||
              capabilityVersion.isNotEmpty ||
              fields[13].isNotEmpty ||
              signature.isNotEmpty) {
            throw const FormatException('Unexpected capability metadata.');
          }
          metadata = TransferMetadata.file(
            fileName: fileName,
            mimeType: mimeType,
          );
        case TransferPayloadKind.capabilityPack:
          if (fileName.isNotEmpty) {
            throw const FormatException(
              'Capability payload cannot have a file name.',
            );
          }
          metadata = TransferMetadata.capabilityPack(
            capabilityManifest: manifest,
            capabilityVersion: capabilityVersion,
            capabilityHash: fields[13],
            capabilitySignature: signature.isEmpty ? null : signature,
            mimeType: mimeType,
          );
      }

      return TransferFrame(
        version: version,
        transferId: fields[2],
        index: _parseDecimal(fields[3], 'index'),
        totalFrames: _parseDecimal(fields[4], 'totalFrames'),
        byteLength: _parseDecimal(fields[6], 'byteLength'),
        sha256: fields[7].toLowerCase(),
        crc32: _parseCrc32(fields[8]),
        metadata: metadata,
        chunk: _decodeBase64Url(fields[15], 'payload'),
      );
    } on TransferProtocolException {
      rethrow;
    } on Object catch (error) {
      throw MalformedFrameException(
        'Frame fields could not be decoded.',
        cause: error,
      );
    }
  }

  final int version;
  final String transferId;
  final int index;
  final int totalFrames;
  final int byteLength;
  final String sha256;
  final int crc32;
  final TransferMetadata metadata;
  final Uint8List _chunk;

  Uint8List get chunk => Uint8List.fromList(_chunk);

  String toWire() => <String>[
    _protocolMagic,
    version.toString(),
    transferId,
    index.toString(),
    totalFrames.toString(),
    metadata.kind.wireName,
    byteLength.toString(),
    sha256.toLowerCase(),
    Crc32.toHex(crc32),
    _encodeUtf8Token(metadata.fileName ?? ''),
    _encodeUtf8Token(metadata.mimeType),
    _encodeUtf8Token(metadata.capabilityManifest ?? ''),
    _encodeUtf8Token(metadata.capabilityVersion ?? ''),
    metadata.capabilityHash ?? '',
    _encodeBase64Url(metadata._capabilitySignature ?? const <int>[]),
    _encodeBase64Url(_chunk),
  ].join(_delimiter);

  void _validateFields() {
    if (version != _currentProtocolVersion) {
      throw UnsupportedProtocolVersionException(
        receivedVersion: version,
        supportedVersion: _currentProtocolVersion,
      );
    }
    _validateTransferId(transferId);
    if (totalFrames <= 0 || totalFrames > maximumProtocolFrameCount) {
      throw MalformedFrameException('totalFrames is outside protocol limits.');
    }
    if (index < 0 || index >= totalFrames) {
      throw MalformedFrameException('Frame index is outside the transfer.');
    }
    if (byteLength < 0) {
      throw MalformedFrameException('byteLength cannot be negative.');
    }
    if (!_sha256Pattern.hasMatch(sha256)) {
      throw MalformedFrameException('Invalid package SHA-256 digest.');
    }
    if (crc32 < 0 || crc32 > 0xffffffff) {
      throw MalformedFrameException('CRC32 is outside the 32-bit range.');
    }
  }
}

/// Stateful collector for exactly one transfer. Frames can arrive in any order.
class TransferReceiver {
  TransferReceiver({this.signatureVerifier});

  final CapabilitySignatureVerifier? signatureVerifier;
  final Map<int, Uint8List> _chunks = <int, Uint8List>{};
  TransferFrame? _template;
  CompletedTransfer? _completedTransfer;
  int _receivedBytes = 0;

  String? get transferId => _template?.transferId;
  int get receivedFrames => _chunks.length;
  int get receivedBytes => _receivedBytes;
  int? get totalFrames => _template?.totalFrames;
  int? get totalBytes => _template?.byteLength;
  bool get isComplete => _completedTransfer != null;
  CompletedTransfer? get completedTransfer => _completedTransfer;

  List<int> get missingFrameIndexes {
    final TransferFrame? template = _template;
    if (template == null) return const <int>[];
    return List<int>.unmodifiable(<int>[
      for (var index = 0; index < template.totalFrames; index++)
        if (!_chunks.containsKey(index)) index,
    ]);
  }

  TransferProgress add(String wire) => addFrame(TransferFrame.parse(wire));

  TransferProgress addFrame(TransferFrame frame) {
    final TransferFrame? template = _template;
    if (template == null) {
      _template = frame;
    } else {
      _ensureCompatible(template, frame);
    }

    final Uint8List? existing = _chunks[frame.index];
    if (existing != null) {
      if (!_bytesEqual(existing, frame._chunk)) {
        throw DuplicateFrameConflictException(
          transferId: frame.transferId,
          frameIndex: frame.index,
        );
      }
      return _progress(duplicate: true);
    }

    _chunks[frame.index] = Uint8List.fromList(frame._chunk);
    _receivedBytes += frame._chunk.length;
    if (_chunks.length == frame.totalFrames) {
      _completedTransfer = _assemble();
    }
    return _progress(duplicate: false);
  }

  TransferProgress _progress({required bool duplicate}) => TransferProgress(
    transferId: _template!.transferId,
    receivedFrames: _chunks.length,
    totalFrames: _template!.totalFrames,
    receivedBytes: _receivedBytes,
    totalBytes: _template!.byteLength,
    duplicate: duplicate,
    completedTransfer: _completedTransfer,
  );

  void _ensureCompatible(TransferFrame expected, TransferFrame actual) {
    if (expected.transferId != actual.transferId) {
      throw TransferMismatchException(
        expectedTransferId: expected.transferId,
        actualTransferId: actual.transferId,
        reason: 'Receiver is already collecting another transfer.',
      );
    }
    if (expected.version != actual.version ||
        expected.totalFrames != actual.totalFrames ||
        expected.byteLength != actual.byteLength ||
        expected.sha256 != actual.sha256 ||
        expected.metadata != actual.metadata) {
      throw TransferMismatchException(
        expectedTransferId: expected.transferId,
        actualTransferId: actual.transferId,
        reason: 'Frame metadata conflicts with earlier frames.',
      );
    }
  }

  CompletedTransfer _assemble() {
    final TransferFrame template = _template!;
    final BytesBuilder builder = BytesBuilder(copy: false);
    for (var index = 0; index < template.totalFrames; index++) {
      builder.add(_chunks[index]!);
    }
    final Uint8List bytes = builder.takeBytes();
    if (bytes.length != template.byteLength) {
      throw TransferLengthMismatchException(
        expected: template.byteLength,
        actual: bytes.length,
      );
    }

    final String actualHash = TransferEncoder.sha256Hex(bytes);
    if (actualHash != template.sha256) {
      throw TransferHashMismatchException(
        expected: template.sha256,
        actual: actualHash,
      );
    }

    final _TrustAssessment trust = _assessTrust(
      template.metadata,
      bytes,
      actualHash,
    );
    return CompletedTransfer(
      transferId: template.transferId,
      metadata: template.metadata,
      sha256: actualHash,
      bytes: bytes,
      trustStatus: trust.status,
      warnings: trust.warnings,
    );
  }

  _TrustAssessment _assessTrust(
    TransferMetadata metadata,
    Uint8List bytes,
    String payloadHash,
  ) {
    if (metadata.kind != TransferPayloadKind.capabilityPack) {
      return const _TrustAssessment(
        status: TransferTrustStatus.notApplicable,
        warnings: <TransferWarning>[],
      );
    }

    final List<TransferWarning> warnings = <TransferWarning>[];
    var modified = false;
    try {
      final Object? decoded = jsonDecode(utf8.decode(bytes));
      if (decoded is! Map<String, dynamic>) {
        throw const FormatException('Top-level JSON value must be an object.');
      }
    } on Object catch (error) {
      modified = true;
      warnings.add(
        TransferWarning(
          code: TransferWarningCode.invalidCapabilityPayload,
          message: 'Capability payload is not a valid JSON object.',
          details: <String, String>{'error': error.toString()},
        ),
      );
    }

    if (metadata.capabilityHash != payloadHash) {
      modified = true;
      warnings.add(
        TransferWarning(
          code: TransferWarningCode.capabilityHashMismatch,
          message: 'Capability content does not match its declared hash.',
          details: <String, String>{
            'declared': metadata.capabilityHash!,
            'actual': payloadHash,
          },
        ),
      );
    }

    if (!metadata.isSigned) {
      warnings.add(
        TransferWarning(
          code: TransferWarningCode.unsignedCapability,
          message: 'Capability pack has no signature.',
        ),
      );
      return _TrustAssessment(
        status: modified
            ? TransferTrustStatus.modified
            : TransferTrustStatus.untrusted,
        warnings: warnings,
      );
    }

    final CapabilitySignatureVerifier? verifier = signatureVerifier;
    if (verifier == null) {
      warnings.add(
        TransferWarning(
          code: TransferWarningCode.signatureVerifierUnavailable,
          message: 'Signature is present but no trust verifier is configured.',
        ),
      );
      return _TrustAssessment(
        status: modified
            ? TransferTrustStatus.modified
            : TransferTrustStatus.untrusted,
        warnings: warnings,
      );
    }

    final CapabilitySignatureDecision decision;
    try {
      decision = verifier(
        CapabilityVerificationContext(
          metadata: metadata,
          payloadHash: payloadHash,
        ),
      );
    } on Object catch (error) {
      warnings.add(
        TransferWarning(
          code: TransferWarningCode.signatureVerificationFailed,
          message: 'Signature verification could not be completed.',
          details: <String, String>{'error': error.toString()},
        ),
      );
      return _TrustAssessment(
        status: modified
            ? TransferTrustStatus.modified
            : TransferTrustStatus.untrusted,
        warnings: warnings,
      );
    }

    switch (decision.status) {
      case CapabilitySignatureStatus.trusted:
        return _TrustAssessment(
          status: modified
              ? TransferTrustStatus.modified
              : TransferTrustStatus.trusted,
          warnings: warnings,
        );
      case CapabilitySignatureStatus.untrustedSigner:
        warnings.add(
          TransferWarning(
            code: TransferWarningCode.untrustedSigner,
            message: 'Signature is valid but its signer is not trusted.',
            details: <String, String>{
              if (decision.signer != null) 'signer': decision.signer!,
              if (decision.details != null) 'details': decision.details!,
            },
          ),
        );
        return _TrustAssessment(
          status: modified
              ? TransferTrustStatus.modified
              : TransferTrustStatus.untrusted,
          warnings: warnings,
        );
      case CapabilitySignatureStatus.invalid:
        warnings.add(
          TransferWarning(
            code: TransferWarningCode.invalidSignature,
            message: 'Capability signature is invalid.',
            details: <String, String>{
              if (decision.signer != null) 'signer': decision.signer!,
              if (decision.details != null) 'details': decision.details!,
            },
          ),
        );
        return _TrustAssessment(
          status: TransferTrustStatus.modified,
          warnings: warnings,
        );
    }
  }
}

class TransferProgress {
  const TransferProgress({
    required this.transferId,
    required this.receivedFrames,
    required this.totalFrames,
    required this.receivedBytes,
    required this.totalBytes,
    required this.duplicate,
    required this.completedTransfer,
  });

  final String transferId;
  final int receivedFrames;
  final int totalFrames;
  final int receivedBytes;
  final int totalBytes;
  final bool duplicate;
  final CompletedTransfer? completedTransfer;

  bool get isComplete => completedTransfer != null;

  double get fraction => totalBytes == 0
      ? receivedFrames / totalFrames
      : (receivedBytes / totalBytes).clamp(0.0, 1.0);
}

class CompletedTransfer {
  CompletedTransfer({
    required this.transferId,
    required this.metadata,
    required this.sha256,
    required List<int> bytes,
    required this.trustStatus,
    required List<TransferWarning> warnings,
  }) : _bytes = Uint8List.fromList(bytes),
       warnings = List<TransferWarning>.unmodifiable(warnings);

  final String transferId;
  final TransferMetadata metadata;
  final String sha256;
  final Uint8List _bytes;
  final TransferTrustStatus trustStatus;
  final List<TransferWarning> warnings;

  Uint8List get bytes => Uint8List.fromList(_bytes);

  String decodeText({bool allowMalformed = false}) {
    if (metadata.kind != TransferPayloadKind.text) {
      throw StateError('This transfer is not text.');
    }
    return utf8.decode(_bytes, allowMalformed: allowMalformed);
  }

  /// Returns capability data for schema validation by the application. It does
  /// not interpret or execute any instruction in the object.
  Map<String, dynamic> decodeCapabilityPack() {
    if (metadata.kind != TransferPayloadKind.capabilityPack) {
      throw StateError('This transfer is not a capability pack.');
    }
    final Object? decoded = jsonDecode(utf8.decode(_bytes));
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Capability pack must be a JSON object.');
    }
    return _deepFreezeJson(decoded) as Map<String, dynamic>;
  }
}

class _TrustAssessment {
  const _TrustAssessment({required this.status, required this.warnings});

  final TransferTrustStatus status;
  final List<TransferWarning> warnings;
}

/// Standard IEEE CRC-32 used for corruption detection on an individual frame.
abstract final class Crc32 {
  static final List<int> _table = List<int>.generate(256, (int index) {
    var value = index;
    for (var bit = 0; bit < 8; bit++) {
      value = (value & 1) == 1 ? 0xedb88320 ^ (value >>> 1) : value >>> 1;
    }
    return value & 0xffffffff;
  }, growable: false);

  static int compute(List<int> bytes) {
    _validateByteList(bytes, 'bytes');
    var value = 0xffffffff;
    for (final int byte in bytes) {
      value = _table[(value ^ byte) & 0xff] ^ (value >>> 8);
    }
    return (value ^ 0xffffffff) & 0xffffffff;
  }

  static String toHex(int value) {
    if (value < 0 || value > 0xffffffff) {
      throw RangeError.range(value, 0, 0xffffffff, 'value');
    }
    return value.toRadixString(16).padLeft(8, '0');
  }
}

sealed class TransferProtocolException implements Exception {
  const TransferProtocolException(this.message, {this.cause});

  final String message;
  final Object? cause;

  @override
  String toString() {
    final String causeText = cause == null ? '' : ' Cause: $cause';
    return '$runtimeType: $message$causeText';
  }
}

final class MalformedFrameException extends TransferProtocolException {
  const MalformedFrameException(super.message, {super.cause});
}

final class UnsupportedProtocolVersionException
    extends TransferProtocolException {
  UnsupportedProtocolVersionException({
    required this.receivedVersion,
    required this.supportedVersion,
  }) : super(
         'Protocol version $receivedVersion is not supported; '
         'expected $supportedVersion.',
       );

  final int receivedVersion;
  final int supportedVersion;
}

final class FrameChecksumException extends TransferProtocolException {
  FrameChecksumException({
    required this.frameIndex,
    required this.expected,
    required this.actual,
  }) : super(
         'CRC32 mismatch for frame $frameIndex: expected '
         '${Crc32.toHex(expected)}, got ${Crc32.toHex(actual)}.',
       );

  final int frameIndex;
  final int expected;
  final int actual;
}

final class TransferMismatchException extends TransferProtocolException {
  TransferMismatchException({
    required this.expectedTransferId,
    required this.actualTransferId,
    required String reason,
  }) : super(reason);

  final String expectedTransferId;
  final String actualTransferId;
}

final class DuplicateFrameConflictException extends TransferProtocolException {
  DuplicateFrameConflictException({
    required this.transferId,
    required this.frameIndex,
  }) : super(
         'Frame $frameIndex for transfer $transferId was scanned twice with '
         'different content.',
       );

  final String transferId;
  final int frameIndex;
}

final class TransferLengthMismatchException extends TransferProtocolException {
  TransferLengthMismatchException({
    required this.expected,
    required this.actual,
  }) : super(
         'Reassembled byte length mismatch: expected $expected, got $actual.',
       );

  final int expected;
  final int actual;
}

final class TransferHashMismatchException extends TransferProtocolException {
  TransferHashMismatchException({required this.expected, required this.actual})
    : super('Reassembled SHA-256 mismatch: expected $expected, got $actual.');

  final String expected;
  final String actual;
}

String _deriveTransferId({
  required TransferMetadata metadata,
  required int byteLength,
  required String packageHash,
}) {
  final List<int> digest = crypto.sha256
      .convert(
        utf8.encode(
          jsonEncode(<String, Object?>{
            'kind': metadata.kind.wireName,
            'mime': metadata.mimeType,
            'name': metadata.fileName,
            'manifest': metadata.capabilityManifest,
            'version': metadata.capabilityVersion,
            'length': byteLength,
            'hash': packageHash,
          }),
        ),
      )
      .bytes;
  return _encodeBase64Url(digest.sublist(0, 18));
}

TransferPayloadKind _payloadKindFromWire(String value) {
  for (final TransferPayloadKind kind in TransferPayloadKind.values) {
    if (kind.wireName == value) return kind;
  }
  throw MalformedFrameException('Unknown payload kind: $value.');
}

void _validateTransferId(String transferId) {
  if (!_transferIdPattern.hasMatch(transferId)) {
    throw MalformedFrameException(
      'transferId must contain 8 to 64 URL-safe Base64 characters.',
    );
  }
}

int _parseDecimal(String value, String field) {
  if (!_decimalPattern.hasMatch(value)) {
    throw MalformedFrameException('$field is not a canonical decimal integer.');
  }
  final int? parsed = int.tryParse(value);
  if (parsed == null) {
    throw MalformedFrameException('$field is outside the supported int range.');
  }
  return parsed;
}

int _parseCrc32(String value) {
  if (!_crc32Pattern.hasMatch(value)) {
    throw MalformedFrameException(
      'CRC32 must be exactly 8 hexadecimal digits.',
    );
  }
  return int.parse(value, radix: 16);
}

String _encodeUtf8Token(String value) => _encodeBase64Url(utf8.encode(value));

String _decodeUtf8Token(String value, String field) {
  try {
    return utf8.decode(_decodeBase64Url(value, field));
  } on FormatException catch (error) {
    throw MalformedFrameException('$field is not valid UTF-8.', cause: error);
  }
}

String _encodeBase64Url(List<int> bytes) =>
    base64Url.encode(bytes).replaceAll('=', '');

Uint8List _decodeBase64Url(String value, String field) {
  if (!_base64UrlPattern.hasMatch(value) || value.length % 4 == 1) {
    throw MalformedFrameException('$field is not unpadded URL-safe Base64.');
  }
  final int padding = (4 - value.length % 4) % 4;
  try {
    final Uint8List decoded = base64Url.decode('$value${'=' * padding}');
    if (_encodeBase64Url(decoded) != value) {
      throw const FormatException('Non-canonical Base64 encoding.');
    }
    return decoded;
  } on FormatException catch (error) {
    throw MalformedFrameException(
      '$field is not canonical URL-safe Base64.',
      cause: error,
    );
  }
}

void _validateByteList(List<int> bytes, String field) {
  for (var index = 0; index < bytes.length; index++) {
    final int value = bytes[index];
    if (value < 0 || value > 255) {
      throw ArgumentError.value(
        value,
        '$field[$index]',
        'Byte values must be between 0 and 255.',
      );
    }
  }
}

bool _bytesEqual(List<int>? first, List<int>? second) {
  if (identical(first, second)) return true;
  if (first == null || second == null || first.length != second.length) {
    return false;
  }
  for (var index = 0; index < first.length; index++) {
    if (first[index] != second[index]) return false;
  }
  return true;
}

Object? _deepFreezeJson(Object? value) {
  if (value is Map<String, dynamic>) {
    return UnmodifiableMapView<String, dynamic>(<String, dynamic>{
      for (final MapEntry<String, dynamic> entry in value.entries)
        entry.key: _deepFreezeJson(entry.value),
    });
  }
  if (value is List<dynamic>) {
    return List<dynamic>.unmodifiable(value.map<Object?>(_deepFreezeJson));
  }
  return value;
}
