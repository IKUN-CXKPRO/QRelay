import 'package:flutter/material.dart';

import '../theme.dart';
import 'panel.dart';

enum QrxCapabilityTrust { official, unsigned, locallyModified }

class QrxCapabilityCenterButton extends StatelessWidget {
  const QrxCapabilityCenterButton({
    required this.onPressed,
    super.key,
    this.label = '能力包与更新',
    this.tooltip = '管理能力包与更新',
    this.updateCount = 0,
    this.compact = false,
  });

  final VoidCallback onPressed;
  final String label;
  final String tooltip;
  final int updateCount;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final palette = context.qrxPalette;
    final icon = Badge.count(
      count: updateCount,
      isLabelVisible: updateCount > 0,
      backgroundColor: palette.signal,
      child: const Icon(Icons.extension_outlined, size: 20),
    );

    if (compact) {
      return IconButton(onPressed: onPressed, tooltip: tooltip, icon: icon);
    }

    return OutlinedButton.icon(
      onPressed: onPressed,
      icon: icon,
      label: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
    );
  }
}

class QrxCapabilityPackEntry extends StatelessWidget {
  const QrxCapabilityPackEntry({
    required this.name,
    required this.version,
    required this.trust,
    super.key,
    this.publisher,
    this.description,
    this.availableVersion,
    this.onPressed,
    this.updateLabel = '可更新',
  });

  final String name;
  final String version;
  final QrxCapabilityTrust trust;
  final String? publisher;
  final String? description;
  final String? availableVersion;
  final VoidCallback? onPressed;
  final String updateLabel;

  bool get _isRisky => trust != QrxCapabilityTrust.official;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final palette = context.qrxPalette;

    return Material(
      color: palette.surface,
      shape: RoundedRectangleBorder(
        borderRadius: QrxRadii.large,
        side: BorderSide(color: _isRisky ? palette.danger : palette.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onPressed,
        child: Padding(
          padding: const EdgeInsets.all(QrxSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: palette.surfaceMuted,
                      borderRadius: QrxRadii.medium,
                    ),
                    child: const Icon(Icons.extension_outlined),
                  ),
                  const SizedBox(width: QrxSpacing.sm),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          name,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.titleMedium,
                        ),
                        const SizedBox(height: QrxSpacing.xxs),
                        Text(
                          ['v$version', ?publisher].join('  ·  '),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.bodySmall?.copyWith(
                            color: palette.inkMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: QrxSpacing.xs),
                  Icon(
                    availableVersion != null
                        ? Icons.download_outlined
                        : Icons.chevron_right_rounded,
                    color: availableVersion != null
                        ? palette.signal
                        : palette.inkMuted,
                  ),
                ],
              ),
              if (description != null) ...[
                const SizedBox(height: QrxSpacing.sm),
                Text(
                  description!,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.bodySmall?.copyWith(color: palette.inkMuted),
                ),
              ],
              const SizedBox(height: QrxSpacing.sm),
              Wrap(
                spacing: QrxSpacing.xs,
                runSpacing: QrxSpacing.xs,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  _TrustBadge(trust: trust),
                  if (availableVersion != null)
                    QrxStatusBadge(
                      label: '$updateLabel v$availableVersion',
                      tone: QrxStatusTone.signal,
                      icon: Icons.system_update_alt_rounded,
                    ),
                ],
              ),
              if (_isRisky) ...[
                const SizedBox(height: QrxSpacing.sm),
                QrxCapabilityRiskNotice(trust: trust, compact: true),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class QrxCapabilityRiskNotice extends StatelessWidget {
  const QrxCapabilityRiskNotice({
    required this.trust,
    super.key,
    this.compact = false,
  });

  static const warningMessage = '修改版本可能包含恶意代码。请仅安装你信任的来源。';

  final QrxCapabilityTrust trust;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    if (trust == QrxCapabilityTrust.official) {
      return const SizedBox.shrink();
    }

    final title = switch (trust) {
      QrxCapabilityTrust.official => '',
      QrxCapabilityTrust.unsigned => '来源未经官方验证',
      QrxCapabilityTrust.locallyModified => '已检测到本地修改',
    };
    final palette = context.qrxPalette;

    return Semantics(
      liveRegion: true,
      label: '$title。$warningMessage',
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: palette.dangerSoft,
          border: Border.all(color: palette.danger),
          borderRadius: QrxRadii.medium,
        ),
        child: Padding(
          padding: EdgeInsets.all(compact ? QrxSpacing.sm : QrxSpacing.md),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.gpp_maybe_outlined, color: palette.danger, size: 20),
              const SizedBox(width: QrxSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title,
                      style: Theme.of(
                        context,
                      ).textTheme.labelLarge?.copyWith(color: palette.danger),
                    ),
                    const SizedBox(height: QrxSpacing.xxs),
                    Text(
                      warningMessage,
                      style: Theme.of(
                        context,
                      ).textTheme.bodySmall?.copyWith(color: palette.danger),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class QrxCapabilityInstallDialog extends StatefulWidget {
  const QrxCapabilityInstallDialog({
    required this.packName,
    required this.version,
    required this.trust,
    required this.onInstall,
    required this.onCancel,
    super.key,
    this.publisher,
    this.permissions = const [],
    this.title = '确认安装能力包',
    this.permissionsTitle = '所需权限',
    this.installLabel = '安装',
    this.cancelLabel = '取消',
    this.riskAcceptanceLabel = '我了解风险并希望继续安装',
  });

  final String packName;
  final String version;
  final String? publisher;
  final QrxCapabilityTrust trust;
  final List<String> permissions;
  final VoidCallback onInstall;
  final VoidCallback onCancel;
  final String title;
  final String permissionsTitle;
  final String installLabel;
  final String cancelLabel;
  final String riskAcceptanceLabel;

  @override
  State<QrxCapabilityInstallDialog> createState() =>
      _QrxCapabilityInstallDialogState();
}

class _QrxCapabilityInstallDialogState
    extends State<QrxCapabilityInstallDialog> {
  bool _riskAccepted = false;

  bool get _requiresRiskAcceptance =>
      widget.trust != QrxCapabilityTrust.official;

  @override
  Widget build(BuildContext context) {
    final mediaQuery = MediaQuery.of(context);
    final palette = context.qrxPalette;
    final canInstall = !_requiresRiskAcceptance || _riskAccepted;

    return Dialog(
      insetPadding: EdgeInsets.symmetric(
        horizontal: mediaQuery.size.width < 600 ? QrxSpacing.md : QrxSpacing.xl,
        vertical: QrxSpacing.lg,
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520, maxHeight: 720),
        child: Padding(
          padding: const EdgeInsets.all(QrxSpacing.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  const Icon(Icons.extension_outlined, size: 22),
                  const SizedBox(width: QrxSpacing.sm),
                  Expanded(
                    child: Text(
                      widget.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ),
                  const SizedBox(width: QrxSpacing.xs),
                  IconButton(
                    onPressed: widget.onCancel,
                    tooltip: widget.cancelLabel,
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
              const SizedBox(height: QrxSpacing.md),
              Flexible(
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _PackIdentity(
                        name: widget.packName,
                        version: widget.version,
                        publisher: widget.publisher,
                        trust: widget.trust,
                      ),
                      if (_requiresRiskAcceptance) ...[
                        const SizedBox(height: QrxSpacing.md),
                        QrxCapabilityRiskNotice(trust: widget.trust),
                      ],
                      if (widget.permissions.isNotEmpty) ...[
                        const SizedBox(height: QrxSpacing.lg),
                        Text(
                          widget.permissionsTitle,
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: QrxSpacing.xs),
                        for (final permission in widget.permissions)
                          Padding(
                            padding: const EdgeInsets.only(
                              bottom: QrxSpacing.xs,
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Padding(
                                  padding: const EdgeInsets.only(top: 2),
                                  child: Icon(
                                    Icons.check_rounded,
                                    size: 16,
                                    color: palette.inkMuted,
                                  ),
                                ),
                                const SizedBox(width: QrxSpacing.xs),
                                Expanded(child: Text(permission)),
                              ],
                            ),
                          ),
                      ],
                      if (_requiresRiskAcceptance) ...[
                        const SizedBox(height: QrxSpacing.sm),
                        CheckboxListTile(
                          value: _riskAccepted,
                          onChanged: (value) {
                            setState(() => _riskAccepted = value ?? false);
                          },
                          contentPadding: EdgeInsets.zero,
                          controlAffinity: ListTileControlAffinity.leading,
                          title: Text(widget.riskAcceptanceLabel),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: QrxSpacing.lg),
              Wrap(
                alignment: WrapAlignment.end,
                spacing: QrxSpacing.xs,
                runSpacing: QrxSpacing.xs,
                children: [
                  TextButton(
                    onPressed: widget.onCancel,
                    child: Text(widget.cancelLabel),
                  ),
                  FilledButton.icon(
                    onPressed: canInstall ? widget.onInstall : null,
                    icon: const Icon(Icons.download_done_rounded, size: 18),
                    label: Text(widget.installLabel),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PackIdentity extends StatelessWidget {
  const _PackIdentity({
    required this.name,
    required this.version,
    required this.publisher,
    required this.trust,
  });

  final String name;
  final String version;
  final String? publisher;
  final QrxCapabilityTrust trust;

  @override
  Widget build(BuildContext context) {
    final palette = context.qrxPalette;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 48,
          height: 48,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: palette.surfaceMuted,
            borderRadius: QrxRadii.medium,
          ),
          child: const Icon(Icons.extension_outlined, size: 24),
        ),
        const SizedBox(width: QrxSpacing.sm),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                name,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: QrxSpacing.xxs),
              Text(
                ['v$version', ?publisher].join('  ·  '),
                style: Theme.of(
                  context,
                ).textTheme.bodySmall?.copyWith(color: palette.inkMuted),
              ),
              const SizedBox(height: QrxSpacing.xs),
              _TrustBadge(trust: trust),
            ],
          ),
        ),
      ],
    );
  }
}

class _TrustBadge extends StatelessWidget {
  const _TrustBadge({required this.trust});

  final QrxCapabilityTrust trust;

  @override
  Widget build(BuildContext context) {
    return switch (trust) {
      QrxCapabilityTrust.official => const QrxStatusBadge(
        label: '官方签名',
        tone: QrxStatusTone.success,
        icon: Icons.verified_outlined,
      ),
      QrxCapabilityTrust.unsigned => const QrxStatusBadge(
        label: '未验证来源',
        tone: QrxStatusTone.danger,
        icon: Icons.gpp_maybe_outlined,
      ),
      QrxCapabilityTrust.locallyModified => const QrxStatusBadge(
        label: '已本地修改',
        tone: QrxStatusTone.danger,
        icon: Icons.edit_note_rounded,
      ),
    };
  }
}
