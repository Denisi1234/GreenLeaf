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

/// Native Android Material 3 consumer bottom navigation bar:
/// - Clean `#FFFFFF` surface with gentle upward shadow and subtle top hairline
/// - Signature Material 3 active capsule pill (`56x30`) behind the selected icon
/// - Filled active icon + bold `AzaRoboto` label + live tabular count badge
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
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: Color(0x0A0F172A),
            blurRadius: 16,
            offset: Offset(0, -3),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 66,
          child: Row(
            children: List<Widget>.generate(items.length, (idx) {
              final item = items[idx];
              final selected = idx == currentIndex;
              final fgColor = selected
                  ? MarketplaceTheme.ink
                  : MarketplaceTheme.inkTertiary;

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
                            // Native Android Material 3 pill indicator
                            AnimatedContainer(
                              duration: AzaMotion.medium,
                              curve: AzaMotion.curve,
                              width: selected ? 54 : 34,
                              height: 30,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: selected
                                    ? MarketplaceTheme.positiveBg
                                    : Colors.transparent,
                                borderRadius:
                                    BorderRadius.circular(AzaRadius.pill),
                              ),
                                child: Stack(
                                  clipBehavior: Clip.none,
                                  children: [
                                    AnimatedScale(
                                      scale: selected ? 1.06 : 1.0,
                                      duration: AzaMotion.medium,
                                      curve: AzaMotion.curve,
                                      child: Icon(
                                        selected ? item.activeIcon : item.icon,
                                        size: 22,
                                        color: selected
                                            ? MarketplaceTheme.positiveFg
                                            : fgColor,
                                      ),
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
                                              minWidth: 17,
                                              minHeight: 17,
                                            ),
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 4,
                                              vertical: 1,
                                            ),
                                            decoration: BoxDecoration(
                                              color: MarketplaceTheme.primary,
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
                            ),
                            const SizedBox(height: 3),
                            AnimatedDefaultTextStyle(
                              duration: AzaMotion.fast,
                              style: AzaText.navLabel.copyWith(
                                color: selected
                                    ? MarketplaceTheme.ink
                                    : MarketplaceTheme.subInk,
                                fontSize: 11,
                                fontWeight: selected
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                              ),
                              child: Text(
                                item.label,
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
            }),
          ),
        ),
      ),
    );
  }
}
