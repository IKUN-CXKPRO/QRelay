import 'package:flutter/material.dart';

import '../theme.dart';

/// Mobile-first single column that expands into a desktop two-pane workspace.
class QrxResponsiveWorkspace extends StatelessWidget {
  const QrxResponsiveWorkspace({
    required this.primary,
    required this.secondary,
    super.key,
    this.breakpoint = 880,
    this.secondaryWidth = 360,
    this.maxContentWidth = 1440,
    this.padding,
    this.safeArea = true,
  });

  final Widget primary;
  final Widget secondary;
  final double breakpoint;
  final double secondaryWidth;
  final double maxContentWidth;
  final EdgeInsetsGeometry? padding;
  final bool safeArea;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth >= breakpoint;
        final effectivePadding =
            padding ??
            EdgeInsets.all(switch (constraints.maxWidth) {
              < 600 => QrxSpacing.sm,
              < 1000 => QrxSpacing.md,
              _ => QrxSpacing.lg,
            });

        final content = SingleChildScrollView(
          padding: effectivePadding,
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          child: Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: maxContentWidth),
              child: isWide
                  ? Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(child: primary),
                        const SizedBox(width: QrxSpacing.lg),
                        SizedBox(width: secondaryWidth, child: secondary),
                      ],
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        primary,
                        const SizedBox(height: QrxSpacing.md),
                        secondary,
                      ],
                    ),
            ),
          ),
        );

        return safeArea ? SafeArea(child: content) : content;
      },
    );
  }
}

/// Consistent vertical rhythm for the contents of either workspace pane.
class QrxPane extends StatelessWidget {
  const QrxPane({
    required this.children,
    super.key,
    this.spacing = QrxSpacing.md,
  });

  final List<Widget> children;
  final double spacing;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var index = 0; index < children.length; index++) ...[
          if (index > 0) SizedBox(height: spacing),
          children[index],
        ],
      ],
    );
  }
}
