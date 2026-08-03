import 'package:flutter/material.dart';

import '../theme.dart';
import 'panel.dart';

enum QrxTransferStatus { idle, active, paused, verifying, complete, failed }

class QrxTransferProgressPanel extends StatelessWidget {
  const QrxTransferProgressPanel({
    required this.progress,
    super.key,
    this.title = 'Transfer',
    this.itemName,
    this.status = QrxTransferStatus.idle,
    this.statusLabel,
    this.transferredLabel,
    this.rateLabel,
    this.etaLabel,
    this.onPauseResume,
    this.onCancel,
    this.onReveal,
    this.pauseTooltip = 'Pause transfer',
    this.resumeTooltip = 'Resume transfer',
    this.cancelTooltip = 'Cancel transfer',
    this.revealTooltip = 'Show received file',
  });

  final double progress;
  final String title;
  final String? itemName;
  final QrxTransferStatus status;
  final String? statusLabel;
  final String? transferredLabel;
  final String? rateLabel;
  final String? etaLabel;
  final VoidCallback? onPauseResume;
  final VoidCallback? onCancel;
  final VoidCallback? onReveal;
  final String pauseTooltip;
  final String resumeTooltip;
  final String cancelTooltip;
  final String revealTooltip;

  @override
  Widget build(BuildContext context) {
    final palette = context.qrxPalette;
    final normalizedProgress = progress.clamp(0.0, 1.0);
    final isPaused = status == QrxTransferStatus.paused;
    final isComplete = status == QrxTransferStatus.complete;

    return QrxPanel(
      title: title,
      subtitle: itemName,
      leadingIcon: isComplete
          ? Icons.check_circle_outline_rounded
          : Icons.swap_vert_rounded,
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          QrxStatusBadge(
            label: statusLabel ?? _defaultStatusLabel(status),
            tone: _toneFor(status),
            icon: _iconFor(status),
          ),
          if (isComplete && onReveal != null) ...[
            const SizedBox(width: QrxSpacing.xs),
            IconButton(
              onPressed: onReveal,
              tooltip: revealTooltip,
              icon: const Icon(Icons.folder_open_rounded),
            ),
          ] else if (!isComplete && status != QrxTransferStatus.failed) ...[
            if (onPauseResume != null) ...[
              const SizedBox(width: QrxSpacing.xs),
              IconButton(
                onPressed: onPauseResume,
                tooltip: isPaused ? resumeTooltip : pauseTooltip,
                icon: Icon(
                  isPaused ? Icons.play_arrow_rounded : Icons.pause_rounded,
                ),
              ),
            ],
            if (onCancel != null) ...[
              const SizedBox(width: QrxSpacing.xxs),
              IconButton(
                onPressed: onCancel,
                tooltip: cancelTooltip,
                icon: const Icon(Icons.close_rounded),
              ),
            ],
          ],
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Expanded(
                child: ClipRRect(
                  borderRadius: QrxRadii.small,
                  child: LinearProgressIndicator(
                    value: normalizedProgress,
                    color: isComplete ? palette.success : null,
                  ),
                ),
              ),
              const SizedBox(width: QrxSpacing.sm),
              SizedBox(
                width: 44,
                child: Text(
                  '${(normalizedProgress * 100).round()}%',
                  textAlign: TextAlign.end,
                  style: Theme.of(context).textTheme.labelMedium,
                ),
              ),
            ],
          ),
          if (_hasMetrics) ...[
            const SizedBox(height: QrxSpacing.md),
            Wrap(
              spacing: QrxSpacing.lg,
              runSpacing: QrxSpacing.sm,
              children: [
                if (transferredLabel != null)
                  _TransferMetric(
                    icon: Icons.data_usage_rounded,
                    value: transferredLabel!,
                  ),
                if (rateLabel != null)
                  _TransferMetric(icon: Icons.speed_rounded, value: rateLabel!),
                if (etaLabel != null)
                  _TransferMetric(
                    icon: Icons.schedule_rounded,
                    value: etaLabel!,
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  bool get _hasMetrics =>
      transferredLabel != null || rateLabel != null || etaLabel != null;
}

class _TransferMetric extends StatelessWidget {
  const _TransferMetric({required this.icon, required this.value});

  final IconData icon;
  final String value;

  @override
  Widget build(BuildContext context) {
    final palette = context.qrxPalette;
    return ConstrainedBox(
      constraints: const BoxConstraints(minWidth: 104, maxWidth: 220),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: palette.inkMuted),
          const SizedBox(width: QrxSpacing.xs),
          Flexible(
            child: Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: palette.inkMuted),
            ),
          ),
        ],
      ),
    );
  }
}

QrxStatusTone _toneFor(QrxTransferStatus status) => switch (status) {
  QrxTransferStatus.idle => QrxStatusTone.neutral,
  QrxTransferStatus.active => QrxStatusTone.signal,
  QrxTransferStatus.paused => QrxStatusTone.warning,
  QrxTransferStatus.verifying => QrxStatusTone.warning,
  QrxTransferStatus.complete => QrxStatusTone.success,
  QrxTransferStatus.failed => QrxStatusTone.danger,
};

IconData _iconFor(QrxTransferStatus status) => switch (status) {
  QrxTransferStatus.idle => Icons.circle_outlined,
  QrxTransferStatus.active => Icons.sync_rounded,
  QrxTransferStatus.paused => Icons.pause_rounded,
  QrxTransferStatus.verifying => Icons.fact_check_outlined,
  QrxTransferStatus.complete => Icons.check_rounded,
  QrxTransferStatus.failed => Icons.error_outline_rounded,
};

String _defaultStatusLabel(QrxTransferStatus status) => switch (status) {
  QrxTransferStatus.idle => 'Idle',
  QrxTransferStatus.active => 'Transferring',
  QrxTransferStatus.paused => 'Paused',
  QrxTransferStatus.verifying => 'Verifying',
  QrxTransferStatus.complete => 'Complete',
  QrxTransferStatus.failed => 'Failed',
};
