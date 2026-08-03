import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:open_filex/open_filex.dart';

import '../../core/file_safety.dart';
import '../../core/transfer_protocol.dart';
import '../../ui/ui.dart';
import '../updates/capability_store.dart';
import 'received_file_saver.dart';

class ReceiveScreen extends StatefulWidget {
  const ReceiveScreen({required this.capabilityStore, super.key});

  final CapabilityStore capabilityStore;

  @override
  State<ReceiveScreen> createState() => _ReceiveScreenState();
}

class _ReceiveScreenState extends State<ReceiveScreen> {
  static const int _maximumReceiveBytes = 64 * 1024 * 1024;
  static const int _maximumReceiveFrames = 150000;
  static const int _maximumWireCharacters = 8192;
  static const ReceivedFileSaver _fileSaver = ReceivedFileSaver();

  late TransferReceiver _receiver;
  late final MobileScannerController _scannerController;
  final TextEditingController _manualFrameController = TextEditingController();

  TransferProgress? _progress;
  CompletedTransfer? _completed;
  bool _cameraRunning = false;
  bool _cameraStarting = false;
  String? _error;

  bool get _supportsLiveCamera {
    if (kIsWeb) return true;
    return switch (defaultTargetPlatform) {
      TargetPlatform.android ||
      TargetPlatform.iOS ||
      TargetPlatform.macOS => true,
      _ => false,
    };
  }

  @override
  void initState() {
    super.initState();
    _receiver = TransferReceiver();
    _scannerController = MobileScannerController(
      autoStart: false,
      formats: const <BarcodeFormat>[BarcodeFormat.qrCode],
      detectionSpeed: DetectionSpeed.normal,
      detectionTimeoutMs: 180,
      facing: CameraFacing.back,
      autoZoom: true,
    );
  }

  @override
  void dispose() {
    unawaited(_scannerController.dispose());
    _manualFrameController.dispose();
    super.dispose();
  }

  Future<void> _toggleCamera() async {
    if (_cameraStarting || !_supportsLiveCamera) return;
    setState(() {
      _cameraStarting = true;
      _error = null;
    });
    try {
      if (_cameraRunning) {
        await _scannerController.stop();
      } else {
        await _scannerController.start();
      }
      if (!mounted) return;
      setState(() => _cameraRunning = !_cameraRunning);
    } on MobileScannerException catch (error) {
      if (!mounted) return;
      setState(() => _error = _scannerErrorMessage(error));
    } finally {
      if (mounted) setState(() => _cameraStarting = false);
    }
  }

  void _onDetect(BarcodeCapture capture) {
    for (final Barcode barcode in capture.barcodes) {
      final String? value = barcode.rawValue;
      if (value != null && value.startsWith('QRTX|')) {
        _acceptFrame(value);
        return;
      }
    }
  }

  void _acceptManualFrame() {
    final String frame = _manualFrameController.text.trim();
    if (frame.isEmpty) return;
    _acceptFrame(frame);
  }

  void _acceptFrame(String frame) {
    if (_completed != null) return;
    try {
      if (frame.length > _maximumWireCharacters) {
        throw const FormatException('二维码帧超过本地安全限制。');
      }
      final TransferFrame parsed = TransferFrame.parse(frame);
      if (parsed.byteLength > _maximumReceiveBytes ||
          parsed.totalFrames > _maximumReceiveFrames) {
        throw const FormatException('传输超过 64 MiB 或 150000 帧的本地安全限制。');
      }
      final TransferProgress progress = _receiver.addFrame(parsed);
      setState(() {
        _progress = progress;
        _completed = progress.completedTransfer;
        _error = null;
        if (!progress.duplicate) _manualFrameController.clear();
      });
      if (progress.isComplete && _cameraRunning) {
        unawaited(_stopCameraAfterCompletion());
      }
    } on TransferProtocolException catch (error) {
      setState(() => _error = error.message);
    } on FormatException catch (error) {
      setState(() => _error = error.message.toString());
    } on Object catch (error) {
      setState(() => _error = '无法读取二维码帧：$error');
    }
  }

  Future<void> _stopCameraAfterCompletion() async {
    await _scannerController.stop();
    if (mounted) setState(() => _cameraRunning = false);
  }

  void _reset() {
    setState(() {
      _receiver = TransferReceiver();
      _progress = null;
      _completed = null;
      _error = null;
      _manualFrameController.clear();
    });
  }

  Future<void> _copyText() async {
    final CompletedTransfer? completed = _completed;
    if (completed == null) return;
    await Clipboard.setData(ClipboardData(text: completed.decodeText()));
    if (mounted) _showSnack('文字已复制');
  }

  Future<void> _saveFile({bool openAfterSave = false}) async {
    final CompletedTransfer? completed = _completed;
    if (completed == null) return;
    final String fileName = safeReceivedFileName(completed.metadata.fileName);
    try {
      final ReceivedFileSaveResult result = await _fileSaver.save(
        fileName: fileName,
        bytes: completed.bytes,
        mimeType: completed.metadata.mimeType,
      );
      if (result.cancelled) return;
      if (!mounted) return;
      _showSnack(
        result.browserDownload
            ? '已交给浏览器下载：${result.fileName}'
            : '已保存到 ${result.path}',
      );
      final String? path = result.path;
      if (openAfterSave && !kIsWeb && path != null) {
        final OpenResult openResult = await OpenFilex.open(
          path,
          type: completed.metadata.mimeType,
        );
        if (mounted && openResult.type != ResultType.done) {
          setState(() => _error = '文件已保存，但无法交给系统安装：${openResult.message}');
        }
      }
    } on ReceivedFileSaveException catch (error) {
      if (mounted) setState(() => _error = '保存失败：${error.message}');
    } on Object catch (error) {
      if (mounted) setState(() => _error = '保存失败：$error');
    }
  }

  Future<void> _offerCapabilityInstall() async {
    final CompletedTransfer? completed = _completed;
    if (completed == null ||
        completed.metadata.kind != TransferPayloadKind.capabilityPack) {
      return;
    }
    final Map<String, dynamic> payload;
    try {
      payload = completed.decodeCapabilityPack();
    } on Object catch (error) {
      setState(() => _error = '能力包内容无效：$error');
      return;
    }
    final QrxCapabilityTrust trust = _uiTrust(completed.trustStatus);
    if (completed.trustStatus == TransferTrustStatus.modified) return;

    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext dialogContext) {
        return QrxCapabilityInstallDialog(
          packName: payload['name']?.toString() ?? '未命名能力包',
          version: payload['version']?.toString() ?? '0.0.0',
          publisher: payload['publisher']?.toString(),
          trust: trust,
          permissions: const <String>['添加快捷文本', '显示本地公告'],
          onCancel: () => Navigator.of(dialogContext).pop(),
          onInstall: () {
            Navigator.of(dialogContext).pop();
            unawaited(_installCapability(completed));
          },
        );
      },
    );
  }

  Future<void> _installCapability(CompletedTransfer completed) async {
    try {
      final InstalledCapabilityPack pack = await widget.capabilityStore.install(
        completed,
        allowUntrusted: true,
      );
      if (mounted) _showSnack('${pack.name} 已安装');
    } on Object catch (error) {
      if (mounted) setState(() => _error = '安装失败：$error');
    }
  }

  @override
  Widget build(BuildContext context) {
    return QrxResponsiveWorkspace(
      breakpoint: 940,
      secondaryWidth: 390,
      primary: QrxPane(
        children: <Widget>[
          _buildCameraPanel(),
          _buildManualInput(),
          if (_error != null) _buildError(),
        ],
      ),
      secondary: QrxPane(
        children: <Widget>[
          _buildProgressPanel(),
          if (_completed != null) _buildCompletedPanel(_completed!),
        ],
      ),
    );
  }

  Widget _buildCameraPanel() {
    final QrxPalette palette = context.qrxPalette;
    final QrxCameraStatus status = !_supportsLiveCamera
        ? QrxCameraStatus.error
        : _cameraRunning
        ? QrxCameraStatus.scanning
        : QrxCameraStatus.ready;
    return QrxCameraPanel(
      title: '扫码接收',
      subtitle: _supportsLiveCamera ? '相机画面只在本机解码' : '此平台暂不支持实时相机，请使用手动帧入口',
      status: status,
      statusLabel: !_supportsLiveCamera
          ? '平台不支持'
          : _cameraRunning
          ? '扫描中'
          : '已就绪',
      emptyLabel: _cameraStarting ? '正在启动相机' : '点击下方按钮启用相机',
      overlayLabel: _cameraRunning ? '对准动态二维码' : null,
      preview: _supportsLiveCamera && (_cameraRunning || _cameraStarting)
          ? MobileScanner(
              controller: _scannerController,
              onDetect: _onDetect,
              onDetectError: (Object error, StackTrace stackTrace) {
                if (mounted) setState(() => _error = '扫码失败：$error');
              },
              fit: BoxFit.cover,
              tapToFocus: true,
              placeholderBuilder: (_) => ColoredBox(
                color: palette.surface,
                child: Center(
                  child: CircularProgressIndicator(color: palette.success),
                ),
              ),
              errorBuilder: (_, MobileScannerException error) => ColoredBox(
                color: palette.surface,
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(QrxSpacing.lg),
                    child: Text(
                      _scannerErrorMessage(error),
                      textAlign: TextAlign.center,
                      style: TextStyle(color: palette.ink),
                    ),
                  ),
                ),
              ),
            )
          : null,
      onSelectCamera: _supportsLiveCamera ? _toggleCamera : null,
      selectCameraLabel: _cameraStarting
          ? '正在启动'
          : _cameraRunning
          ? '停止相机'
          : '开始扫码',
      onRetry: _supportsLiveCamera ? _toggleCamera : null,
    );
  }

  Widget _buildManualInput() {
    return QrxPanel(
      title: '手动帧入口',
      subtitle: '用于调试或没有可用相机的平台',
      leadingIcon: Icons.terminal_rounded,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: <Widget>[
          Expanded(
            child: TextField(
              controller: _manualFrameController,
              minLines: 2,
              maxLines: 4,
              decoration: const InputDecoration(
                labelText: 'QRTX 帧文本',
                hintText: 'QRTX|1|...',
                alignLabelWithHint: true,
              ),
            ),
          ),
          const SizedBox(width: QrxSpacing.sm),
          IconButton.filled(
            onPressed: _acceptManualFrame,
            tooltip: '导入帧',
            icon: const Icon(Icons.add_rounded),
          ),
        ],
      ),
    );
  }

  Widget _buildProgressPanel() {
    final TransferProgress? progress = _progress;
    final double fraction = progress?.fraction ?? 0;
    final QrxTransferStatus status = _completed != null
        ? QrxTransferStatus.complete
        : progress != null
        ? QrxTransferStatus.active
        : QrxTransferStatus.idle;
    return QrxTransferProgressPanel(
      progress: fraction,
      title: '接收进度',
      itemName: progress?.transferId,
      status: status,
      statusLabel: _completed != null
          ? '校验完成'
          : progress != null
          ? '接收中'
          : '等待',
      transferredLabel: progress == null
          ? null
          : '${_formatBytes(progress.receivedBytes)} / ${_formatBytes(progress.totalBytes)}',
      rateLabel: progress == null
          ? null
          : '${progress.receivedFrames} / ${progress.totalFrames} 帧',
      etaLabel: progress == null || progress.isComplete
          ? null
          : '缺少 ${progress.totalFrames - progress.receivedFrames} 帧',
      onCancel: progress == null ? null : _reset,
    );
  }

  Widget _buildCompletedPanel(CompletedTransfer completed) {
    return switch (completed.metadata.kind) {
      TransferPayloadKind.text => QrxPanel(
        title: '收到文字',
        leadingIcon: Icons.notes_rounded,
        trailing: IconButton(
          onPressed: _copyText,
          tooltip: '复制文字',
          icon: const Icon(Icons.copy_rounded),
        ),
        child: SelectableText(completed.decodeText(allowMalformed: true)),
      ),
      TransferPayloadKind.file => _buildReceivedFile(completed),
      TransferPayloadKind.capabilityPack => _buildReceivedCapability(completed),
    };
  }

  Widget _buildReceivedFile(CompletedTransfer completed) {
    final String name = safeReceivedFileName(completed.metadata.fileName);
    final bool isApk = name.toLowerCase().endsWith('.apk');
    final bool isInstaller = isInstallerFileName(name);
    return QrxPanel(
      title: name,
      subtitle: '${_formatBytes(completed.bytes.length)} · SHA-256 已校验',
      leadingIcon: isApk
          ? Icons.android_rounded
          : isInstaller
          ? Icons.system_update_alt_rounded
          : Icons.description_outlined,
      trailing: const QrxStatusBadge(
        label: '完整',
        tone: QrxStatusTone.success,
        icon: Icons.verified_outlined,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          if (isInstaller) ...<Widget>[
            const QrxCapabilityRiskNotice(trust: QrxCapabilityTrust.unsigned),
            const SizedBox(height: QrxSpacing.md),
          ],
          FilledButton.icon(
            onPressed: () => _saveFile(
              openAfterSave:
                  isApk &&
                  !kIsWeb &&
                  defaultTargetPlatform == TargetPlatform.android,
            ),
            icon: Icon(
              isApk ? Icons.system_update_alt_rounded : Icons.save_alt_rounded,
            ),
            label: Text(
              isApk && defaultTargetPlatform == TargetPlatform.android
                  ? '保存并交给系统安装'
                  : '保存文件',
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildReceivedCapability(CompletedTransfer completed) {
    final Map<String, dynamic>? payload = _decodeCapabilitySafely(completed);
    final QrxCapabilityTrust trust = _uiTrust(completed.trustStatus);
    final bool blocked = completed.trustStatus == TransferTrustStatus.modified;
    return QrxPanel(
      title: payload?['name']?.toString() ?? '能力包',
      subtitle:
          'v${payload?['version'] ?? '0.0.0'} · ${payload?['publisher'] ?? '未知发布者'}',
      leadingIcon: Icons.extension_outlined,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          if (trust != QrxCapabilityTrust.official)
            QrxCapabilityRiskNotice(trust: trust),
          if (trust != QrxCapabilityTrust.official)
            const SizedBox(height: QrxSpacing.md),
          FilledButton.icon(
            onPressed: blocked ? null : _offerCapabilityInstall,
            icon: Icon(
              blocked ? Icons.block_rounded : Icons.download_done_rounded,
            ),
            label: Text(blocked ? '校验失败，已阻止' : '检查并安装'),
          ),
        ],
      ),
    );
  }

  Widget _buildError() {
    final QrxPalette palette = context.qrxPalette;
    return QrxPanel(
      backgroundColor: palette.dangerSoft,
      child: Row(
        children: <Widget>[
          Icon(Icons.error_outline_rounded, color: palette.danger),
          const SizedBox(width: QrxSpacing.sm),
          Expanded(
            child: Text(_error!, style: TextStyle(color: palette.danger)),
          ),
          IconButton(
            onPressed: () => setState(() => _error = null),
            tooltip: '关闭',
            icon: const Icon(Icons.close_rounded),
          ),
        ],
      ),
    );
  }

  void _showSnack(String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }
}

Map<String, dynamic>? _decodeCapabilitySafely(CompletedTransfer transfer) {
  try {
    return transfer.decodeCapabilityPack();
  } on Object {
    return null;
  }
}

QrxCapabilityTrust _uiTrust(TransferTrustStatus trust) => switch (trust) {
  TransferTrustStatus.trusted => QrxCapabilityTrust.official,
  TransferTrustStatus.modified => QrxCapabilityTrust.locallyModified,
  TransferTrustStatus.notApplicable ||
  TransferTrustStatus.untrusted => QrxCapabilityTrust.unsigned,
};

String _scannerErrorMessage(MobileScannerException error) {
  return switch (error.errorCode) {
    MobileScannerErrorCode.permissionDenied => '相机权限被拒绝，请在系统设置中允许后重试。',
    MobileScannerErrorCode.unsupported => '当前设备或浏览器不支持离线实时扫码。',
    _ => '相机不可用：${error.errorCode.name}',
  };
}

String _formatBytes(int bytes) {
  if (bytes < 1024) return '$bytes B';
  final double kib = bytes / 1024;
  if (kib < 1024) return '${kib.toStringAsFixed(kib < 10 ? 1 : 0)} KiB';
  final double mib = kib / 1024;
  return '${mib.toStringAsFixed(mib < 10 ? 1 : 0)} MiB';
}
