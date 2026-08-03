import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../core/transfer_protocol.dart';
import '../../ui/ui.dart';
import '../updates/capability_store.dart';

enum SendSource { text, file, capability }

typedef QrxOpenFile =
    Future<XFile?> Function({List<XTypeGroup> acceptedTypeGroups});

const List<XTypeGroup> _capabilityFileTypes = <XTypeGroup>[
  XTypeGroup(
    label: 'QRelay 能力包',
    extensions: <String>['json', 'qrelay'],
    mimeTypes: <String>[
      'application/json',
      'application/vnd.qrelay.capability+json',
    ],
    uniformTypeIdentifiers: <String>['public.json'],
  ),
];

class SendScreen extends StatefulWidget {
  const SendScreen({
    required this.capabilityStore,
    this.openLocalFile,
    super.key,
  });

  final CapabilityStore capabilityStore;
  final QrxOpenFile? openLocalFile;

  @override
  State<SendScreen> createState() => _SendScreenState();
}

class _SendScreenState extends State<SendScreen> {
  static const int _largeTransferFrameThreshold = 2000;
  static const int _maximumInputBytes = 64 * 1024 * 1024;

  final TextEditingController _textController = TextEditingController();
  SendSource _source = SendSource.text;
  XFile? _selectedFile;
  Uint8List? _selectedFileBytes;
  EncodedTransfer? _transfer;
  Timer? _frameTimer;
  int _frameIndex = 0;
  bool _paused = false;
  bool _fileSelectionBusy = false;
  bool _readingSelectedFile = false;
  int _fileSelectionRequest = 0;
  int _frameIntervalMs = 520;
  String? _error;

  @override
  void dispose() {
    _frameTimer?.cancel();
    _textController.dispose();
    super.dispose();
  }

  Future<void> _pickFile() async {
    if (_fileSelectionBusy) return;
    final SendSource source = _source;
    final int request = ++_fileSelectionRequest;
    XFile? file;
    setState(() {
      _fileSelectionBusy = true;
      _readingSelectedFile = false;
    });

    try {
      file = await (widget.openLocalFile ?? openFile)(
        acceptedTypeGroups: source == SendSource.capability
            ? _capabilityFileTypes
            : const <XTypeGroup>[],
      );
      if (!_isCurrentFileSelection(request, source)) return;
      if (file == null) {
        setState(() => _fileSelectionBusy = false);
        return;
      }

      _frameTimer?.cancel();
      // Show the selected name before reading the whole payload, which can be
      // noticeably slow for browser-backed files.
      setState(() {
        _selectedFile = file;
        _selectedFileBytes = null;
        _transfer = null;
        _frameIndex = 0;
        _paused = false;
        _readingSelectedFile = true;
        _error = null;
      });

      final int length = await file.length();
      if (!_isCurrentFileSelection(request, source)) return;
      if (length > _maximumInputBytes) {
        setState(() {
          _fileSelectionBusy = false;
          _readingSelectedFile = false;
          _error = '当前版本单次最多读取 64 MiB，请使用更小文件或差分更新包。';
        });
        return;
      }

      final Uint8List bytes = await file.readAsBytes();
      if (!_isCurrentFileSelection(request, source)) return;
      if (bytes.length > _maximumInputBytes) {
        setState(() {
          _fileSelectionBusy = false;
          _readingSelectedFile = false;
          _error = '读取到的文件超过 64 MiB 本地安全限制。';
        });
        return;
      }
      setState(() {
        _selectedFileBytes = bytes;
        _fileSelectionBusy = false;
        _readingSelectedFile = false;
      });
    } on Object catch (error) {
      if (!_isCurrentFileSelection(request, source)) return;
      setState(() {
        _fileSelectionBusy = false;
        _readingSelectedFile = false;
        _error = file == null
            ? '无法打开文件选择器：${_fileSelectionError(error)}'
            : '无法读取“${file.name}”：${_fileSelectionError(error)}';
      });
    }
  }

  bool _isCurrentFileSelection(int request, SendSource source) {
    return mounted && request == _fileSelectionRequest && source == _source;
  }

  void _setSource(SendSource source) {
    _frameTimer?.cancel();
    setState(() {
      _fileSelectionRequest++;
      _source = source;
      _selectedFile = null;
      _selectedFileBytes = null;
      _transfer = null;
      _frameIndex = 0;
      _paused = false;
      _fileSelectionBusy = false;
      _readingSelectedFile = false;
      _error = null;
    });
  }

  void _generate() {
    _frameTimer?.cancel();
    try {
      final EncodedTransfer transfer = switch (_source) {
        SendSource.text => _encodeText(),
        SendSource.file => _encodeFile(),
        SendSource.capability => _encodeCapability(),
      };
      setState(() {
        _transfer = transfer;
        _frameIndex = 0;
        _paused = false;
        _error = null;
      });
      _startFrameTimer();
    } on Object catch (error) {
      setState(() => _error = _friendlyError(error));
    }
  }

  EncodedTransfer _encodeText() {
    final String text = _textController.text;
    if (text.trim().isEmpty) {
      throw const FormatException('请输入需要传输的文字。');
    }
    return TransferEncoder.encodeText(text);
  }

  EncodedTransfer _encodeFile() {
    final XFile? file = _selectedFile;
    final Uint8List? bytes = _selectedFileBytes;
    if (file == null || bytes == null) {
      throw const FormatException('请选择一个可读取的本地文件。');
    }
    return TransferEncoder.encodeFile(
      bytes,
      fileName: file.name,
      mimeType: file.mimeType ?? _mimeTypeFor(_extensionOf(file.name)),
    );
  }

  EncodedTransfer _encodeCapability() {
    final XFile? file = _selectedFile;
    final Uint8List? bytes = _selectedFileBytes;
    if (file == null || bytes == null) {
      throw const FormatException('请选择一个能力包 JSON 文件。');
    }
    final Object? decoded = jsonDecode(utf8.decode(bytes));
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('能力包顶层必须是 JSON 对象。');
    }
    if (decoded['schema'] != capabilitySchema) {
      throw FormatException('能力包 schema 必须为 $capabilitySchema。');
    }
    final String manifest = decoded['id'] is String
        ? decoded['id'] as String
        : 'local.capability';
    final String version = decoded['version'] is String
        ? decoded['version'] as String
        : '0.0.0';
    return TransferEncoder.encodeCapabilityPack(
      decoded.cast<String, Object?>(),
      manifest: manifest,
      version: version,
    );
  }

  void _startFrameTimer() {
    _frameTimer?.cancel();
    final EncodedTransfer? transfer = _transfer;
    if (_paused || transfer == null || transfer.frames.length <= 1) return;
    _frameTimer = Timer.periodic(Duration(milliseconds: _frameIntervalMs), (_) {
      if (!mounted) return;
      setState(() {
        _frameIndex = (_frameIndex + 1) % transfer.frames.length;
      });
    });
  }

  void _togglePause() {
    setState(() => _paused = !_paused);
    if (_paused) {
      _frameTimer?.cancel();
    } else {
      _startFrameTimer();
    }
  }

  void _stepFrame(int delta) {
    final EncodedTransfer? transfer = _transfer;
    if (transfer == null) return;
    _frameTimer?.cancel();
    setState(() {
      _paused = true;
      _frameIndex = (_frameIndex + delta) % transfer.frames.length;
      if (_frameIndex < 0) _frameIndex += transfer.frames.length;
    });
  }

  void _changeSpeed(double value) {
    setState(() => _frameIntervalMs = value.round());
    _startFrameTimer();
  }

  void _useQuickMessage(String message) {
    _textController.text = message;
    _setSource(SendSource.text);
  }

  @override
  Widget build(BuildContext context) {
    final EncodedTransfer? transfer = _transfer;
    final QrxPalette palette = context.qrxPalette;
    return QrxResponsiveWorkspace(
      breakpoint: 920,
      secondaryWidth: 400,
      primary: QrxPane(
        children: <Widget>[
          _buildComposer(context),
          if (_error != null) _buildError(context),
          if (transfer != null) _buildBroadcastControls(context, transfer),
        ],
      ),
      secondary: QrxPreviewPanel(
        title: '动态二维码',
        subtitle: transfer == null ? '等待生成' : _transferSummary(transfer),
        status: transfer == null
            ? QrxPreviewStatus.idle
            : _paused
            ? QrxPreviewStatus.paused
            : QrxPreviewStatus.broadcasting,
        statusLabel: transfer == null
            ? '空闲'
            : _paused
            ? '已暂停'
            : '正在广播',
        emptyLabel: '选择文字、文件或能力包',
        frameIndex: transfer == null ? null : _frameIndex + 1,
        frameCount: transfer?.frames.length,
        frameLabel: '帧',
        preview: transfer == null
            ? null
            : QrImageView(
                key: ValueKey<(String, Brightness)>((
                  transfer.frames[_frameIndex],
                  palette.brightness,
                )),
                data: transfer.frames[_frameIndex],
                version: QrVersions.auto,
                errorCorrectionLevel: QrErrorCorrectLevel.M,
                gapless: true,
                backgroundColor: palette.qrCanvas,
                eyeStyle: QrEyeStyle(
                  eyeShape: QrEyeShape.square,
                  color: palette.qrModule,
                ),
                dataModuleStyle: QrDataModuleStyle(
                  dataModuleShape: QrDataModuleShape.square,
                  color: palette.qrModule,
                ),
              ),
      ),
    );
  }

  Widget _buildComposer(BuildContext context) {
    final InstalledCapabilityPack? installed = widget.capabilityStore.installed;
    return QrxPanel(
      title: '发送内容',
      subtitle: '所有数据只编码到屏幕上的二维码',
      leadingIcon: Icons.outbox_outlined,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          SegmentedButton<SendSource>(
            showSelectedIcon: false,
            segments: const <ButtonSegment<SendSource>>[
              ButtonSegment<SendSource>(
                value: SendSource.text,
                icon: Icon(Icons.notes_rounded),
                label: Text('文字'),
              ),
              ButtonSegment<SendSource>(
                value: SendSource.file,
                icon: Icon(Icons.description_outlined),
                label: Text('文件'),
              ),
              ButtonSegment<SendSource>(
                value: SendSource.capability,
                icon: Icon(Icons.extension_outlined),
                label: Text('能力包'),
              ),
            ],
            selected: <SendSource>{_source},
            onSelectionChanged: (Set<SendSource> value) {
              if (value.isNotEmpty) _setSource(value.first);
            },
          ),
          const SizedBox(height: QrxSpacing.md),
          if (_source == SendSource.text) ...<Widget>[
            TextField(
              controller: _textController,
              minLines: 7,
              maxLines: 14,
              maxLength: 200000,
              decoration: const InputDecoration(
                labelText: '传输文字',
                hintText: '输入或粘贴内容',
                alignLabelWithHint: true,
              ),
            ),
            if (installed != null && installed.quickMessages.isNotEmpty) ...[
              const SizedBox(height: QrxSpacing.sm),
              DropdownButtonFormField<String>(
                decoration: InputDecoration(
                  labelText: '${installed.name} 快捷文本',
                  prefixIcon: const Icon(Icons.bolt_outlined),
                ),
                items: <DropdownMenuItem<String>>[
                  for (final String message in installed.quickMessages)
                    DropdownMenuItem<String>(
                      value: message,
                      child: Text(
                        message,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                onChanged: (String? value) {
                  if (value != null) _useQuickMessage(value);
                },
              ),
            ],
          ] else
            _FileSelection(
              file: _selectedFile,
              byteLength: _selectedFileBytes?.length,
              capability: _source == SendSource.capability,
              loading: _fileSelectionBusy,
              reading: _readingSelectedFile,
              onPick: _pickFile,
            ),
          const SizedBox(height: QrxSpacing.md),
          Align(
            alignment: Alignment.centerRight,
            child: FilledButton.icon(
              onPressed: _fileSelectionBusy ? null : _generate,
              icon: const Icon(Icons.qr_code_2_rounded),
              label: const Text('生成二维码'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBroadcastControls(
    BuildContext context,
    EncodedTransfer transfer,
  ) {
    final bool large = transfer.frames.length > _largeTransferFrameThreshold;
    return QrxPanel(
      title: '播放控制',
      subtitle: large ? '帧数较多，二维码通道不适合大型安装包' : '接收端可以从循环中的任意位置开始扫描',
      leadingIcon: Icons.tune_rounded,
      trailing: large
          ? const QrxStatusBadge(
              label: '大传输',
              tone: QrxStatusTone.warning,
              icon: Icons.warning_amber_rounded,
            )
          : null,
      child: Column(
        children: <Widget>[
          Row(
            children: <Widget>[
              IconButton(
                onPressed: () => _stepFrame(-1),
                tooltip: '上一帧',
                icon: const Icon(Icons.skip_previous_rounded),
              ),
              const SizedBox(width: QrxSpacing.xs),
              FilledButton.icon(
                onPressed: _togglePause,
                icon: Icon(
                  _paused ? Icons.play_arrow_rounded : Icons.pause_rounded,
                ),
                label: Text(_paused ? '继续' : '暂停'),
              ),
              const SizedBox(width: QrxSpacing.xs),
              IconButton(
                onPressed: () => _stepFrame(1),
                tooltip: '下一帧',
                icon: const Icon(Icons.skip_next_rounded),
              ),
              const Spacer(),
              Text(
                '${_frameIntervalMs}ms',
                style: Theme.of(context).textTheme.labelMedium,
              ),
            ],
          ),
          Slider(
            value: _frameIntervalMs.toDouble(),
            min: 280,
            max: 1200,
            divisions: 23,
            label: '${_frameIntervalMs}ms',
            onChanged: _changeSpeed,
          ),
        ],
      ),
    );
  }

  Widget _buildError(BuildContext context) {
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
        ],
      ),
    );
  }

  String _transferSummary(EncodedTransfer transfer) {
    return '${_formatBytes(transfer.byteLength)} · ${transfer.frames.length} 帧';
  }

  String _friendlyError(Object error) {
    if (error is FormatException) return error.message.toString();
    return '无法生成二维码：$error';
  }
}

class _FileSelection extends StatelessWidget {
  const _FileSelection({
    required this.file,
    required this.byteLength,
    required this.capability,
    required this.loading,
    required this.reading,
    required this.onPick,
  });

  final XFile? file;
  final int? byteLength;
  final bool capability;
  final bool loading;
  final bool reading;
  final VoidCallback onPick;

  @override
  Widget build(BuildContext context) {
    final QrxPalette palette = context.qrxPalette;
    return Container(
      constraints: const BoxConstraints(minHeight: 168),
      padding: const EdgeInsets.all(QrxSpacing.lg),
      decoration: BoxDecoration(
        color: palette.surfaceMuted,
        border: Border.all(color: palette.border),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: <Widget>[
          Icon(
            capability ? Icons.extension_outlined : Icons.description_outlined,
            size: 36,
            color: palette.inkMuted,
          ),
          const SizedBox(height: QrxSpacing.sm),
          Text(
            file?.name ?? (capability ? '选择 .json / .qrelay 能力包' : '选择本地文件'),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          if (file != null && byteLength != null) ...<Widget>[
            const SizedBox(height: QrxSpacing.xs),
            Text(
              _formatBytes(byteLength!),
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: palette.inkMuted),
            ),
          ],
          if (loading) ...<Widget>[
            const SizedBox(height: QrxSpacing.xs),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                const SizedBox.square(
                  dimension: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
                const SizedBox(width: QrxSpacing.xs),
                Text(
                  reading ? '正在读取文件' : '等待系统文件选择器',
                  style: Theme.of(
                    context,
                  ).textTheme.bodySmall?.copyWith(color: palette.inkMuted),
                ),
              ],
            ),
          ],
          const SizedBox(height: QrxSpacing.md),
          OutlinedButton.icon(
            onPressed: loading ? null : onPick,
            icon: const Icon(Icons.folder_open_rounded),
            label: Text(file == null ? '选择文件' : '重新选择'),
          ),
        ],
      ),
    );
  }
}

String _formatBytes(int bytes) {
  if (bytes < 1024) return '$bytes B';
  final double kib = bytes / 1024;
  if (kib < 1024) return '${kib.toStringAsFixed(kib < 10 ? 1 : 0)} KiB';
  final double mib = kib / 1024;
  return '${mib.toStringAsFixed(mib < 10 ? 1 : 0)} MiB';
}

String _mimeTypeFor(String? extension) {
  return switch (extension?.toLowerCase()) {
    'txt' || 'md' || 'csv' => 'text/plain',
    'json' => 'application/json',
    'pdf' => 'application/pdf',
    'png' => 'image/png',
    'jpg' || 'jpeg' => 'image/jpeg',
    'apk' => 'application/vnd.android.package-archive',
    'zip' => 'application/zip',
    _ => 'application/octet-stream',
  };
}

String? _extensionOf(String fileName) {
  final int index = fileName.lastIndexOf('.');
  if (index < 0 || index == fileName.length - 1) return null;
  return fileName.substring(index + 1);
}

String _fileSelectionError(Object error) {
  final String message = error.toString().trim();
  if (message.isEmpty) return '未知本地错误';
  return message
      .replaceFirst(RegExp(r'^(Exception|FileSystemException):\s*'), '')
      .trim();
}
