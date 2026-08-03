import 'package:flutter/material.dart';

import '../theme.dart';
import 'panel.dart';

const Color _cameraSurface = Color(0xFF181C19);
const Color _cameraForeground = Color(0xFFDDE2DE);
const Color _cameraForegroundMuted = Color(0xFFB7C0B9);

enum QrxCameraStatus { disconnected, ready, scanning, permissionDenied, error }

class QrxCameraPanel extends StatelessWidget {
  const QrxCameraPanel({
    super.key,
    this.preview,
    this.status = QrxCameraStatus.disconnected,
    this.title = 'Camera',
    this.subtitle,
    this.statusLabel,
    this.emptyLabel = 'Select a camera to begin scanning',
    this.overlayLabel,
    this.onSelectCamera,
    this.onRetry,
    this.selectCameraLabel = 'Select camera',
    this.retryLabel = 'Try again',
    this.semanticLabel = 'Camera preview',
  });

  /// The platform camera preview widget supplied by the application layer.
  final Widget? preview;
  final QrxCameraStatus status;
  final String title;
  final String? subtitle;
  final String? statusLabel;
  final String emptyLabel;
  final String? overlayLabel;
  final VoidCallback? onSelectCamera;
  final VoidCallback? onRetry;
  final String selectCameraLabel;
  final String retryLabel;
  final String semanticLabel;

  @override
  Widget build(BuildContext context) {
    final palette = context.qrxPalette;
    final showRetry =
        status == QrxCameraStatus.permissionDenied ||
        status == QrxCameraStatus.error;

    return QrxPanel(
      title: title,
      subtitle: subtitle,
      leadingIcon: Icons.videocam_outlined,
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
              aspectRatio: 4 / 3,
              child: ClipRRect(
                borderRadius: QrxRadii.medium,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: _cameraSurface,
                    border: Border.all(color: palette.borderStrong),
                    borderRadius: QrxRadii.medium,
                  ),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      preview ?? _EmptyCameraPreview(label: emptyLabel),
                      if (preview != null && status == QrxCameraStatus.scanning)
                        const IgnorePointer(child: _ScanGuide()),
                      if (overlayLabel != null)
                        Positioned(
                          left: QrxSpacing.sm,
                          bottom: QrxSpacing.sm,
                          right: QrxSpacing.sm,
                          child: Align(
                            alignment: Alignment.bottomLeft,
                            child: QrxStatusBadge(
                              label: overlayLabel!,
                              tone: QrxStatusTone.neutral,
                              icon: Icons.qr_code_scanner_rounded,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          if (onSelectCamera != null || (showRetry && onRetry != null)) ...[
            const SizedBox(height: QrxSpacing.md),
            Wrap(
              alignment: WrapAlignment.end,
              spacing: QrxSpacing.xs,
              runSpacing: QrxSpacing.xs,
              children: [
                if (onSelectCamera != null)
                  OutlinedButton.icon(
                    onPressed: onSelectCamera,
                    icon: const Icon(Icons.videocam_outlined, size: 18),
                    label: Text(selectCameraLabel),
                  ),
                if (showRetry && onRetry != null)
                  FilledButton.icon(
                    onPressed: onRetry,
                    icon: const Icon(Icons.refresh_rounded, size: 18),
                    label: Text(retryLabel),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _EmptyCameraPreview extends StatelessWidget {
  const _EmptyCameraPreview({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: _cameraSurface,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(QrxSpacing.lg),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.videocam_off_outlined,
                color: _cameraForegroundMuted,
                size: 42,
              ),
              const SizedBox(height: QrxSpacing.sm),
              Text(
                label,
                textAlign: TextAlign.center,
                style: Theme.of(
                  context,
                ).textTheme.bodySmall?.copyWith(color: _cameraForeground),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ScanGuide extends StatelessWidget {
  const _ScanGuide();

  @override
  Widget build(BuildContext context) {
    final palette = context.qrxPalette;
    return Center(
      child: FractionallySizedBox(
        widthFactor: 0.62,
        heightFactor: 0.62,
        child: DecoratedBox(
          decoration: BoxDecoration(
            border: Border.all(
              color: palette.signal.withValues(alpha: 0.9),
              width: 2,
            ),
            borderRadius: QrxRadii.small,
          ),
        ),
      ),
    );
  }
}

QrxStatusTone _toneFor(QrxCameraStatus status) => switch (status) {
  QrxCameraStatus.disconnected => QrxStatusTone.neutral,
  QrxCameraStatus.ready => QrxStatusTone.success,
  QrxCameraStatus.scanning => QrxStatusTone.signal,
  QrxCameraStatus.permissionDenied => QrxStatusTone.warning,
  QrxCameraStatus.error => QrxStatusTone.danger,
};

IconData _iconFor(QrxCameraStatus status) => switch (status) {
  QrxCameraStatus.disconnected => Icons.videocam_off_outlined,
  QrxCameraStatus.ready => Icons.videocam_outlined,
  QrxCameraStatus.scanning => Icons.qr_code_scanner_rounded,
  QrxCameraStatus.permissionDenied => Icons.no_photography_outlined,
  QrxCameraStatus.error => Icons.error_outline_rounded,
};

String _defaultStatusLabel(QrxCameraStatus status) => switch (status) {
  QrxCameraStatus.disconnected => 'Disconnected',
  QrxCameraStatus.ready => 'Ready',
  QrxCameraStatus.scanning => 'Scanning',
  QrxCameraStatus.permissionDenied => 'Permission needed',
  QrxCameraStatus.error => 'Unavailable',
};
