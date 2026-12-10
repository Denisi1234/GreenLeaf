import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../service/pos_local_store.dart';
import '../core/square_core.dart';
import 'square_quick_switch_sheet.dart';

enum SquareTab { checkout, transactions, items, reports, more }

/// Main destinations for handheld and counter registers.
class SquareBottomNav extends StatelessWidget {
  const SquareBottomNav({
    super.key,
    required this.currentTab,
    required this.onChanged,
    this.sidebar = false,
  });

  final SquareTab currentTab;
  final ValueChanged<SquareTab> onChanged;
  final bool sidebar;

  @override
  Widget build(BuildContext context) {
    SqThemeScope.watch(context);
    final store = context.watch<PosLocalStore>();
    final sw = store.languageCode == 'sw';
    final cartLines = store.cartCount;

    final entries = <({
      SquareTab tab,
      String label,
      IconData icon,
      IconData activeIcon,
      int badge,
    })>[
      (
        tab: SquareTab.checkout,
        label: sw ? 'Mauzo' : 'Checkout',
        icon: SqIcons.checkout,
        activeIcon: SqIcons.checkoutActive,
        badge: currentTab == SquareTab.checkout ? 0 : cartLines,
      ),
      (
        tab: SquareTab.transactions,
        label: sw ? 'Miamala' : 'Transactions',
        icon: SqIcons.transactions,
        activeIcon: SqIcons.transactionsActive,
        badge: 0,
      ),
      (
        tab: SquareTab.items,
        label: sw ? 'Bidhaa' : 'Items',
        icon: SqIcons.items,
        activeIcon: SqIcons.itemsActive,
        badge: 0,
      ),
      (
        tab: SquareTab.reports,
        label: sw ? 'Ripoti' : 'Reports',
        icon: SqIcons.reports,
        activeIcon: SqIcons.reportsActive,
        badge: 0,
      ),
      (
        tab: SquareTab.more,
        label: sw ? 'Zaidi' : 'More',
        icon: SqIcons.more,
        activeIcon: SqIcons.moreActive,
        badge: 0,
      ),
    ];

    final tiles = [
      for (final entry in entries)
        _SquareNavTile(
          label: entry.label,
          icon: entry.tab == currentTab ? entry.activeIcon : entry.icon,
          selected: entry.tab == currentTab,
          badge: entry.badge,
          horizontal: sidebar,
          onTap: () {
            if (entry.tab == currentTab) return;
            HapticFeedback.selectionClick();
            onChanged(entry.tab);
          },
        ),
    ];

    if (sidebar) {
      final cashierName = store.currentUser?.name.trim().isNotEmpty == true
          ? store.currentUser!.name.trim()
          : (store.profile.ownerName.isNotEmpty
              ? store.profile.ownerName
              : (sw ? 'Mhudumu' : 'Cashier'));
      return Container(
        width: 192,
        decoration: BoxDecoration(
          color: SqColors.surfaceSubtle,
          border: Border(right: BorderSide(color: SqColors.divider)),
        ),
        child: SafeArea(
          right: false,
          child: Column(
            children: [
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(12, 16, 12, 16),
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(8, 0, 8, 20),
                      child: Row(
                        children: [
                          Image.asset(
                            'assets/images/app_logo.png',
                            width: 30,
                            height: 30,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              store.activeStoreName.isNotEmpty
                                  ? store.activeStoreName
                                  : 'Aza POS',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: SqText.modalTitle.copyWith(
                                color: SqColors.ink,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    for (final tile in tiles)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: tile,
                      ),
                  ],
                ),
              ),
              Divider(height: 1, thickness: 1, color: SqColors.divider),
              if (store.stores.length > 1)
                InkWell(
                  onTap: store.canSwitchStores
                      ? () => SquareBranchSwitcherSheet.show(context)
                      : null,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(14, 10, 12, 6),
                    child: Row(
                      children: [
                        Icon(SqIcons.store,
                            size: 16, color: SqColors.inkMuted),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            store.activeStoreName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: SqText.rowSubtitle.copyWith(
                              color: SqColors.ink,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                        if (store.canSwitchStores)
                          Icon(SqIcons.chevronRight,
                              size: 15, color: SqColors.inkMuted),
                      ],
                    ),
                  ),
                ),
              InkWell(
                onTap: () => SquareQuickSwitchSheet.show(context),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(14, 10, 12, 12),
                  child: Row(
                    children: [
                      SqAvatar(name: cashierName, size: 28),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          cashierName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: SqText.rowSubtitle.copyWith(
                            color: SqColors.ink,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      Icon(SqIcons.lock,
                          size: 15, color: SqColors.inkMuted),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Container(
      decoration: BoxDecoration(
        color: SqColors.canvas,
        border: Border(top: BorderSide(color: SqColors.divider, width: 1)),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 58,
          child: Row(
            children: [for (final tile in tiles) Expanded(child: tile)],
          ),
        ),
      ),
    );
  }
}

class _SquareNavTile extends StatelessWidget {
  const _SquareNavTile({
    required this.label,
    required this.icon,
    required this.selected,
    required this.badge,
    required this.horizontal,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final int badge;
  final bool horizontal;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected ? SqColors.ink : SqColors.inkMuted;
    return Tooltip(
      message: label,
      child: Semantics(
        button: true,
        selected: selected,
        label: label,
        child: Material(
          color: (horizontal && selected)
              ? SqColors.primaryTint
              : Colors.transparent,
          borderRadius: horizontal
              ? const BorderRadius.all(Radius.circular(SqRadius.md))
              : null,
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            splashColor: SqColors.active.splash,
            highlightColor: Colors.transparent,
            child: Padding(
              padding: horizontal
                  ? const EdgeInsets.symmetric(horizontal: 12, vertical: 13)
                  : EdgeInsets.zero,
              child: Flex(
                direction: horizontal ? Axis.horizontal : Axis.vertical,
                mainAxisAlignment: horizontal
                    ? MainAxisAlignment.start
                    : MainAxisAlignment.center,
                children: [
                  Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Icon(icon, size: 22, color: color),
                      if (badge > 0)
                        Positioned(
                          top: -5,
                          right: -10,
                          child: Container(
                            constraints: const BoxConstraints(
                              minWidth: 17,
                              minHeight: 17,
                            ),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 4,
                              vertical: 1,
                            ),
                            decoration: BoxDecoration(
                              color: SqColors.primary,
                              border: Border.all(
                                color: SqColors.canvas,
                                width: 1.5,
                              ),
                              borderRadius: const BorderRadius.all(
                                Radius.circular(99),
                              ),
                            ),
                            alignment: Alignment.center,
                            child: Text(
                              badge > 99 ? '99+' : '$badge',
                              style: TextStyle(
                                color: SqColors.onPrimary,
                                fontSize: 9.5,
                                fontWeight: FontWeight.w700,
                                height: 1.1,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                  SizedBox(
                    width: horizontal ? 14 : null,
                    height: horizontal ? null : 3,
                  ),
                  AnimatedDefaultTextStyle(
                    duration: const Duration(milliseconds: 150),
                    style: SqText.navLabel.copyWith(
                      color: color,
                      fontSize: horizontal ? 14 : 11.5,
                      fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                    ),
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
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
