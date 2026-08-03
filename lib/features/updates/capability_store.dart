import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/transfer_protocol.dart';

const String capabilitySchema = 'qrelay.capability/1';

class InstalledCapabilityPack {
  const InstalledCapabilityPack({
    required this.id,
    required this.name,
    required this.version,
    required this.publisher,
    required this.quickMessages,
    required this.notice,
    required this.sha256,
    required this.trustStatus,
    required this.installedAt,
  });

  final String id;
  final String name;
  final String version;
  final String publisher;
  final List<String> quickMessages;
  final String? notice;
  final String sha256;
  final TransferTrustStatus trustStatus;
  final DateTime installedAt;

  bool get requiresRiskWarning => trustStatus != TransferTrustStatus.trusted;

  Map<String, Object?> toJson() => <String, Object?>{
    'id': id,
    'name': name,
    'version': version,
    'publisher': publisher,
    'quickMessages': quickMessages,
    'notice': notice,
    'sha256': sha256,
    'trustStatus': trustStatus.name,
    'installedAt': installedAt.toUtc().toIso8601String(),
  };

  factory InstalledCapabilityPack.fromJson(Map<String, dynamic> json) {
    return InstalledCapabilityPack(
      id: json['id'] as String,
      name: json['name'] as String,
      version: json['version'] as String,
      publisher: json['publisher'] as String,
      quickMessages: List<String>.unmodifiable(
        (json['quickMessages'] as List<dynamic>).cast<String>(),
      ),
      notice: json['notice'] as String?,
      sha256: json['sha256'] as String,
      trustStatus: TransferTrustStatus.values.byName(
        json['trustStatus'] as String,
      ),
      installedAt: DateTime.parse(json['installedAt'] as String),
    );
  }
}

class CapabilityStore extends ChangeNotifier {
  static const String _storageKey = 'qrelay.installedCapability.v1';

  InstalledCapabilityPack? _installed;

  InstalledCapabilityPack? get installed => _installed;

  Future<void> load() async {
    final SharedPreferences preferences = await SharedPreferences.getInstance();
    final String? stored = preferences.getString(_storageKey);
    if (stored == null) return;
    try {
      final Object? decoded = jsonDecode(stored);
      if (decoded is Map<String, dynamic>) {
        _installed = InstalledCapabilityPack.fromJson(decoded);
      }
    } on Object {
      await preferences.remove(_storageKey);
      _installed = null;
    }
  }

  Future<InstalledCapabilityPack> install(
    CompletedTransfer transfer, {
    required bool allowUntrusted,
  }) async {
    if (transfer.metadata.kind != TransferPayloadKind.capabilityPack) {
      throw const FormatException('接收到的内容不是能力包。');
    }
    if (transfer.trustStatus == TransferTrustStatus.modified) {
      throw const FormatException('能力包校验失败，已阻止安装。');
    }
    if (transfer.trustStatus != TransferTrustStatus.trusted &&
        !allowUntrusted) {
      throw const FormatException('未确认风险，不能安装未验证能力包。');
    }

    final Map<String, dynamic> payload = transfer.decodeCapabilityPack();
    final InstalledCapabilityPack pack = _validateAndCreate(
      payload,
      sha256: transfer.sha256,
      trustStatus: transfer.trustStatus,
    );
    final SharedPreferences preferences = await SharedPreferences.getInstance();
    await preferences.setString(_storageKey, jsonEncode(pack.toJson()));
    _installed = pack;
    notifyListeners();
    return pack;
  }

  Future<void> remove() async {
    final SharedPreferences preferences = await SharedPreferences.getInstance();
    await preferences.remove(_storageKey);
    _installed = null;
    notifyListeners();
  }

  InstalledCapabilityPack _validateAndCreate(
    Map<String, dynamic> payload, {
    required String sha256,
    required TransferTrustStatus trustStatus,
  }) {
    const Set<String> allowedRootKeys = <String>{
      'schema',
      'id',
      'name',
      'version',
      'publisher',
      'content',
    };
    const Set<String> allowedContentKeys = <String>{'quickMessages', 'notice'};
    _rejectUnknownKeys(payload, allowedRootKeys, '能力包');

    if (payload['schema'] != capabilitySchema) {
      throw const FormatException('不支持的能力包 schema。');
    }
    final String id = _boundedString(payload['id'], 'id', 64);
    if (!RegExp(r'^[a-z0-9][a-z0-9._-]*$').hasMatch(id)) {
      throw const FormatException('能力包 id 格式无效。');
    }
    final String name = _boundedString(payload['name'], 'name', 80);
    final String version = _boundedString(payload['version'], 'version', 32);
    final String publisher = _boundedString(
      payload['publisher'],
      'publisher',
      80,
    );
    final Object? rawContent = payload['content'];
    if (rawContent is! Map<String, dynamic>) {
      throw const FormatException('能力包 content 必须是对象。');
    }
    _rejectUnknownKeys(rawContent, allowedContentKeys, 'content');

    final Object? rawMessages = rawContent['quickMessages'];
    final List<String> quickMessages = <String>[];
    if (rawMessages != null) {
      if (rawMessages is! List<dynamic> || rawMessages.length > 12) {
        throw const FormatException('quickMessages 必须是最多 12 项的数组。');
      }
      for (final Object? value in rawMessages) {
        quickMessages.add(_boundedString(value, 'quickMessages', 280));
      }
    }

    final Object? rawNotice = rawContent['notice'];
    final String? notice = rawNotice == null
        ? null
        : _boundedString(rawNotice, 'notice', 400);

    return InstalledCapabilityPack(
      id: id,
      name: name,
      version: version,
      publisher: publisher,
      quickMessages: List<String>.unmodifiable(quickMessages),
      notice: notice,
      sha256: sha256,
      trustStatus: trustStatus,
      installedAt: DateTime.now(),
    );
  }

  void _rejectUnknownKeys(
    Map<String, dynamic> json,
    Set<String> allowed,
    String location,
  ) {
    final List<String> unknown = json.keys
        .where((String key) => !allowed.contains(key))
        .toList(growable: false);
    if (unknown.isNotEmpty) {
      throw FormatException('$location 包含不允许的字段：${unknown.join(', ')}');
    }
  }

  String _boundedString(Object? value, String field, int maxLength) {
    if (value is! String || value.trim().isEmpty || value.length > maxLength) {
      throw FormatException('$field 必须是 1-$maxLength 个字符的文本。');
    }
    return value.trim();
  }
}
