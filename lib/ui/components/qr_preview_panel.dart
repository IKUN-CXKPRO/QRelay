import 'package:flutter/material.dart';

import '../theme.dart';
import 'panel.dart';

enum QrxPreviewStatus { idle, preparing, broadcasting, paused, complete, error }

class QrxPreviewPanel extends StatelessWidget {
  const QrxPreviewPanel({
    super.key,
    this.preview,
    this.status = QrxPreviewStatus.idle,
    this.title = 'QR broadcast',
    this.subtitle,
    this.statusLabel,
    this.emptyLabel = 'Choose data to generate QR frames',
    this.frameIndex,
    this.frameCount,
    this.frameLabel = 'Frame',
    this.semanticLabel = 'QR code preview',
  });

  /// The real QR renderer. The panel preserves the themed quiet zone.
  final Widget? preview;
  final QrxPreviewStatus status;
  final String title;
  final String? subtitle;
  final String? statusLabel;
  final String emptyLabel;
  final int? frameIndex;
  final int? frameCount;
  final String frameLabel;
  final String semanticLabel;

  @override
  Widget build(BuildContext context) {
    final frameProgress = _frameProgress;
    final palette = context.qrxPalette;

    return QrxPanel(
      title: title,
      subtitle: subtitle,
      leadingIcon: Icons.qr_code_2_rounded,
      trailing: QrxStatusBadge(
        label: statusLabel ?? _defaultStatusLabel(status),
        tone: _toneFor(status),
        icon: _iconFor(status),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Semantics(
            image: preview != null,
            label: semanticLabel,
            child: AspectRatio(
              aspectRatio: 1,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: palette.qrCanvas,
                  border: Border.all(color: palette.borderStrong),
                  borderRadius: QrxRadii.medium,
                ),
                child: Padding(
                  padding: const EdgeInsets.all(QrxSpacing.sm),
                  child: ClipRRect(
                    borderRadius: QrxRadii.small,
                    child: preview ?? _EmptyQrPreview(label: emptyLabel),
                  ),
                ),
              ),
            ),
          ),
          if (frameIndex != null || frameCount != null) ...[
            const SizedBox(height: QrxSpacing.md),
            Row(
              children: [
                const Icon(Icons.layers_outlined, size: 16),
                const SizedBox(width: QrxSpacing.xs),
                Expanded(
                  child: Text(
                    _frameText,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(
                      context,
                    ).textTheme.bodySmall?.copyWith(color: palette.inkMuted),
                  ),
                ),
                if (frameProgress != null)
                  Text(
                    '${(frameProgress * 100).round()}%',
                    style: Theme.of(context).textTheme.labelMedium,
                  ),
              ],
            ),
            if (frameProgress != null) ...[
              const SizedBox(height: QrxSpacing.xs),
              ClipRRect(
                borderRadius: QrxRadii.small,
                child: LinearProgressIndicator(value: frameProgress),
              ),
            ],
          ],
        ],
      ),
    );
  }

  double? get _frameProgress {
    if (frameIndex == null || frameCount == null || frameCount! <= 0) {
      return null;
    }
    return (frameIndex! / frameCount!).clamp(0.0, 1.0);
  }

  String get _frameText {
    final index = frameIndex?.toString() ?? '-';
    final count = frameCount?.toString() ?? '-';
    return '$frameLabel $index / $count';
  }
}

class _EmptyQrPreview extends StatelessWidget {
  const _EmptyQrPreview({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final QrxPalette palette = context.qrxPalette;
    return ColoredBox(
      color: palette.qrCanvas,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(QrxSpacing.lg),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.qr_code_2_rounded,
                size: 48,
                color: palette.qrModule.withValues(alpha: 0.48),
              ),
              const SizedBox(height: QrxSpacing.sm),
              Text(
                label,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: palette.qrModule.withValues(alpha: 0.68),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

QrxStatusTone _toneFor(QrxPreviewStatus status) => switch (status) {
  QrxPreviewStatus.idle => QrxStatusTone.neutral,
  QrxPreviewStatus.preparing => QrxStatusTone.warning,
  QrxPreviewStatus.broadcasting => QrxStatusTone.signal,
  QrxPreviewStatus.paused => QrxStatusTone.warning,
  QrxPreviewStatus.complete => QrxStatusTone.success,
  QrxPreviewStatus.error => QrxStatusTone.danger,
};

IconData _iconFor(QrxPreviewStatus status) => switch (status) {
  QrxPreviewStatus.idle => Icons.circle_outlined,
  QrxPreviewStatus.preparing => Icons.hourglass_top_rounded,
  QrxPreviewStatus.broadcasting => Icons.wifi_tethering_rounded,
  QrxPreviewStatus.paused => Icons.pause_rounded,
  QrxPreviewStatus.complete => Icons.check_circle_outline_rounded,
  QrxPreviewStatus.error => Icons.error_outline_rounded,
};

String _defaultStatusLabel(QrxPreviewStatus status) => switch (status) {
  QrxPreviewStatus.idle => 'Idle',
  QrxPreviewStatus.preparing => 'Preparing',
  QrxPreviewStatus.broadcasting => 'Broadcasting',
  QrxPreviewStatus.paused => 'Paused',
  QrxPreviewStatus.complete => 'Complete',
  QrxPreviewStatus.error => 'Error',
};
