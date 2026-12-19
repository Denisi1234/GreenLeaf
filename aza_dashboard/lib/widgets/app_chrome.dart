import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/marketplace_theme.dart';
import 'aza_ui.dart';

class BottomNavItem {
  const BottomNavItem({
    required this.icon,
    required this.activeIcon,
    required this.label,
    this.badgeCount = 0,
  });

  final IconData icon;
  final IconData activeIcon;
  final String label;
  final int badgeCount;
}

/// Real production marketplace bottom tab bar (Wolt / Instacart / Uber Eats):
/// - Pure `#FFFFFF` surface with a crisp `1px` top hairline (no muddy shadow or heavy pill)
/// - Crisp `23px` filled/outlined icon transition + `11px` tight label
/// - High-contrast `#111827` active state and `#9CA3AF` inactive state
class AppBottomNav extends StatelessWidget {
  const AppBottomNav({
    super.key,
    required this.currentIndex,
    required this.items,
    required this.onTap,
  });

  final int currentIndex;
  final List<BottomNavItem> items;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: MarketplaceTheme.surface,
        border: Border(
          top: BorderSide(color: MarketplaceTheme.hairline, width: 1),
        ),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 60,
          child: Row(
            children: List<Widget>.generate(items.length, (idx) {
              final item = items[idx];
              final selected = idx == currentIndex;

              return Expanded(
                child: Tooltip(
                  message: item.label,
                  child: Semantics(
                    button: true,
                    selected: selected,
                    label: item.label,
                    child: Material(
                      color: Colors.transparent,
                      child: InkWell(
                        onTap: () {
                          if (selected) return;
                          HapticFeedback.selectionClick();
                          onTap(idx);
                        },
                        splashColor: MarketplaceTheme.splash,
                        highlightColor: Colors.transparent,
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Stack(
                              clipBehavior: Clip.none,
                              children: [
                                Icon(
                                  selected ? item.activeIcon : item.icon,
                                  size: 23,
                                  color: selected
                                      ? MarketplaceTheme.ink
                                      : MarketplaceTheme.inkTertiary,
                                ),
                                if (item.badgeCount > 0)
                                  Positioned(
                                    top: -5,
                                    right: -10,
                                    child: AnimatedSwitcher(
                                      duration: AzaMotion.fast,
                                      transitionBuilder: (child, anim) =>
                                          ScaleTransition(
                                        scale: anim,
                                        child: child,
                                      ),
                                      child: Container(
                                        key: ValueKey<int>(item.badgeCount),
                                        constraints: const BoxConstraints(
                                          minWidth: 16,
                                          minHeight: 16,
                                        ),
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 4,
                                          vertical: 1,
                                        ),
                                        decoration: BoxDecoration(
                                          color: MarketplaceTheme.positiveFg,
                                          border: Border.all(
                                            color: MarketplaceTheme.surface,
                                            width: 1.5,
                                          ),
                                          borderRadius:
                                              BorderRadius.circular(99),
                                        ),
                                        alignment: Alignment.center,
                                        child: Text(
                                          item.badgeCount > 99
                                              ? '99+'
                                              : '${item.badgeCount}',
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 9.5,
                                            fontWeight: FontWeight.w700,
                                            height: 1.1,
                                            fontFeatures: AzaText.tabular,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 3),
                            Text(
                              item.label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AzaText.navLabel.copyWith(
                                color: selected
                                    ? MarketplaceTheme.ink
                                    : MarketplaceTheme.inkTertiary,
                                fontSize: 11,
                                fontWeight: selected
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              );
            }),
          ),
        ),
      ),
    );
  }
}
