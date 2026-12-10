import 'package:flutter/material.dart';

import 'square_tokens.dart';

/// Base pulsing placeholder block for Square POS loading skeletons.
/// Adapts automatically to active light/dark [SqColors] tokens.
class SqSkeletonBox extends StatefulWidget {
  const SqSkeletonBox({
    super.key,
    this.width,
    required this.height,
    this.borderRadius,
    this.circle = false,
  });

  final double? width;
  final double height;
  final BorderRadius? borderRadius;
  final bool circle;

  @override
  State<SqSkeletonBox> createState() => _SqSkeletonBoxState();
}

class _SqSkeletonBoxState extends State<SqSkeletonBox>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    SqThemeScope.watch(context);
    final baseColor = SqColors.controlFill;
    final highlightColor = Color.lerp(
          SqColors.controlFill,
          SqColors.divider,
          0.65,
        ) ??
        SqColors.divider;

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final t = Curves.easeInOut.transform(_controller.value);
        return Container(
          width: widget.width,
          height: widget.height,
          decoration: BoxDecoration(
            color: Color.lerp(baseColor, highlightColor, t),
            shape: widget.circle ? BoxShape.circle : BoxShape.rectangle,
            borderRadius: widget.circle
                ? null
                : (widget.borderRadius ?? BorderRadius.circular(SqRadius.sm)),
          ),
        );
      },
    );
  }
}

/// Thin pulsing activity bar used below [SqTopBar] during background refreshes
/// or exports in place of spinning material bars.
class SqSkeletonBar extends StatelessWidget {
  const SqSkeletonBar({super.key, this.height = 2});

  final double height;

  @override
  Widget build(BuildContext context) {
    return SqSkeletonBox(
      width: double.infinity,
      height: height,
      borderRadius: BorderRadius.zero,
    );
  }
}

/// Skeleton rows matching [SqRow] list density for menus, printers, and settings.
class SqListSkeleton extends StatelessWidget {
  const SqListSkeleton({
    super.key,
    this.count = 4,
    this.showLeading = true,
    this.showTrailing = true,
    this.showSubtitle = true,
    this.padding = EdgeInsets.zero,
  });

  final int count;
  final bool showLeading;
  final bool showTrailing;
  final bool showSubtitle;
  final EdgeInsetsGeometry padding;

  static const _titleWidths = <double>[164, 138, 182, 148, 170];
  static const _subtitleWidths = <double>[118, 96, 132, 108, 124];

  @override
  Widget build(BuildContext context) {
    SqThemeScope.watch(context);
    return Padding(
      padding: padding,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < count; i++) ...[
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: SqSpace.lg,
                vertical: SqSpace.md,
              ),
              child: Row(
                children: [
                  if (showLeading) ...[
                    const SqSkeletonBox(
                      width: 36,
                      height: 36,
                      borderRadius: BorderRadius.all(Radius.circular(SqRadius.md)),
                    ),
                    const SizedBox(width: SqSpace.md),
                  ],
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SqSkeletonBox(
                          width: _titleWidths[i % _titleWidths.length],
                          height: 14,
                        ),
                        if (showSubtitle) ...[
                          const SizedBox(height: SqSpace.sm),
                          SqSkeletonBox(
                            width: _subtitleWidths[i % _subtitleWidths.length],
                            height: 11,
                          ),
                        ],
                      ],
                    ),
                  ),
                  if (showTrailing) ...[
                    const SizedBox(width: SqSpace.md),
                    const SqSkeletonBox(width: 48, height: 14),
                  ],
                ],
              ),
            ),
            if (i < count - 1)
              Divider(
                height: 1,
                thickness: 1,
                indent: SqSpace.lg,
                endIndent: SqSpace.lg,
                color: SqColors.divider,
              ),
          ],
        ],
      ),
    );
  }
}

/// Compact bordered card skeleton for form selectors and modal processing states.
class SqCardSkeleton extends StatelessWidget {
  const SqCardSkeleton({
    super.key,
    this.label,
    this.compact = false,
  });

  final String? label;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    SqThemeScope.watch(context);
    return Container(
      padding: EdgeInsets.all(compact ? SqSpace.lg : SqSpace.xl),
      decoration: BoxDecoration(
        color: SqColors.surface,
        border: Border.all(color: SqColors.border),
        borderRadius: BorderRadius.circular(SqRadius.lg),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (label != null) ...[
            Text(
              label!,
              style: SqText.rowTitle.copyWith(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: SqSpace.md),
          ],
          SqSkeletonBox(
            width: compact ? 160 : 210,
            height: 14,
          ),
          const SizedBox(height: SqSpace.sm),
          SqSkeletonBox(
            width: compact ? 112 : 148,
            height: 11,
          ),
        ],
      ),
    );
  }
}

/// Full report skeleton (KPI summary strip + table columns) for report screens.
class SqReportTableSkeleton extends StatelessWidget {
  const SqReportTableSkeleton({
    super.key,
    this.rows = 6,
  });

  final int rows;

  @override
  Widget build(BuildContext context) {
    SqThemeScope.watch(context);
    return ListView(
      padding: const EdgeInsets.all(SqSpace.lg),
      children: [
        Row(
          children: [
            for (var i = 0; i < 3; i++) ...[
              Expanded(
                child: Container(
                  padding: const EdgeInsets.all(SqSpace.md),
                  decoration: BoxDecoration(
                    color: SqColors.surfaceSubtle,
                    borderRadius: BorderRadius.circular(SqRadius.md),
                    border: Border.all(color: SqColors.border),
                  ),
                  child: const Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SqSkeletonBox(width: 56, height: 10),
                      SizedBox(height: SqSpace.sm),
                      SqSkeletonBox(width: 82, height: 16),
                    ],
                  ),
                ),
              ),
              if (i < 2) const SizedBox(width: SqSpace.sm),
            ],
          ],
        ),
        const SizedBox(height: SqSpace.lg),
        Container(
          decoration: BoxDecoration(
            color: SqColors.surface,
            borderRadius: BorderRadius.circular(SqRadius.md),
            border: Border.all(color: SqColors.border),
          ),
          child: Column(
            children: [
              const Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: SqSpace.md,
                  vertical: SqSpace.md,
                ),
                child: Row(
                  children: [
                    Expanded(flex: 3, child: SqSkeletonBox(height: 12)),
                    SizedBox(width: SqSpace.md),
                    Expanded(flex: 2, child: SqSkeletonBox(height: 12)),
                    SizedBox(width: SqSpace.md),
                    Expanded(flex: 2, child: SqSkeletonBox(height: 12)),
                  ],
                ),
              ),
              Divider(height: 1, thickness: 1, color: SqColors.divider),
              for (var r = 0; r < rows; r++) ...[
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: SqSpace.md,
                    vertical: SqSpace.md,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        flex: 3,
                        child: SqSkeletonBox(
                          width: r.isEven ? 110 : 88,
                          height: 13,
                        ),
                      ),
                      const SizedBox(width: SqSpace.md),
                      const Expanded(flex: 2, child: SqSkeletonBox(height: 13)),
                      const SizedBox(width: SqSpace.md),
                      const Expanded(flex: 2, child: SqSkeletonBox(height: 13)),
                    ],
                  ),
                ),
                if (r < rows - 1)
                  Divider(height: 1, thickness: 1, color: SqColors.divider),
              ],
            ],
          ),
        ),
      ],
    );
  }
}
