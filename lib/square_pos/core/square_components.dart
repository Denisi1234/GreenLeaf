import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'square_icons.dart';
import 'square_motion.dart';
import 'square_tokens.dart';

/// Square 38x38 circular #F2F2F2 icon button (exact 2025-2026 Square POS
/// close ×, back ←, search 🔍, and filter circle buttons).
class SqCircleButton extends StatelessWidget {
  const SqCircleButton({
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
    SqThemeScope.watch(context);
    final bg = backgroundColor ?? SqColors.controlFill;
    final fg = iconColor ?? SqColors.ink;
    final child = SqPressScale(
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
                  color: SqColors.primary,
                  shape: BoxShape.rectangle,
                  borderRadius: const BorderRadius.all(Radius.circular(99)),
                ),
                alignment: Alignment.center,
                child: Text(
                  badgeCount > 99 ? '99+' : '$badgeCount',
                  style: TextStyle(
                    color: SqColors.onPrimary,
                    fontSize: 9.5,
                    fontWeight: FontWeight.w700,
                    fontFeatures: const [FontFeature.tabularFigures()],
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

/// Square 36x36 rounded-square #EFEFEF action button (exact Square `+` / scan / `...`).
class SqTileButton extends StatelessWidget {
  const SqTileButton({
    super.key,
    required this.icon,
    required this.onTap,
    this.size = 36,
    this.iconSize = 19,
    this.tooltip,
    this.badgeCount = 0,
  });

  final IconData icon;
  final VoidCallback? onTap;
  final double size;
  final double iconSize;
  final String? tooltip;
  final int badgeCount;

  @override
  Widget build(BuildContext context) {
    SqThemeScope.watch(context);
    final child = SqPressScale(
      scale: 0.93,
      enabled: onTap != null,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          SizedBox(
            width: size,
            height: size,
            child: Material(
              color: SqColors.pillFill,
              borderRadius: BorderRadius.circular(SqRadius.md),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: onTap == null
                    ? null
                    : () {
                        HapticFeedback.selectionClick();
                        onTap!();
                      },
                child: Icon(icon, size: iconSize, color: SqColors.ink),
              ),
            ),
          ),
          if (badgeCount > 0)
            Positioned(
              top: -4,
              right: -4,
              child: Container(
                constraints: const BoxConstraints(minWidth: 16, minHeight: 16),
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                decoration: BoxDecoration(
                  color: SqColors.primary,
                  borderRadius: BorderRadius.circular(99),
                ),
                alignment: Alignment.center,
                child: Text(
                  badgeCount > 99 ? '99+' : '$badgeCount',
                  style: TextStyle(
                    color: SqColors.onPrimary,
                    fontSize: 9.5,
                    fontWeight: FontWeight.w700,
                    fontFeatures: const [FontFeature.tabularFigures()],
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

/// Square top-level screen header (pure white #FFFFFF, bold 22px left title,
/// optional subtle bottom hairline).
class SqTopBar extends StatelessWidget {
  const SqTopBar({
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
    SqThemeScope.watch(context);
    final l10n = MaterialLocalizations.of(context);
    final left = leading ??
        (showBack
            ? SqCircleButton(
                icon: useClose ? SqIcons.close : SqIcons.back,
                tooltip:
                    useClose ? l10n.closeButtonTooltip : l10n.backButtonTooltip,
                onTap: onBack ?? () => Navigator.of(context).maybePop(),
              )
            : null);

    return Container(
      decoration: BoxDecoration(
        color: Colors.transparent,
        border: showDivider
            ? Border(bottom: BorderSide(color: SqColors.divider))
            : null,
      ),
      child: SafeArea(
        bottom: false,
        child: SizedBox(
          height: SqSize.toolbarHeight,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: SqSpace.lg),
            child: Row(
              children: [
                if (left != null) ...[
                  left,
                  const SizedBox(width: SqSpace.md),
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
                            ? SqText.modalTitle
                            : SqText.pageTitle,
                      ),
                      if (subtitle != null && subtitle!.isNotEmpty)
                        Text(
                          subtitle!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: SqText.rowSubtitle.copyWith(fontSize: 12),
                        ),
                    ],
                  ),
                ),
                if (actions != null && actions!.isNotEmpty) ...[
                  const SizedBox(width: SqSpace.sm),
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

/// Square modal / sheet header: `×` in 38px #F2F2F2 circle | centered title |
/// right primary pill or underlined link (e.g. `Save`, `Done`, `Split payment`).
class SqModalHeader extends StatelessWidget {
  const SqModalHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.onClose,
    this.useBack = false,
    this.trailing,
    this.actionLabel,
    this.onAction,
    this.actionUnderline = false,
    this.showDivider = true,
    this.showDragHandle = false,
  });

  final String title;
  final String? subtitle;
  final VoidCallback? onClose;
  final bool useBack;
  final Widget? trailing;
  final String? actionLabel;
  final VoidCallback? onAction;
  final bool actionUnderline;
  final bool showDivider;
  final bool showDragHandle;

  @override
  Widget build(BuildContext context) {
    SqThemeScope.watch(context);
    Widget? right = trailing;
    if (right == null && actionLabel != null) {
      if (actionUnderline) {
        right = InkWell(
          onTap: onAction,
          borderRadius: BorderRadius.circular(SqRadius.sm),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
            child: Text(
              actionLabel!,
              style: SqText.button.copyWith(
                fontSize: 14,
                color: SqColors.ink,
                decoration: TextDecoration.underline,
                decorationColor: SqColors.ink,
              ),
            ),
          ),
        );
      } else {
        right = FilledButton(
          onPressed: onAction,
          style: FilledButton.styleFrom(
            backgroundColor: SqColors.primary,
            foregroundColor: SqColors.onPrimary,
            minimumSize: const Size(0, 36),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 0),
            shape: SqRadius.actionShape,
            textStyle: SqText.button.copyWith(fontSize: 13.5),
          ),
          child: Text(actionLabel!),
        );
      }
    }

    final isBottomSheet = ModalRoute.of(context) is ModalBottomSheetRoute;
    final effectiveHandle = showDragHandle || isBottomSheet;

    return Container(
      decoration: BoxDecoration(
        color: Colors.transparent,
        border: showDivider
            ? Border(bottom: BorderSide(color: SqColors.divider))
            : null,
      ),
      child: SafeArea(
        top: !isBottomSheet,
        bottom: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (effectiveHandle) const SqDragHandle(),
            SizedBox(
              height: SqSize.rowHeightCompact,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: SqSpace.lg),
                child: Row(
                  children: [
                    SqCircleButton(
                      icon: useBack ? SqIcons.back : SqIcons.close,
                      tooltip: useBack
                          ? MaterialLocalizations.of(context).backButtonTooltip
                          : MaterialLocalizations.of(context)
                              .closeButtonTooltip,
                      onTap: onClose ?? () => Navigator.of(context).maybePop(),
                    ),
                    const SizedBox(width: SqSpace.sm),
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          if (title.isNotEmpty)
                            Text(
                              title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: SqText.modalTitle,
                            ),
                          if (subtitle != null && subtitle!.isNotEmpty)
                            Text(
                              subtitle!,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style:
                                  SqText.rowSubtitle.copyWith(fontSize: 11.5),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(width: SqSpace.sm),
                    if (right != null) right else const SizedBox(width: 38),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Square 2025-2026 solid pure black full-pill primary CTA (`Charge $25.00`,
/// `Tender`, `New Sale`).
class SqPrimaryPillButton extends StatelessWidget {
  const SqPrimaryPillButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.subtitle,
    this.busy = false,
    this.height = SqSize.buttonHeight,
    this.backgroundColor,
  });

  final String label;
  final VoidCallback? onPressed;
  final String? subtitle;
  final bool busy;
  final double height;
  final Color? backgroundColor;

  @override
  Widget build(BuildContext context) {
    SqThemeScope.watch(context);
    final enabled = onPressed != null && !busy;
    final bg = backgroundColor ?? SqColors.primary;
    final resolvedBg =
        bg == SqColors.negativeFg ? SqColors.destructiveFill : bg;
    final fg = backgroundColor != null
        ? (resolvedBg.computeLuminance() > 0.55 ? Colors.black : Colors.white)
        : SqColors.onPrimary;
    return SqPressScale(
      scale: 0.98,
      enabled: enabled,
      child: AnimatedContainer(
        duration: SqMotion.fast,
        curve: SqMotion.curve,
        decoration: ShapeDecoration(
          color: enabled ? resolvedBg : SqColors.disabledFill,
          shape: SqRadius.actionShape,
        ),
        child: Material(
          color: Colors.transparent,
          shape: SqRadius.actionShape,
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
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                label,
                                maxLines: 1,
                                softWrap: false,
                                style: SqText.button.copyWith(
                                  color: enabled ? fg : SqColors.disabledInk,
                                ),
                              ),
                            ),
                            if (subtitle != null && subtitle!.isNotEmpty)
                              Text(
                                subtitle!,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: SqText.rowSubtitle.copyWith(
                                  fontSize: 11,
                                  color: enabled
                                      ? fg.withValues(alpha: 0.8)
                                      : SqColors.disabledInk,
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

/// Square secondary #EFEFEF full-pill button (`Review sale (3)`, `Save basket`,
/// `No Receipt`).
class SqSecondaryPillButton extends StatelessWidget {
  const SqSecondaryPillButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.badgeCount,
    this.icon,
    this.height = SqSize.buttonHeight,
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
    SqThemeScope.watch(context);
    final fg = destructive ? SqColors.negativeFg : SqColors.ink;
    return SqPressScale(
      scale: 0.97,
      enabled: onPressed != null,
      child: Material(
        color: SqColors.pillFill,
        shape: SqRadius.actionShape,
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
                    Icon(icon, size: 18, color: fg),
                    const SizedBox(width: 7),
                  ],
                  Flexible(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: SqText.button.copyWith(
                        fontSize: 14.5,
                        color: fg,
                      ),
                    ),
                  ),
                  if (badgeCount != null && badgeCount! > 0) ...[
                    const SizedBox(width: 8),
                    Container(
                      constraints:
                          const BoxConstraints(minWidth: 22, minHeight: 22, maxHeight: 22),
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      decoration: BoxDecoration(
                        color: SqColors.primary,
                        borderRadius: const BorderRadius.all(Radius.circular(99)),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        badgeCount! > 99 ? '99+' : '$badgeCount',
                        style: TextStyle(
                          color: SqColors.onPrimary,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          fontFeatures: const [FontFeature.tabularFigures()],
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

/// Square outlined action button (`+ Note`, `Issue refund`, `New receipt`).
class SqOutlinedActionButton extends StatelessWidget {
  const SqOutlinedActionButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.height = SqSize.controlHeight,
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
    SqThemeScope.watch(context);
    final bg = fillColor ?? Colors.transparent;
    final fg = textColor ?? SqColors.ink;
    final OutlinedBorder shape = rectangular
        ? RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(SqRadius.md),
            side: BorderSide(color: SqColors.border),
          )
        : StadiumBorder(
            side: BorderSide(color: SqColors.borderStrong),
          );
    return SqPressScale(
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
                      style: SqText.button.copyWith(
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

/// Square Checkout left-aligned horizontal underline tabs (`Library` | `Favorites` | `Keypad`)
/// and Report period tabs (`1D` | `1W` | `1M` | `3M` | `1Y`) with crisp sliding underline.
class SqModeTabs extends StatelessWidget {
  const SqModeTabs({
    super.key,
    required this.tabs,
    required this.selectedIndex,
    required this.onSelected,
    this.trailing,
    this.evenlySpaced = false,
  });

  final List<String> tabs;
  final int selectedIndex;
  final ValueChanged<int> onSelected;
  final Widget? trailing;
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
                    color: selected ? SqColors.primary : Colors.transparent,
                    width: 2.5,
                  ),
                ),
              )
            : null,
        child: AnimatedDefaultTextStyle(
          duration: SqMotion.fast,
          style: SqText.button.copyWith(
            fontSize: evenlySpaced ? 14 : 15.5,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected ? SqColors.ink : SqColors.inkMuted,
          ),
          child: Text(tabs[index]),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    SqThemeScope.watch(context);
    final safeIdx = tabs.isEmpty ? 0 : selectedIndex.clamp(0, tabs.length - 1);
    return Container(
      height: SqSize.controlHeight,
      decoration: BoxDecoration(
        color: SqColors.canvas,
        border: Border(bottom: BorderSide(color: SqColors.divider)),
      ),
      padding: const EdgeInsets.symmetric(horizontal: SqSpace.lg),
      child: Row(
        children: [
          if (evenlySpaced && tabs.isNotEmpty)
            Expanded(
              child: LayoutBuilder(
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
                        duration: SqMotion.medium,
                        curve: SqMotion.curve,
                        left: safeIdx * tabW,
                        bottom: 0,
                        width: tabW,
                        height: 2.5,
                        child: Container(
                          decoration: BoxDecoration(
                            color: SqColors.primary,
                            borderRadius: const BorderRadius.vertical(
                              top: Radius.circular(2),
                            ),
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
            )
          else
            Expanded(
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: tabs.length,
                separatorBuilder: (_, __) => const SizedBox(width: 22),
                itemBuilder: (context, index) =>
                    _buildTab(index, drawOwnUnderline: true),
              ),
            ),
          if (trailing != null) ...[
            const SizedBox(width: 8),
            trailing!,
          ],
        ],
      ),
    );
  }
}

/// Square #F2F2F2 search bar (40px height, 8px or pill radius) with search icon,
/// clear button, and optional barcode scanner trigger.
class SqSearchField extends StatelessWidget {
  const SqSearchField({
    super.key,
    required this.controller,
    required this.hintText,
    required this.onChanged,
    this.onSubmitted,
    this.onClear,
    this.onScanTap,
    this.pill = false,
  });

  final TextEditingController controller;
  final String hintText;
  final ValueChanged<String> onChanged;
  final ValueChanged<String>? onSubmitted;
  final VoidCallback? onClear;
  final VoidCallback? onScanTap;
  final bool pill;

  @override
  Widget build(BuildContext context) {
    SqThemeScope.watch(context);
    final radius = pill ? SqRadius.pill : SqRadius.md;
    return SizedBox(
      height: 40,
      child: TextField(
        controller: controller,
        onChanged: onChanged,
        onSubmitted: onSubmitted,
        textInputAction: TextInputAction.search,
        style: SqText.rowTitle.copyWith(fontSize: 14.5),
        decoration: InputDecoration(
          hintText: hintText,
          hintStyle: SqText.rowSubtitle.copyWith(fontSize: 14.5),
          prefixIcon: Icon(
            SqIcons.search,
            size: 18,
            color: SqColors.inkMuted,
          ),
          suffixIcon: ValueListenableBuilder<TextEditingValue>(
            valueListenable: controller,
            builder: (context, value, _) {
              return Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (value.text.isNotEmpty)
                    IconButton(
                      tooltip: MaterialLocalizations.of(context).deleteButtonTooltip,
                      padding: EdgeInsets.zero,
                      constraints:
                          const BoxConstraints(minWidth: 34, minHeight: 34),
                      icon: Icon(SqIcons.close,
                          size: 16, color: SqColors.inkMuted),
                      onPressed: () {
                        controller.clear();
                        onChanged('');
                        onClear?.call();
                      },
                    ),
                  if (onScanTap != null)
                    IconButton(
                      tooltip: 'Scan barcode',
                      padding: EdgeInsets.zero,
                      constraints:
                          const BoxConstraints(minWidth: 36, minHeight: 36),
                      icon: Icon(SqIcons.barcode,
                          size: 19, color: SqColors.ink),
                      onPressed: onScanTap,
                    ),
                ],
              );
            },
          ),
          filled: true,
          fillColor: SqColors.controlFill,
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
            borderSide: BorderSide(color: SqColors.ink, width: 1.4),
          ),
        ),
      ),
    );
  }
}

/// Square filter chip pill (36px height; outlined #E0E0E0 when inactive,
/// solid #111111 when selected).
class SqFilterChip extends StatelessWidget {
  const SqFilterChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.dotColor,
    this.trailingIcon,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final Color? dotColor;
  final IconData? trailingIcon;

  @override
  Widget build(BuildContext context) {
    SqThemeScope.watch(context);
    return SqPressScale(
      scale: 0.95,
      child: AnimatedContainer(
        duration: SqMotion.fast,
        curve: SqMotion.curve,
        decoration: ShapeDecoration(
          color: selected ? SqColors.primary : Colors.transparent,
          shape: StadiumBorder(
            side: selected
                ? BorderSide.none
                : BorderSide(color: SqColors.border),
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
                    if (dotColor != null) ...[
                      Container(
                        width: 7,
                        height: 7,
                        decoration: BoxDecoration(
                          color: dotColor,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 6),
                    ],
                    Text(
                      label,
                      style: SqText.rowTitle.copyWith(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: selected ? SqColors.onPrimary : SqColors.ink,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    if (trailingIcon != null) ...[
                      const SizedBox(width: 4),
                      Icon(
                        trailingIcon,
                        size: 16,
                        color:
                            selected ? SqColors.onPrimary : SqColors.inkMuted,
                      ),
                    ],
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

/// Square full-bleed flat hairline row (56–64px, 1px #EFEFEF bottom divider).
class SqRow extends StatelessWidget {
  const SqRow({
    super.key,
    required this.title,
    this.subtitle,
    this.leading,
    this.trailing,
    this.trailingText,
    this.onTap,
    this.onLongPress,
    this.showChevron = false,
    this.showDivider = true,
    this.minHeight = SqSize.rowHeight,
    this.titleColor,
    this.subtitleMaxLines = 1,
    this.backgroundColor,
  });

  final String title;
  final String? subtitle;
  final Widget? leading;
  final Widget? trailing;
  final String? trailingText;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final bool showChevron;
  final bool showDivider;
  final double minHeight;
  final Color? titleColor;
  final int subtitleMaxLines;
  final Color? backgroundColor;

  @override
  Widget build(BuildContext context) {
    SqThemeScope.watch(context);
    final trailingWidget = trailing ??
        (trailingText != null && trailingText!.isNotEmpty
            ? Text(
                trailingText!,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: SqText.rowAmount,
              )
            : null);
    return Container(
      decoration: BoxDecoration(
        color: backgroundColor ?? Colors.transparent,
        border: showDivider
            ? Border(bottom: BorderSide(color: SqColors.hairline))
            : null,
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          onLongPress: onLongPress,
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: minHeight),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                  horizontal: SqSpace.lg, vertical: 11),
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
                          style: SqText.rowTitle.copyWith(
                            color: titleColor ?? SqColors.ink,
                          ),
                        ),
                        if (subtitle != null && subtitle!.isNotEmpty) ...[
                          const SizedBox(height: 2),
                          Text(
                            subtitle!,
                            maxLines: subtitleMaxLines,
                            overflow: TextOverflow.ellipsis,
                            style: SqText.rowSubtitle,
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
                    Icon(
                      SqIcons.chevronRight,
                      size: 18,
                      color: SqColors.chevron,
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

/// Square section / date-group header bar.
class SqSectionHeader extends StatelessWidget {
  const SqSectionHeader({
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
    SqThemeScope.watch(context);
    return Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(
        SqSpace.lg,
        subtleBackground ? 9 : 16,
        SqSpace.lg,
        subtleBackground ? 9 : 8,
      ),
      decoration: BoxDecoration(
        color: subtleBackground ? SqColors.surfaceSubtle : Colors.transparent,
        border: subtleBackground
            ? Border(
                top: BorderSide(color: SqColors.hairline),
                bottom: BorderSide(color: SqColors.hairline),
              )
            : Border(bottom: BorderSide(color: SqColors.hairline)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              uppercase ? title.toUpperCase() : title,
              style: uppercase
                  ? SqText.sectionLabel
                  : SqText.rowSubtitle.copyWith(
                      fontWeight: FontWeight.w600,
                      color: SqColors.ink,
                    ),
            ),
          ),
          if (trailingWidget != null)
            trailingWidget!
          else if (trailing != null && trailing!.isNotEmpty)
            Text(
              trailing!,
              style: SqText.sectionLabel.copyWith(
                color: SqColors.ink,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
        ],
      ),
    );
  }
}

/// Square 2-letter monogram thumbnail (`Ba`, `Co`) for items & stores without photos.
class SqMonogram extends StatelessWidget {
  const SqMonogram({
    super.key,
    required this.name,
    this.size = 42,
    this.colored = false,
  });

  final String name;
  final double size;
  final bool colored;

  @override
  Widget build(BuildContext context) {
    SqThemeScope.watch(context);
    final bg = colored ? SqColors.toneFor(name) : SqColors.controlFill;
    final fg = colored ? Colors.white : SqColors.ink;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(SqRadius.sm),
      ),
      alignment: Alignment.center,
      child: Text(
        SqColors.monogramFor(name),
        style: SqText.rowAmount.copyWith(
          fontSize: size * 0.34,
          color: fg,
        ),
      ),
    );
  }
}

/// Authentic Square circular monogram avatar for people (customers, team, cashiers).
class SqAvatar extends StatelessWidget {
  const SqAvatar({
    super.key,
    required this.name,
    this.size = 40,
    this.colored = true,
  });

  final String name;
  final double size;
  final bool colored;

  static String initialsFor(String raw) {
    final parts = raw.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return '?';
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
    SqThemeScope.watch(context);
    final bg = colored ? SqColors.toneFor(name) : SqColors.controlFill;
    final fg = colored ? Colors.white : SqColors.ink;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: bg,
        shape: BoxShape.circle,
      ),
      alignment: Alignment.center,
      child: Text(
        initialsFor(name),
        style: SqText.rowAmount.copyWith(
          fontSize: size * 0.34,
          letterSpacing: 0.2,
          color: fg,
        ),
      ),
    );
  }
}

/// Square Retail POS rounded stock count capsule (`12`, `31`, amber low, red out).
class SqStockPill extends StatelessWidget {
  const SqStockPill({
    super.key,
    required this.label,
    this.tone = SqTone.neutral,
    this.onTap,
  });

  final String label;
  final SqTone tone;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    SqThemeScope.watch(context);
    final (bg, fg) = switch (tone) {
      SqTone.positive => (SqColors.positiveBg, SqColors.positiveFg),
      SqTone.warning => (SqColors.warningBg, SqColors.warningFg),
      SqTone.negative => (SqColors.negativeBg, SqColors.negativeFg),
      SqTone.neutral => (SqColors.controlFill, SqColors.ink),
    };
    return Material(
      color: bg,
      shape: const StadiumBorder(),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap == null
            ? null
            : () {
                HapticFeedback.selectionClick();
                onTap!();
              },
        child: Container(
          constraints: const BoxConstraints(minWidth: 36, minHeight: 24),
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
          alignment: Alignment.center,
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: SqText.caption.copyWith(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: fg,
            ),
          ),
        ),
      ),
    );
  }
}

/// Show a crisp Square monochrome floating pill toast notification.
/// Tone variants for [SqStatusPill].
enum SqTone { neutral, positive, warning, negative }

/// Compact monochrome/semantic Square status badge pill.
class SqStatusPill extends StatelessWidget {
  const SqStatusPill({
    super.key,
    required this.label,
    this.tone = SqTone.neutral,
  });

  final String label;
  final SqTone tone;

  @override
  Widget build(BuildContext context) {
    SqThemeScope.watch(context);
    final (bg, fg) = switch (tone) {
      SqTone.positive => (SqColors.positiveBg, SqColors.positiveFg),
      SqTone.warning => (SqColors.warningBg, SqColors.warningFg),
      SqTone.negative => (SqColors.negativeBg, SqColors.negativeFg),
      SqTone.neutral => (SqColors.controlFill, SqColors.inkSecondary),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(SqRadius.pill),
      ),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: SqText.sectionLabel.copyWith(
          fontSize: 10.5,
          letterSpacing: 0.2,
          color: fg,
        ),
      ),
    );
  }
}

/// Square flat hairline row with trailing adaptive toggle switch.
class SqSwitchRow extends StatelessWidget {
  const SqSwitchRow({
    super.key,
    required this.title,
    this.subtitle,
    required this.value,
    required this.onChanged,
    this.showDivider = true,
  });

  final String title;
  final String? subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;
  final bool showDivider;

  @override
  Widget build(BuildContext context) {
    SqThemeScope.watch(context);
    return Container(
      decoration: showDivider
          ? BoxDecoration(
              color: Colors.transparent,
              border: Border(bottom: BorderSide(color: SqColors.hairline)),
            )
          : null,
      padding: const EdgeInsets.symmetric(horizontal: SqSpace.lg, vertical: 8),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(title, style: SqText.rowTitle),
                if (subtitle != null && subtitle!.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(subtitle!, style: SqText.rowSubtitle),
                ],
              ],
            ),
          ),
          const SizedBox(width: 12),
          Switch.adaptive(
            value: value,
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }
}

/// Centered monochrome Square segmented control (2–3 options).
class SqSegmentedControl<T> extends StatelessWidget {
  const SqSegmentedControl({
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
    SqThemeScope.watch(context);
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: SqColors.controlFill,
        borderRadius: BorderRadius.circular(SqRadius.pill),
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
                  duration: SqMotion.fast,
                  curve: SqMotion.curve,
                  height: 36,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: opt.value == value
                        ? SqColors.primary
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(SqRadius.pill),
                  ),
                  child: Text(
                    opt.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: SqText.label.copyWith(
                      fontSize: 13,
                      color: opt.value == value
                          ? SqColors.onPrimary
                          : SqColors.inkMuted,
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

void showSqToast(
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
  final toastFg = isError ? Colors.white : SqColors.canvas;
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        backgroundColor: isError ? SqColors.destructiveFill : SqColors.ink,
        shape: const StadiumBorder(),
        duration: const Duration(seconds: 2),
        content: Row(
          children: [
            Icon(
              isError ? Icons.error_outline_rounded : SqIcons.check,
              size: 17,
              color: toastFg,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                message,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: SqText.rowTitle.copyWith(
                  color: toastFg,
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

/// Consistent monochrome Square confirmation sheet replacing stock AlertDialogs.
Future<bool> showSqConfirmSheet(
  BuildContext context, {
  required String title,
  String? message,
  required String confirmLabel,
  required String cancelLabel,
  bool destructive = true,
}) async {
  final result = await showModalBottomSheet<bool>(
    context: context,
    backgroundColor: SqColors.surface,
    builder: (ctx) => SafeArea(
      top: false,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SqModalHeader(title: title),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (message != null && message.trim().isNotEmpty) ...[
                  Text(message, style: SqText.rowSubtitle),
                  const SizedBox(height: 16),
                ] else
                  const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: SqOutlinedActionButton(
                        label: cancelLabel,
                        onPressed: () => Navigator.of(ctx).pop(false),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: destructive
                          ? SqSecondaryPillButton(
                              label: confirmLabel,
                              destructive: true,
                              height: SqSize.controlHeight,
                              onPressed: () => Navigator.of(ctx).pop(true),
                            )
                          : SqPrimaryPillButton(
                              label: confirmLabel,
                              height: SqSize.controlHeight,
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

/// Consistent keyboard-safe monochrome Square text-input sheet.
Future<String?> showSqTextInputSheet(
  BuildContext context, {
  required String title,
  required String label,
  String initialValue = '',
  required String saveLabel,
  required String cancelLabel,
}) async {
  final ctrl = TextEditingController(text: initialValue);
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    backgroundColor: SqColors.surface,
    builder: (ctx) => SqSheetScope(
      disposables: [ctrl],
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SqModalHeader(title: title),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      TextField(
                        controller: ctrl,
                        autofocus: true,
                        textInputAction: TextInputAction.done,
                        decoration: InputDecoration(labelText: label),
                        onSubmitted: (_) =>
                            Navigator.of(ctx).pop(ctrl.text.trim()),
                      ),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Expanded(
                            child: SqOutlinedActionButton(
                              label: cancelLabel,
                              onPressed: () => Navigator.of(ctx).pop(),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: SqPrimaryPillButton(
                              label: saveLabel,
                              height: SqSize.controlHeight,
                              onPressed: () =>
                                  Navigator.of(ctx).pop(ctrl.text.trim()),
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
        ),
      ),
    ),
  );
}
