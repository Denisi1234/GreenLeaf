import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/marketplace_theme.dart';

/// Centralized consumer iconography so shop, cart, and navigation glyphs stay
/// sleek and consistent across every screen, map pin, and fallback thumbnail.
class AzaIcons {
  AzaIcons._();

  static const IconData shop = Icons.local_mall_outlined;
  static const IconData shopActive = Icons.local_mall_rounded;
  static const IconData cart = Icons.shopping_basket_outlined;
  static const IconData cartActive = Icons.shopping_basket_rounded;
}

/// Timing & easing tokens ported directly from Aza POS (`SqMotion`).
class AzaMotion {
  AzaMotion._();

  static const Duration fast = Duration(milliseconds: 95);
  static const Duration medium = Duration(milliseconds: 200);
  static const Duration slow = Duration(milliseconds: 320);
  static const Duration checkDraw = Duration(milliseconds: 560);
  static const Curve curve = Curves.easeOutCubic;
}

/// Non-competing spring-scale press feedback ported from Aza POS (`SqPressScale`).
class AzaPressScale extends StatefulWidget {
  const AzaPressScale({
    super.key,
    required this.child,
    this.scale = 0.97,
    this.enabled = true,
  });

  final Widget child;
  final double scale;
  final bool enabled;

  @override
  State<AzaPressScale> createState() => _AzaPressScaleState();
}

class _AzaPressScaleState extends State<AzaPressScale> {
  bool _pressed = false;

  void _setPressed(bool next) {
    if (_pressed == next || !mounted) return;
    setState(() => _pressed = next);
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.enabled) return widget.child;
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (_) => _setPressed(true),
      onPointerUp: (_) => _setPressed(false),
      onPointerCancel: (_) => _setPressed(false),
      child: AnimatedScale(
        scale: _pressed ? widget.scale : 1.0,
        duration: AzaMotion.fast,
        curve: AzaMotion.curve,
        child: widget.child,
      ),
    );
  }
}

/// Signature 36x4px Aza POS modal sheet grabber pill (`SqDragHandle`).
class AzaDragHandle extends StatelessWidget {
  const AzaDragHandle({super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 10, bottom: 2),
      child: Center(
        child: Container(
          width: 36,
          height: 4,
          decoration: BoxDecoration(
            color: MarketplaceTheme.dragHandle,
            borderRadius: BorderRadius.circular(AzaRadius.pill),
          ),
        ),
      ),
    );
  }
}

/// Signature Aza POS thin-stroke animated checkmark (`SqAnimatedCheckmark`).
class AzaAnimatedCheckmark extends StatefulWidget {
  const AzaAnimatedCheckmark({
    super.key,
    this.size = 64,
    this.color,
    this.animate = true,
  });

  final double size;
  final Color? color;
  final bool animate;

  @override
  State<AzaAnimatedCheckmark> createState() => _AzaAnimatedCheckmarkState();
}

class _AzaAnimatedCheckmarkState extends State<AzaAnimatedCheckmark>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: AzaMotion.checkDraw,
    );
    if (widget.animate) {
      HapticFeedback.mediumImpact();
      _controller.forward();
    } else {
      _controller.value = 1.0;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final strokeColor = widget.color ?? MarketplaceTheme.ink;
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final t = Curves.easeOutCubic.transform(_controller.value);
        final scale = 0.92 + (0.08 * t);
        return Transform.scale(
          scale: scale,
          child: CustomPaint(
            size: Size.square(widget.size),
            painter: _AzaCheckPainter(progress: t, color: strokeColor),
          ),
        );
      },
    );
  }
}

class _AzaCheckPainter extends CustomPainter {
  const _AzaCheckPainter({required this.progress, required this.color});

  final double progress;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.9
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final center = Offset(size.width / 2, size.height / 2);
    final radius = (size.width / 2) - 1.5;

    final circleProgress = (progress / 0.64).clamp(0.0, 1.0);
    if (circleProgress > 0) {
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        -math.pi / 2,
        2 * math.pi * circleProgress,
        false,
        stroke,
      );
    }

    final checkProgress = ((progress - 0.52) / 0.48).clamp(0.0, 1.0);
    if (checkProgress > 0) {
      final p0 = Offset(size.width * 0.30, size.height * 0.52);
      final p1 = Offset(size.width * 0.44, size.height * 0.66);
      final p2 = Offset(size.width * 0.71, size.height * 0.36);

      final path = Path()..moveTo(p0.dx, p0.dy);
      if (checkProgress <= 0.4) {
        final f = checkProgress / 0.4;
        path.lineTo(
          p0.dx + (p1.dx - p0.dx) * f,
          p0.dy + (p1.dy - p0.dy) * f,
        );
      } else {
        path.lineTo(p1.dx, p1.dy);
        final f = (checkProgress - 0.4) / 0.6;
        path.lineTo(
          p1.dx + (p2.dx - p1.dx) * f,
          p1.dy + (p2.dy - p1.dy) * f,
        );
      }
      canvas.drawPath(path, stroke);
    }
  }

  @override
  bool shouldRepaint(covariant _AzaCheckPainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.color != color;
}

/// 38x38 circular #F2F2F2 button matching Aza POS (`SqCircleButton`).
class AzaCircleButton extends StatelessWidget {
  const AzaCircleButton({
    super.key,
    required this.icon,
    required this.onTap,
    this.size = 38,
    this.iconSize = 18,
    this.backgroundColor,
    this.iconColor,
    this.tooltip,
    this.badgeCount = 0,
  });

  final IconData icon;
  final VoidCallback? onTap;
  final double size;
  final double iconSize;
  final Color? backgroundColor;
  final Color? iconColor;
  final String? tooltip;
  final int badgeCount;

  @override
  Widget build(BuildContext context) {
    final bg = backgroundColor ?? MarketplaceTheme.controlFill;
    final fg = iconColor ?? MarketplaceTheme.ink;
    final child = AzaPressScale(
      scale: 0.92,
      enabled: onTap != null,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          SizedBox(
            width: size,
            height: size,
            child: Material(
              color: bg,
              shape: const CircleBorder(),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: onTap == null
                    ? null
                    : () {
                        HapticFeedback.selectionClick();
                        onTap!();
                      },
                child: Icon(icon, size: iconSize, color: fg),
              ),
            ),
          ),
          if (badgeCount > 0)
            Positioned(
              top: -3,
              right: -3,
              child: Container(
                constraints: const BoxConstraints(minWidth: 17, minHeight: 17),
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                decoration: BoxDecoration(
                  color: MarketplaceTheme.primary,
                  borderRadius: BorderRadius.circular(99),
                ),
                alignment: Alignment.center,
                child: Text(
                  badgeCount > 99 ? '99+' : '$badgeCount',
                  style: const TextStyle(
                    color: MarketplaceTheme.onPrimary,
                    fontSize: 9.5,
                    fontWeight: FontWeight.w700,
                    fontFeatures: AzaText.tabular,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
    if (tooltip != null && tooltip!.isNotEmpty) {
      return Tooltip(message: tooltip!, child: child);
    }
    return child;
  }
}

/// Top-level screen header ported from Aza POS (`SqTopBar`).
class AzaTopBar extends StatelessWidget {
  const AzaTopBar({
    super.key,
    required this.title,
    this.subtitle,
    this.leading,
    this.actions,
    this.showBack = false,
    this.useClose = false,
    this.onBack,
    this.centerTitle = false,
    this.showDivider = true,
  });

  final String title;
  final String? subtitle;
  final Widget? leading;
  final List<Widget>? actions;
  final bool showBack;
  final bool useClose;
  final VoidCallback? onBack;
  final bool centerTitle;
  final bool showDivider;

  @override
  Widget build(BuildContext context) {
    final left = leading ??
        (showBack
            ? AzaCircleButton(
                icon: useClose ? Icons.close_rounded : Icons.arrow_back_rounded,
                onTap: onBack ?? () => Navigator.of(context).maybePop(),
              )
            : null);

    return Container(
      decoration: BoxDecoration(
        color: MarketplaceTheme.canvas,
        border: showDivider
            ? const Border(bottom: BorderSide(color: MarketplaceTheme.divider))
            : null,
      ),
      child: SafeArea(
        bottom: false,
        child: SizedBox(
          height: AzaSize.toolbarHeight,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: AzaSpace.lg),
            child: Row(
              children: [
                if (left != null) ...[
                  left,
                  const SizedBox(width: AzaSpace.md),
                ] else if (centerTitle)
                  const SizedBox(width: 50),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: centerTitle
                        ? CrossAxisAlignment.center
                        : CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: centerTitle
                            ? AzaText.modalTitle
                            : AzaText.pageTitle,
                      ),
                      if (subtitle != null && subtitle!.isNotEmpty)
                        Text(
                          subtitle!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AzaText.rowSubtitle.copyWith(fontSize: 12),
                        ),
                    ],
                  ),
                ),
                if (actions != null && actions!.isNotEmpty) ...[
                  const SizedBox(width: AzaSpace.sm),
                  Row(mainAxisSize: MainAxisSize.min, children: actions!),
                ] else if (centerTitle)
                  const SizedBox(width: 50),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Modal / bottom-sheet header ported from Aza POS (`SqModalHeader`):
/// drag handle + `×` in 38px #F2F2F2 circle | centered title | right action.
class AzaModalHeader extends StatelessWidget {
  const AzaModalHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.onClose,
    this.useBack = false,
    this.trailing,
    this.actionLabel,
    this.onAction,
    this.showDivider = true,
    this.showDragHandle = true,
  });

  final String title;
  final String? subtitle;
  final VoidCallback? onClose;
  final bool useBack;
  final Widget? trailing;
  final String? actionLabel;
  final VoidCallback? onAction;
  final bool showDivider;
  final bool showDragHandle;

  @override
  Widget build(BuildContext context) {
    Widget? right = trailing;
    if (right == null && actionLabel != null) {
      right = FilledButton(
        onPressed: onAction,
        style: FilledButton.styleFrom(
          backgroundColor: MarketplaceTheme.primary,
          foregroundColor: MarketplaceTheme.onPrimary,
          minimumSize: const Size(0, 36),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 0),
          shape: AzaRadius.actionShape,
          textStyle: AzaText.button.copyWith(fontSize: 13.5),
        ),
        child: Text(actionLabel!),
      );
    }

    return Container(
      decoration: BoxDecoration(
        color: MarketplaceTheme.surface,
        border: showDivider
            ? const Border(bottom: BorderSide(color: MarketplaceTheme.divider))
            : null,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (showDragHandle) const AzaDragHandle(),
          SizedBox(
            height: AzaSize.rowHeightCompact,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: AzaSpace.lg),
              child: Row(
                children: [
                  AzaCircleButton(
                    icon: useBack
                        ? Icons.arrow_back_rounded
                        : Icons.close_rounded,
                    onTap: onClose ?? () => Navigator.of(context).maybePop(),
                  ),
                  const SizedBox(width: AzaSpace.sm),
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        if (title.isNotEmpty)
                          Text(
                            title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AzaText.modalTitle,
                          ),
                        if (subtitle != null && subtitle!.isNotEmpty)
                          Text(
                            subtitle!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AzaText.rowSubtitle.copyWith(fontSize: 11.5),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: AzaSpace.sm),
                  right ?? const SizedBox(width: 38),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Solid black full-pill primary CTA ported from Aza POS (`SqPrimaryPillButton`).
class AzaPrimaryPillButton extends StatelessWidget {
  const AzaPrimaryPillButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.subtitle,
    this.icon,
    this.busy = false,
    this.height = AzaSize.buttonHeight,
    this.backgroundColor,
  });

  final String label;
  final VoidCallback? onPressed;
  final String? subtitle;
  final IconData? icon;
  final bool busy;
  final double height;
  final Color? backgroundColor;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null && !busy;
    final bg = backgroundColor ?? MarketplaceTheme.primary;
    final fg = backgroundColor != null
        ? (bg.computeLuminance() > 0.55 ? Colors.black : Colors.white)
        : MarketplaceTheme.onPrimary;
    return AzaPressScale(
      scale: 0.98,
      enabled: enabled,
      child: AnimatedContainer(
        duration: AzaMotion.fast,
        curve: AzaMotion.curve,
        decoration: ShapeDecoration(
          color: enabled ? bg : MarketplaceTheme.disabledFill,
          shape: AzaRadius.actionShape,
        ),
        child: Material(
          color: Colors.transparent,
          shape: AzaRadius.actionShape,
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: enabled
                ? () {
                    HapticFeedback.lightImpact();
                    onPressed!();
                  }
                : null,
            child: SizedBox(
              height: height,
              width: double.infinity,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Center(
                  child: busy
                      ? SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: fg,
                          ),
                        )
                      : Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                if (icon != null) ...[
                                  Icon(
                                    icon,
                                    size: 17,
                                    color: enabled
                                        ? fg
                                        : MarketplaceTheme.disabledInk,
                                  ),
                                  const SizedBox(width: 7),
                                ],
                                Flexible(
                                  child: Text(
                                    label,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: AzaText.button.copyWith(
                                      color: enabled
                                          ? fg
                                          : MarketplaceTheme.disabledInk,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            if (subtitle != null && subtitle!.isNotEmpty)
                              Text(
                                subtitle!,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AzaText.rowSubtitle.copyWith(
                                  fontSize: 11,
                                  color: enabled
                                      ? fg.withValues(alpha: 0.8)
                                      : MarketplaceTheme.disabledInk,
                                ),
                              ),
                          ],
                        ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Secondary #EFEFEF full-pill button ported from Aza POS (`SqSecondaryPillButton`).
class AzaSecondaryPillButton extends StatelessWidget {
  const AzaSecondaryPillButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.badgeCount,
    this.icon,
    this.height = AzaSize.buttonHeight,
    this.destructive = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final int? badgeCount;
  final IconData? icon;
  final double height;
  final bool destructive;

  @override
  Widget build(BuildContext context) {
    final fg = destructive ? MarketplaceTheme.danger : MarketplaceTheme.ink;
    return AzaPressScale(
      scale: 0.97,
      enabled: onPressed != null,
      child: Material(
        color: MarketplaceTheme.pillFill,
        shape: AzaRadius.actionShape,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onPressed == null
              ? null
              : () {
                  HapticFeedback.selectionClick();
                  onPressed!();
                },
          child: SizedBox(
            height: height,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (icon != null) ...[
                    Icon(icon, size: 17, color: fg),
                    const SizedBox(width: 7),
                  ],
                  Flexible(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AzaText.button.copyWith(
                        fontSize: 14.5,
                        color: fg,
                      ),
                    ),
                  ),
                  if (badgeCount != null && badgeCount! > 0) ...[
                    const SizedBox(width: 8),
                    Container(
                      constraints: const BoxConstraints(
                        minWidth: 22,
                        minHeight: 22,
                        maxHeight: 22,
                      ),
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      decoration: BoxDecoration(
                        color: MarketplaceTheme.primary,
                        borderRadius: BorderRadius.circular(99),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        badgeCount! > 99 ? '99+' : '$badgeCount',
                        style: const TextStyle(
                          color: MarketplaceTheme.onPrimary,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          fontFeatures: AzaText.tabular,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Outlined pill / rounded action button ported from Aza POS (`SqOutlinedActionButton`).
class AzaOutlinedActionButton extends StatelessWidget {
  const AzaOutlinedActionButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.height = AzaSize.controlHeight,
    this.fillColor,
    this.textColor,
    this.rectangular = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final double height;
  final Color? fillColor;
  final Color? textColor;
  final bool rectangular;

  @override
  Widget build(BuildContext context) {
    final bg = fillColor ?? Colors.transparent;
    final fg = textColor ?? MarketplaceTheme.ink;
    final OutlinedBorder shape = rectangular
        ? RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AzaRadius.md),
            side: const BorderSide(color: MarketplaceTheme.border),
          )
        : const StadiumBorder(
            side: BorderSide(color: MarketplaceTheme.borderStrong),
          );
    return AzaPressScale(
      scale: 0.98,
      enabled: onPressed != null,
      child: Material(
        color: bg,
        shape: shape,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onPressed == null
              ? null
              : () {
                  HapticFeedback.selectionClick();
                  onPressed!();
                },
          child: SizedBox(
            height: height,
            width: double.infinity,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (icon != null) ...[
                    Icon(icon, size: 17, color: fg),
                    const SizedBox(width: 7),
                  ],
                  Flexible(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AzaText.button.copyWith(
                        fontSize: 14.5,
                        color: fg,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// #F2F2F2 search bar ported from Aza POS (`SqSearchField`).
class AzaSearchField extends StatelessWidget {
  const AzaSearchField({
    super.key,
    required this.controller,
    required this.hintText,
    required this.onChanged,
    this.onClear,
    this.autofocus = false,
    this.pill = false,
  });

  final TextEditingController controller;
  final String hintText;
  final ValueChanged<String> onChanged;
  final VoidCallback? onClear;
  final bool autofocus;
  final bool pill;

  @override
  Widget build(BuildContext context) {
    final radius = pill ? AzaRadius.pill : AzaRadius.md;
    return SizedBox(
      height: 40,
      child: TextField(
        controller: controller,
        autofocus: autofocus,
        onChanged: onChanged,
        textInputAction: TextInputAction.search,
        style: AzaText.rowTitle.copyWith(fontSize: 14.5),
        decoration: InputDecoration(
          hintText: hintText,
          hintStyle: AzaText.rowSubtitle.copyWith(fontSize: 14.5),
          prefixIcon: const Icon(
            Icons.search_rounded,
            size: 18,
            color: MarketplaceTheme.subInk,
          ),
          suffixIcon: ValueListenableBuilder<TextEditingValue>(
            valueListenable: controller,
            builder: (context, value, _) {
              if (value.text.isEmpty) return const SizedBox.shrink();
              return IconButton(
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
                icon: const Icon(
                  Icons.close_rounded,
                  size: 16,
                  color: MarketplaceTheme.subInk,
                ),
                onPressed: () {
                  controller.clear();
                  onChanged('');
                  onClear?.call();
                },
              );
            },
          ),
          filled: true,
          fillColor: MarketplaceTheme.controlFill,
          isDense: true,
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(radius),
            borderSide: BorderSide.none,
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(radius),
            borderSide: BorderSide.none,
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(radius),
            borderSide:
                const BorderSide(color: MarketplaceTheme.ink, width: 1.4),
          ),
        ),
      ),
    );
  }
}

/// 36px StadiumBorder filter chip ported from Aza POS (`SqFilterChip`).
class AzaFilterChip extends StatelessWidget {
  const AzaFilterChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.leadingIcon,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final IconData? leadingIcon;

  @override
  Widget build(BuildContext context) {
    return AzaPressScale(
      scale: 0.95,
      child: AnimatedContainer(
        duration: AzaMotion.fast,
        curve: AzaMotion.curve,
        decoration: ShapeDecoration(
          color: selected ? MarketplaceTheme.primary : Colors.transparent,
          shape: StadiumBorder(
            side: selected
                ? BorderSide.none
                : const BorderSide(color: MarketplaceTheme.border),
          ),
        ),
        child: Material(
          color: Colors.transparent,
          shape: const StadiumBorder(),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () {
              HapticFeedback.selectionClick();
              onTap();
            },
            child: SizedBox(
              height: 36,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 13),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (leadingIcon != null) ...[
                      Icon(
                        leadingIcon,
                        size: 15,
                        color: selected
                            ? MarketplaceTheme.onPrimary
                            : MarketplaceTheme.ink,
                      ),
                      const SizedBox(width: 5),
                    ],
                    Text(
                      label,
                      style: AzaText.rowTitle.copyWith(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: selected
                            ? MarketplaceTheme.onPrimary
                            : MarketplaceTheme.ink,
                        fontFeatures: AzaText.tabular,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Monochrome pill segmented control ported from Aza POS (`SqSegmentedControl`).
class AzaSegmentedControl<T> extends StatelessWidget {
  const AzaSegmentedControl({
    super.key,
    required this.options,
    required this.value,
    required this.onChanged,
  });

  final List<({T value, String label})> options;
  final T value;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: MarketplaceTheme.controlFill,
        borderRadius: BorderRadius.circular(AzaRadius.pill),
      ),
      child: Row(
        children: [
          for (final opt in options)
            Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () {
                  if (opt.value == value) return;
                  HapticFeedback.selectionClick();
                  onChanged(opt.value);
                },
                child: AnimatedContainer(
                  duration: AzaMotion.fast,
                  curve: AzaMotion.curve,
                  height: 36,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: opt.value == value
                        ? MarketplaceTheme.primary
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(AzaRadius.pill),
                  ),
                  child: Text(
                    opt.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AzaText.label.copyWith(
                      fontSize: 13,
                      color: opt.value == value
                          ? MarketplaceTheme.onPrimary
                          : MarketplaceTheme.subInk,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Underline mode tabs ported from Aza POS (`SqModeTabs`).
class AzaModeTabs extends StatelessWidget {
  const AzaModeTabs({
    super.key,
    required this.tabs,
    required this.selectedIndex,
    required this.onSelected,
    this.evenlySpaced = true,
  });

  final List<String> tabs;
  final int selectedIndex;
  final ValueChanged<int> onSelected;
  final bool evenlySpaced;

  Widget _buildTab(int index, {required bool drawOwnUnderline}) {
    final selected = index == selectedIndex;
    return InkWell(
      onTap: () {
        if (!selected) {
          HapticFeedback.selectionClick();
          onSelected(index);
        }
      },
      child: Container(
        alignment: Alignment.center,
        decoration: drawOwnUnderline
            ? BoxDecoration(
                border: Border(
                  bottom: BorderSide(
                    color: selected
                        ? MarketplaceTheme.primary
                        : Colors.transparent,
                    width: 2.5,
                  ),
                ),
              )
            : null,
        child: AnimatedDefaultTextStyle(
          duration: AzaMotion.fast,
          style: AzaText.button.copyWith(
            fontSize: evenlySpaced ? 14 : 15,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected ? MarketplaceTheme.ink : MarketplaceTheme.subInk,
          ),
          child: Text(tabs[index]),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final safeIdx = tabs.isEmpty ? 0 : selectedIndex.clamp(0, tabs.length - 1);
    return Container(
      height: AzaSize.controlHeight,
      decoration: const BoxDecoration(
        color: MarketplaceTheme.canvas,
        border: Border(bottom: BorderSide(color: MarketplaceTheme.divider)),
      ),
      padding: const EdgeInsets.symmetric(horizontal: AzaSpace.lg),
      child: evenlySpaced && tabs.isNotEmpty
          ? LayoutBuilder(
              builder: (context, constraints) {
                final tabW = constraints.maxWidth / tabs.length;
                return Stack(
                  children: [
                    Row(
                      children: [
                        for (var i = 0; i < tabs.length; i++)
                          Expanded(
                            child: _buildTab(i, drawOwnUnderline: false),
                          ),
                      ],
                    ),
                    AnimatedPositioned(
                      duration: AzaMotion.medium,
                      curve: AzaMotion.curve,
                      left: safeIdx * tabW,
                      bottom: 0,
                      width: tabW,
                      height: 2.5,
                      child: Container(
                        decoration: const BoxDecoration(
                          color: MarketplaceTheme.primary,
                          borderRadius:
                              BorderRadius.vertical(top: Radius.circular(2)),
                        ),
                      ),
                    ),
                  ],
                );
              },
            )
          : ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: tabs.length,
              separatorBuilder: (_, _) => const SizedBox(width: 22),
              itemBuilder: (context, index) =>
                  _buildTab(index, drawOwnUnderline: true),
            ),
    );
  }
}

/// Edge-to-edge flat hairline row ported from Aza POS (`SqRow`).
class AzaRow extends StatelessWidget {
  const AzaRow({
    super.key,
    required this.title,
    this.subtitle,
    this.leading,
    this.trailing,
    this.trailingText,
    this.onTap,
    this.showChevron = false,
    this.showDivider = true,
    this.minHeight = AzaSize.rowHeight,
    this.titleColor,
    this.subtitleMaxLines = 1,
  });

  final String title;
  final String? subtitle;
  final Widget? leading;
  final Widget? trailing;
  final String? trailingText;
  final VoidCallback? onTap;
  final bool showChevron;
  final bool showDivider;
  final double minHeight;
  final Color? titleColor;
  final int subtitleMaxLines;

  @override
  Widget build(BuildContext context) {
    final trailingWidget = trailing ??
        (trailingText != null && trailingText!.isNotEmpty
            ? Text(
                trailingText!,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AzaText.rowAmount,
              )
            : null);
    return Container(
      decoration: BoxDecoration(
        color: Colors.transparent,
        border: showDivider
            ? const Border(bottom: BorderSide(color: MarketplaceTheme.hairline))
            : null,
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: minHeight),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AzaSpace.lg,
                vertical: 11,
              ),
              child: Row(
                children: [
                  if (leading != null) ...[
                    leading!,
                    const SizedBox(width: 14),
                  ],
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AzaText.rowTitle.copyWith(
                            color: titleColor ?? MarketplaceTheme.ink,
                          ),
                        ),
                        if (subtitle != null && subtitle!.isNotEmpty) ...[
                          const SizedBox(height: 2),
                          Text(
                            subtitle!,
                            maxLines: subtitleMaxLines,
                            overflow: TextOverflow.ellipsis,
                            style: AzaText.rowSubtitle,
                          ),
                        ],
                      ],
                    ),
                  ),
                  if (trailingWidget != null) ...[
                    const SizedBox(width: 10),
                    trailingWidget,
                  ],
                  if (showChevron) ...[
                    const SizedBox(width: 6),
                    const Icon(
                      Icons.chevron_right_rounded,
                      size: 18,
                      color: MarketplaceTheme.chevron,
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Uppercase section header bar ported from Aza POS (`SqSectionHeader`).
class AzaSectionHeader extends StatelessWidget {
  const AzaSectionHeader({
    super.key,
    required this.title,
    this.trailing,
    this.trailingWidget,
    this.subtleBackground = false,
    this.uppercase = true,
  });

  final String title;
  final String? trailing;
  final Widget? trailingWidget;
  final bool subtleBackground;
  final bool uppercase;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(
        AzaSpace.lg,
        subtleBackground ? 9 : 16,
        AzaSpace.lg,
        subtleBackground ? 9 : 8,
      ),
      decoration: BoxDecoration(
        color: subtleBackground
            ? MarketplaceTheme.surfaceSubtle
            : Colors.transparent,
        border: subtleBackground
            ? const Border(
                top: BorderSide(color: MarketplaceTheme.hairline),
                bottom: BorderSide(color: MarketplaceTheme.hairline),
              )
            : const Border(bottom: BorderSide(color: MarketplaceTheme.hairline)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              uppercase ? title.toUpperCase() : title,
              style: uppercase
                  ? AzaText.sectionLabel
                  : AzaText.rowSubtitle.copyWith(
                      fontWeight: FontWeight.w600,
                      color: MarketplaceTheme.ink,
                    ),
            ),
          ),
          if (trailingWidget != null)
            trailingWidget!
          else if (trailing != null && trailing!.isNotEmpty)
            Text(
              trailing!,
              style: AzaText.sectionLabel.copyWith(
                color: MarketplaceTheme.ink,
                fontFeatures: AzaText.tabular,
              ),
            ),
        ],
      ),
    );
  }
}

/// Circular monogram avatar ported from Aza POS (`SqAvatar`).
class AzaAvatar extends StatelessWidget {
  const AzaAvatar({
    super.key,
    required this.name,
    this.size = 40,
    this.colored = false,
  });

  final String name;
  final double size;
  final bool colored;

  static String initialsFor(String raw) {
    final parts = raw
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    if (parts.isEmpty) return 'A';
    if (parts.length == 1) {
      final word = parts.first;
      return word.length == 1
          ? word.toUpperCase()
          : '${word[0].toUpperCase()}${word[1].toUpperCase()}';
    }
    return '${parts.first[0].toUpperCase()}${parts.last[0].toUpperCase()}';
  }

  @override
  Widget build(BuildContext context) {
    final bg = colored ? MarketplaceTheme.toneFor(name) : MarketplaceTheme.primary;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: bg, shape: BoxShape.circle),
      alignment: Alignment.center,
      child: Text(
        initialsFor(name),
        style: AzaText.rowAmount.copyWith(
          fontSize: size * 0.34,
          letterSpacing: 0.2,
          color: Colors.white,
        ),
      ),
    );
  }
}

enum AzaTone { neutral, positive, warning, negative }

/// Compact status badge pill ported from Aza POS (`SqStatusPill`).
class AzaStatusPill extends StatelessWidget {
  const AzaStatusPill({
    super.key,
    required this.label,
    this.tone = AzaTone.neutral,
  });

  final String label;
  final AzaTone tone;

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = switch (tone) {
      AzaTone.positive => (
          MarketplaceTheme.positiveBg,
          MarketplaceTheme.positiveFg,
        ),
      AzaTone.warning => (
          MarketplaceTheme.warningBg,
          MarketplaceTheme.warningFg,
        ),
      AzaTone.negative => (
          MarketplaceTheme.negativeBg,
          MarketplaceTheme.danger,
        ),
      AzaTone.neutral => (
          MarketplaceTheme.controlFill,
          MarketplaceTheme.inkSecondary,
        ),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(AzaRadius.pill),
      ),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: AzaText.sectionLabel.copyWith(
          fontSize: 10.5,
          letterSpacing: 0.2,
          color: fg,
        ),
      ),
    );
  }
}

/// Hairline switch row ported from Aza POS (`SqSwitchRow`).
class AzaSwitchRow extends StatelessWidget {
  const AzaSwitchRow({
    super.key,
    required this.title,
    this.subtitle,
    required this.value,
    required this.onChanged,
    this.leading,
    this.showDivider = true,
  });

  final String title;
  final String? subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;
  final Widget? leading;
  final bool showDivider;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: showDivider
          ? const BoxDecoration(
              border: Border(bottom: BorderSide(color: MarketplaceTheme.hairline)),
            )
          : null,
      padding: const EdgeInsets.symmetric(horizontal: AzaSpace.lg, vertical: 8),
      child: Row(
        children: [
          if (leading != null) ...[
            leading!,
            const SizedBox(width: 14),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(title, style: AzaText.rowTitle),
                if (subtitle != null && subtitle!.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(subtitle!, style: AzaText.rowSubtitle),
                ],
              ],
            ),
          ),
          const SizedBox(width: 12),
          Switch.adaptive(value: value, onChanged: onChanged),
        ],
      ),
    );
  }
}

/// Consistent Aza POS sheet launcher (`showSqModalSheet`).
Future<T?> showAzaModalSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool isScrollControlled = true,
}) {
  HapticFeedback.selectionClick();
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: isScrollControlled,
    useSafeArea: true,
    clipBehavior: Clip.antiAlias,
    backgroundColor: MarketplaceTheme.surface,
    barrierColor: Colors.black.withValues(alpha: 0.42),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(AzaRadius.sheet)),
    ),
    builder: builder,
  );
}

/// Floating pill toast notification ported from Aza POS (`showSqToast`).
void showAzaToast(
  BuildContext context,
  String message, {
  bool isError = false,
}) {
  final messenger = ScaffoldMessenger.maybeOf(context);
  if (messenger == null) return;
  if (isError) {
    HapticFeedback.heavyImpact();
  } else {
    HapticFeedback.lightImpact();
  }
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        backgroundColor: isError ? MarketplaceTheme.danger : MarketplaceTheme.ink,
        shape: const StadiumBorder(),
        duration: const Duration(seconds: 2),
        content: Row(
          children: [
            Icon(
              isError ? Icons.error_outline_rounded : Icons.check_rounded,
              size: 17,
              color: Colors.white,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                message,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AzaText.rowTitle.copyWith(
                  color: Colors.white,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

/// Consistent monochrome confirmation sheet ported from Aza POS (`showSqConfirmSheet`).
Future<bool> showAzaConfirmSheet(
  BuildContext context, {
  required String title,
  String? message,
  required String confirmLabel,
  required String cancelLabel,
  bool destructive = true,
}) async {
  final result = await showAzaModalSheet<bool>(
    context: context,
    builder: (ctx) => SafeArea(
      top: false,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AzaModalHeader(title: title),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (message != null && message.trim().isNotEmpty) ...[
                  Text(message, style: AzaText.rowSubtitle),
                  const SizedBox(height: 16),
                ] else
                  const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: AzaOutlinedActionButton(
                        label: cancelLabel,
                        onPressed: () => Navigator.of(ctx).pop(false),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: destructive
                          ? AzaSecondaryPillButton(
                              label: confirmLabel,
                              destructive: true,
                              height: AzaSize.controlHeight,
                              onPressed: () => Navigator.of(ctx).pop(true),
                            )
                          : AzaPrimaryPillButton(
                              label: confirmLabel,
                              height: AzaSize.controlHeight,
                              onPressed: () => Navigator.of(ctx).pop(true),
                            ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
  return result == true;
}

/// Owns [ChangeNotifier] controllers for the exact lifetime of a modal bottom
/// sheet route so controllers are never disposed while the exit animation or
/// Android IME keyboard is still dismissing (ported from Aza POS `SqSheetScope`).
class AzaSheetScope extends StatefulWidget {
  const AzaSheetScope({
    super.key,
    required this.disposables,
    required this.builder,
  });

  final List<ChangeNotifier> disposables;
  final WidgetBuilder builder;

  @override
  State<AzaSheetScope> createState() => _AzaSheetScopeState();
}

class _AzaSheetScopeState extends State<AzaSheetScope> {
  @override
  void dispose() {
    for (final d in widget.disposables) {
      d.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context);
}
