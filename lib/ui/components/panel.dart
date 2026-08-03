import 'package:flutter/material.dart';

import '../theme.dart';

enum QrxStatusTone { neutral, success, signal, warning, danger }

class QrxPanel extends StatelessWidget {
  const QrxPanel({
    required this.child,
    super.key,
    this.title,
    this.subtitle,
    this.leadingIcon,
    this.trailing,
    this.padding = const EdgeInsets.all(QrxSpacing.md),
    this.backgroundColor,
  });

  final Widget child;
  final String? title;
  final String? subtitle;
  final IconData? leadingIcon;
  final Widget? trailing;
  final EdgeInsetsGeometry padding;
  final Color? backgroundColor;

  @override
  Widget build(BuildContext context) {
    final hasHeader = title != null || subtitle != null || trailing != null;
    final palette = context.qrxPalette;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: backgroundColor ?? palette.surface,
        border: Border.all(color: palette.border),
        borderRadius: QrxRadii.large,
      ),
      child: Padding(
        padding: padding,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (hasHeader) ...[
              QrxPanelHeader(
                title: title,
                subtitle: subtitle,
                leadingIcon: leadingIcon,
                trailing: trailing,
              ),
              const SizedBox(height: QrxSpacing.md),
            ],
            child,
          ],
        ),
      ),
    );
  }
}

class QrxPanelHeader extends StatelessWidget {
  const QrxPanelHeader({
    super.key,
    this.title,
    this.subtitle,
    this.leadingIcon,
    this.trailing,
  });

  final String? title;
  final String? subtitle;
  final IconData? leadingIcon;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final palette = context.qrxPalette;

    final titleBlock = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (leadingIcon != null) ...[
          Padding(
            padding: const EdgeInsets.only(top: 1),
            child: Icon(leadingIcon, size: 20, color: palette.inkMuted),
          ),
          const SizedBox(width: QrxSpacing.sm),
        ],
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (title != null)
                Text(
                  title!,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.titleMedium,
                ),
              if (subtitle != null) ...[
                if (title != null) const SizedBox(height: QrxSpacing.xxs),
                Text(
                  subtitle!,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.bodySmall?.copyWith(color: palette.inkMuted),
                ),
              ],
            ],
          ),
        ),
      ],
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 440 && trailing != null) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              titleBlock,
              const SizedBox(height: QrxSpacing.sm),
              Align(alignment: Alignment.centerLeft, child: trailing!),
            ],
          );
        }

        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: titleBlock),
            if (trailing != null) ...[
              const SizedBox(width: QrxSpacing.sm),
              trailing!,
            ],
          ],
        );
      },
    );
  }
}

class QrxStatusBadge extends StatelessWidget {
  const QrxStatusBadge({
    required this.label,
    super.key,
    this.tone = QrxStatusTone.neutral,
    this.icon,
  });

  final String label;
  final QrxStatusTone tone;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final palette = context.qrxPalette;
    final colors = switch (tone) {
      QrxStatusTone.neutral => (
        foreground: palette.inkMuted,
        background: palette.surfaceMuted,
      ),
      QrxStatusTone.success => (
        foreground: palette.success,
        background: palette.successSoft,
      ),
      QrxStatusTone.signal => (
        foreground: palette.signal,
        background: palette.signalSoft,
      ),
      QrxStatusTone.warning => (
        foreground: palette.warning,
        background: palette.warningSoft,
      ),
      QrxStatusTone.danger => (
        foreground: palette.danger,
        background: palette.dangerSoft,
      ),
    };

    return Semantics(
      label: label,
      child: Container(
        constraints: const BoxConstraints(minHeight: 28, maxWidth: 220),
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
        decoration: BoxDecoration(
          color: colors.background,
          border: Border.all(color: colors.foreground.withValues(alpha: 0.28)),
          borderRadius: BorderRadius.circular(999),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 14, color: colors.foreground),
              const SizedBox(width: 6),
            ],
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(
                  context,
                ).textTheme.labelMedium?.copyWith(color: colors.foreground),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
