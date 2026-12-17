import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../state/marketplace_state.dart';
import '../theme/marketplace_theme.dart';
import 'aza_ui.dart';

/// Consumer floating mini-cart bar modeled on real Android delivery apps
/// (`Ordering.co` / `Cansaas` / Wolt): elevated dark pill floating cleanly
/// above the bottom edge with item count badge, shop name, and tabular total.
class FloatingCartBar extends StatelessWidget {
  const FloatingCartBar({
    super.key,
    required this.onTap,
    this.floating = false,
  });

  final VoidCallback onTap;
  final bool floating;

  @override
  Widget build(BuildContext context) {
    final state = context.watch<MarketplaceState>();
    if (state.cartCount <= 0) return const SizedBox.shrink();

    final sw = state.isSwahili;
    final shopName = state.primaryCartShop?.name ?? (sw ? 'Kikapu' : 'Basket');

    final pill = AzaPressScale(
      scale: 0.98,
      child: Container(
        decoration: BoxDecoration(
          color: MarketplaceTheme.primary,
          borderRadius: BorderRadius.circular(AzaRadius.pill),
          boxShadow: const <BoxShadow>[
            BoxShadow(
              color: Color(0x280F172A),
              blurRadius: 18,
              offset: Offset(0, 6),
            ),
          ],
        ),
        child: Material(
          color: Colors.transparent,
          shape: AzaRadius.actionShape,
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () {
              HapticFeedback.lightImpact();
              onTap();
            },
            child: SizedBox(
              height: 54,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  children: [
                    Container(
                      constraints: const BoxConstraints(
                        minWidth: 26,
                        minHeight: 26,
                      ),
                      padding: const EdgeInsets.symmetric(horizontal: 7),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: MarketplaceTheme.positiveFg,
                        borderRadius: BorderRadius.circular(AzaRadius.pill),
                      ),
                      child: AnimatedSwitcher(
                        duration: AzaMotion.fast,
                        transitionBuilder: (child, anim) => ScaleTransition(
                          scale: anim,
                          child: child,
                        ),
                        child: Text(
                          '${state.cartCount}',
                          key: ValueKey<int>(state.cartCount),
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                            fontFeatures: AzaText.tabular,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            sw ? 'Tazama Kikapu' : 'View Basket',
                            style: AzaText.button.copyWith(fontSize: 14),
                          ),
                          Text(
                            shopName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AzaText.caption.copyWith(
                              fontSize: 11,
                              color: Colors.white.withValues(alpha: 0.72),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      formatTzs(state.cartSubtotalTzs),
                      style: AzaText.button.copyWith(fontSize: 14.5),
                    ),
                    const SizedBox(width: 4),
                    const Icon(
                      Icons.chevron_right_rounded,
                      size: 18,
                      color: Colors.white,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );

    if (floating) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        child: pill,
      );
    }

    return Container(
      decoration: const BoxDecoration(
        color: MarketplaceTheme.surface,
        border: Border(top: BorderSide(color: MarketplaceTheme.hairline)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
          child: pill,
        ),
      ),
    );
  }
}
