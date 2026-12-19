import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../models/marketplace_models.dart';
import '../state/marketplace_state.dart';
import '../theme/marketplace_theme.dart';
import '../widgets/address_picker_sheet.dart';
import '../widgets/aza_ui.dart';
import '../widgets/floating_cart_bar.dart';
import '../widgets/minimal_thumb.dart';
import 'basket_screen.dart';
import 'favorites_screen.dart';
import 'item_detail_sheet.dart';
import 'search_screen.dart';
import 'shop_storefront_screen.dart';

/// Production consumer Home screen modeled on Wolt, Instacart & Bolt Market:
/// - Pure `#FFFFFF` canvas (zero gray-card-on-gray-canvas heaviness)
/// - Compact white address header + borderless `#F3F4F6` pill search bar with inline Map divider
/// - Studio object squircle category strip (`58x58` soft `#F6F7F9` tiles)
/// - Wolt-style `16:9` shop cards with overlapping store avatar badge, ETA pill & 1-line metadata
/// - Instacart-style borderless `1:1` product tiles with floating corner `+` button & price-first text
class DiscoverScreen extends StatelessWidget {
  const DiscoverScreen({
    super.key,
    required this.onOpenStoresTab,
    required this.onOpenBasket,
    this.onOpenStoresMap,
    this.onOrderPlaced,
    this.onOpenOrdersTab,
  });

  final VoidCallback onOpenStoresTab;
  final VoidCallback onOpenBasket;
  final VoidCallback? onOpenStoresMap;
  final VoidCallback? onOrderPlaced;
  final VoidCallback? onOpenOrdersTab;

  @override
  Widget build(BuildContext context) {
    final state = context.watch<MarketplaceState>();
    final sw = state.isSwahili;
    final shops = state.shops;
    final products = state.filteredProducts;
    final shortArea = state.selectedArea.split(',').first;
    final activeOrder = state.orders
        .where((o) => o.stage != OrderStage.completed)
        .firstOrNull;

    return ColoredBox(
      color: MarketplaceTheme.surface,
      child: Stack(
        children: [
          RefreshIndicator(
            color: MarketplaceTheme.positiveFg,
            backgroundColor: MarketplaceTheme.surface,
            onRefresh: () async {
              HapticFeedback.lightImpact();
              await state.refreshCatalog();
              if (context.mounted) {
                showAzaToast(
                  context,
                  sw ? 'Bei na maduka yamesasishwa' : 'Prices & shops refreshed',
                );
              }
            },
            child: CustomScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              slivers: <Widget>[
                // Compact Pure-White Address Header + Borderless Pill Search Bar
                SliverToBoxAdapter(
                  child: Container(
                    color: MarketplaceTheme.surface,
                    padding: const EdgeInsets.only(bottom: 10),
                    child: SafeArea(
                      bottom: false,
                      child: Column(
                        children: [
                          Padding(
                            padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
                            child: Row(
                              children: [
                                Expanded(
                                  child: GestureDetector(
                                    behavior: HitTestBehavior.opaque,
                                    onTap: () =>
                                        showAddressPickerSheet(context),
                                    child: Row(
                                      children: [
                                        Container(
                                          width: 34,
                                          height: 34,
                                          alignment: Alignment.center,
                                          decoration: const BoxDecoration(
                                            color: MarketplaceTheme.controlFill,
                                            shape: BoxShape.circle,
                                          ),
                                          child: const Icon(
                                            Icons.location_on_rounded,
                                            size: 17,
                                            color: MarketplaceTheme.ink,
                                          ),
                                        ),
                                        const SizedBox(width: 10),
                                        Flexible(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                sw ? 'Eneo' : 'Location',
                                                style: AzaText.caption.copyWith(
                                                  fontSize: 11,
                                                ),
                                              ),
                                              Row(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  Flexible(
                                                    child: Text(
                                                      shortArea,
                                                      maxLines: 1,
                                                      overflow:
                                                          TextOverflow.ellipsis,
                                                      style: AzaText.modalTitle
                                                          .copyWith(
                                                        fontSize: 15,
                                                      ),
                                                    ),
                                                  ),
                                                  const SizedBox(width: 2),
                                                  const Icon(
                                                    Icons
                                                        .keyboard_arrow_down_rounded,
                                                    size: 18,
                                                    color: MarketplaceTheme.ink,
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
                                AzaCircleButton(
                                  size: 38,
                                  iconSize: 19,
                                  icon: Icons.favorite_border_rounded,
                                  badgeCount: state.savedCount,
                                  tooltip: 'Saved',
                                  onTap: () {
                                    Navigator.of(context).push(
                                      MaterialPageRoute<void>(
                                        builder: (_) => const FavoritesScreen(),
                                      ),
                                    );
                                  },
                                ),
                              ],
                            ),
                          ),

                          // Instacart / Uber Eats Borderless Pill Search Bar + Inline Map Divider
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            child: Container(
                              height: 46,
                              decoration: BoxDecoration(
                                color: MarketplaceTheme.controlFill,
                                borderRadius:
                                    BorderRadius.circular(AzaRadius.pill),
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: InkWell(
                                      borderRadius: const BorderRadius.horizontal(
                                        left: Radius.circular(AzaRadius.pill),
                                      ),
                                      onTap: () {
                                        Navigator.of(context).push(
                                          MaterialPageRoute<void>(
                                            builder: (_) =>
                                                const SearchScreen(),
                                          ),
                                        );
                                      },
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 15,
                                        ),
                                        child: Row(
                                          children: [
                                            const Icon(
                                              Icons.search_rounded,
                                              size: 19,
                                              color: MarketplaceTheme.subInk,
                                            ),
                                            const SizedBox(width: 10),
                                            Expanded(
                                              child: Text(
                                                sw
                                                    ? 'Tafuta maduka au bidhaa...'
                                                    : 'Search shops, groceries, items...',
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: AzaText.rowSubtitle
                                                    .copyWith(fontSize: 14),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                  Container(
                                    width: 1,
                                    height: 22,
                                    color: MarketplaceTheme.border,
                                  ),
                                  InkWell(
                                    borderRadius: const BorderRadius.horizontal(
                                      right: Radius.circular(AzaRadius.pill),
                                    ),
                                    onTap: onOpenStoresMap ?? onOpenStoresTab,
                                    child: const Tooltip(
                                      message: 'View shops on map',
                                      child: Padding(
                                        padding: EdgeInsets.symmetric(
                                          horizontal: 14,
                                          vertical: 11,
                                        ),
                                        child: Icon(
                                          Icons.map_outlined,
                                          size: 19,
                                          color: MarketplaceTheme.ink,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),

                // Studio Object Squircle Category Strip (Wolt / Instacart pattern)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.only(top: 6, bottom: 6),
                    child: SizedBox(
                      height: 86,
                      child: ListView(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        scrollDirection: Axis.horizontal,
                        children: <({
                          String key,
                          String label,
                          String? asset,
                          IconData icon,
                        })>[
                          (
                            key: 'All',
                            label: sw ? 'Zote' : 'All',
                            asset: null,
                            icon: AzaIcons.shop,
                          ),
                          (
                            key: 'Cooking Essentials',
                            label: sw ? 'Mafuta' : 'Cooking Oil',
                            asset: 'assets/images/prod_oil.jpg',
                            icon: Icons.opacity_outlined,
                          ),
                          (
                            key: 'Grains & Flour',
                            label: sw ? 'Nafaka' : 'Grains',
                            asset: 'assets/images/prod_grains.jpg',
                            icon: Icons.grain_rounded,
                          ),
                          (
                            key: 'Dairy & Drinks',
                            label: sw ? 'Vinywaji' : 'Drinks',
                            asset: 'assets/images/prod_drinks.jpg',
                            icon: Icons.local_drink_outlined,
                          ),
                          (
                            key: 'Household Care',
                            label: sw ? 'Nyumbani' : 'Household',
                            asset: null,
                            icon: Icons.cleaning_services_outlined,
                          ),
                        ].map((cat) {
                          final selected = state.selectedCategory == cat.key;
                          return Padding(
                            padding: const EdgeInsets.only(right: 14),
                            child: _StudioCategoryTile(
                              label: cat.label,
                              asset: cat.asset,
                              icon: cat.icon,
                              selected: selected,
                              onTap: () => state.setCategory(cat.key),
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                  ),
                ),

                const SliverToBoxAdapter(
                  child: Divider(height: 1, color: MarketplaceTheme.hairline),
                ),

                // Live Active Order Tracker Strip (only visible while an order is active)
                if (activeOrder != null)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
                      child: Material(
                        color: MarketplaceTheme.surfaceSubtle,
                        borderRadius: BorderRadius.circular(14),
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          onTap: onOpenOrdersTab,
                          child: Container(
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: MarketplaceTheme.hairline,
                              ),
                            ),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 11,
                            ),
                            child: Row(
                              children: [
                                Container(
                                  width: 34,
                                  height: 34,
                                  alignment: Alignment.center,
                                  decoration: const BoxDecoration(
                                    color: MarketplaceTheme.positiveBg,
                                    shape: BoxShape.circle,
                                  ),
                                  child: const Icon(
                                    Icons.delivery_dining_rounded,
                                    size: 18,
                                    color: MarketplaceTheme.positiveFg,
                                  ),
                                ),
                                const SizedBox(width: 11),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        '${activeOrder.stage.label} · ${activeOrder.shopName}',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: AzaText.label.copyWith(
                                          fontSize: 13,
                                        ),
                                      ),
                                      const SizedBox(height: 1),
                                      Text(
                                        '${activeOrder.id} · ${activeOrder.etaLabel}',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: AzaText.caption,
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  sw ? 'Fuatilia' : 'Track',
                                  style: AzaText.label.copyWith(
                                    fontSize: 12.5,
                                    color: MarketplaceTheme.positiveFg,
                                  ),
                                ),
                                const Icon(
                                  Icons.chevron_right_rounded,
                                  size: 18,
                                  color: MarketplaceTheme.positiveFg,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),

                // Wolt / Bolt Food "Nearby shops" Horizontal Storefront Carousel
                SliverToBoxAdapter(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 18, 16, 12),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              sw ? 'Maduka ya Karibu' : 'Nearby shops',
                              style: AzaText.pageTitle.copyWith(fontSize: 19),
                            ),
                            GestureDetector(
                              onTap: onOpenStoresTab,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 5,
                                ),
                                decoration: BoxDecoration(
                                  color: MarketplaceTheme.controlFill,
                                  borderRadius:
                                      BorderRadius.circular(AzaRadius.pill),
                                ),
                                child: Text(
                                  sw ? 'Ona yote' : 'See all',
                                  style: AzaText.label.copyWith(fontSize: 12),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      SizedBox(
                        height: 214,
                        child: ListView.separated(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          scrollDirection: Axis.horizontal,
                          itemCount: shops.length,
                          separatorBuilder: (_, _) => const SizedBox(width: 14),
                          itemBuilder: (context, idx) {
                            final shop = shops[idx];
                            return _WoltShopCarouselCard(
                              shop: shop,
                              sw: sw,
                              isFavorite: state.isShopFavorite(shop.id),
                              onToggleFavorite: () =>
                                  state.toggleShopFavorite(shop.id),
                              onTap: () {
                                Navigator.of(context).push(
                                  MaterialPageRoute<void>(
                                    builder: (_) =>
                                        ShopStorefrontScreen(shop: shop),
                                  ),
                                );
                              },
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                ),

                // Instacart / Wolt Borderless 1:1 Retail Product Grid
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 22, 16, 12),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          sw ? 'Bidhaa Maarufu' : 'Popular products',
                          style: AzaText.pageTitle.copyWith(fontSize: 19),
                        ),
                        if (state.cartCount > 0)
                          GestureDetector(
                            onTap: onOpenBasket,
                            child: Text(
                              sw ? 'Linganisha kikapu' : 'Compare basket',
                              style: AzaText.label.copyWith(
                                color: MarketplaceTheme.positiveFg,
                              ),
                            ),
                          )
                        else
                          Text(
                            sw
                                ? 'Bidhaa ${products.length}'
                                : '${products.length} items',
                            style: AzaText.caption,
                          ),
                      ],
                    ),
                  ),
                ),

                if (products.isEmpty)
                  const SliverToBoxAdapter(
                    child: Padding(
                      padding: EdgeInsets.symmetric(vertical: 40),
                      child: Center(
                        child: Text(
                          'No products in this category yet.',
                          style: AzaText.rowSubtitle,
                        ),
                      ),
                    ),
                  )
                else
                  SliverPadding(
                    padding: EdgeInsets.fromLTRB(
                      16,
                      0,
                      16,
                      state.cartCount > 0 ? 94 : 28,
                    ),
                    sliver: SliverGrid(
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 2,
                        mainAxisSpacing: 18,
                        crossAxisSpacing: 12,
                        mainAxisExtent: 238,
                      ),
                      delegate: SliverChildBuilderDelegate(
                        (context, idx) {
                          final product = products[idx];
                          final best = state.lowestInStockListing(product.id);
                          final bestShop = best != null
                              ? state.shopById(best.shopId)
                              : null;
                          final qty = best != null
                              ? state.qtyInCartForListing(best.id)
                              : 0;
                          return _RetailProductTile(
                            product: product,
                            bestListing: best,
                            bestShop: bestShop,
                            qtyInCart: qty,
                            sw: sw,
                            isFavorite: state.isProductFavorite(product.id),
                            onToggleFavorite: () =>
                                state.toggleProductFavorite(product.id),
                            onTap: () => showItemDetailSheet(
                              context,
                              product,
                              preferredListing: best,
                            ),
                            onAdd: best == null
                                ? null
                                : () {
                                    HapticFeedback.selectionClick();
                                    state.addToCart(best, product);
                                  },
                            onIncrement: best == null
                                ? null
                                : () => state.updateCartQty(best.id, 1),
                            onDecrement: best == null
                                ? null
                                : () => state.updateCartQty(best.id, -1),
                          );
                        },
                        childCount: products.length,
                      ),
                    ),
                  ),
              ],
            ),
          ),

          // Gliding Floating Mini-Cart Pill
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: IgnorePointer(
              ignoring: state.cartCount <= 0,
              child: AnimatedSlide(
                offset:
                    state.cartCount > 0 ? Offset.zero : const Offset(0, 1.2),
                duration: const Duration(milliseconds: 240),
                curve: Curves.easeOutCubic,
                child: AnimatedOpacity(
                  opacity: state.cartCount > 0 ? 1 : 0,
                  duration: const Duration(milliseconds: 200),
                  child: FloatingCartBar(
                    floating: true,
                    onTap: () => showCheckoutSheet(
                      context,
                      onOrderPlaced: () => onOrderPlaced?.call(),
                    ),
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

class _StudioCategoryTile extends StatelessWidget {
  const _StudioCategoryTile({
    required this.label,
    required this.asset,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final String? asset;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () {
        HapticFeedback.selectionClick();
        onTap();
      },
      behavior: HitTestBehavior.opaque,
      child: SizedBox(
        width: 66,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AnimatedContainer(
              duration: AzaMotion.fast,
              width: 56,
              height: 56,
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: selected
                    ? MarketplaceTheme.positiveBg
                    : const Color(0xFFF6F7F9),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: selected
                      ? MarketplaceTheme.ink
                      : MarketplaceTheme.hairline,
                  width: selected ? 1.5 : 1,
                ),
              ),
              child: asset != null
                  ? ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: Image.asset(
                        asset!,
                        fit: BoxFit.contain,
                        cacheWidth: 140,
                        errorBuilder: (_, _, _) => Icon(
                          icon,
                          size: 22,
                          color: MarketplaceTheme.ink,
                        ),
                      ),
                    )
                  : Icon(
                      icon,
                      size: 22,
                      color: MarketplaceTheme.ink,
                    ),
            ),
            const SizedBox(height: 6),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: AzaText.caption.copyWith(
                fontSize: 11.5,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                color: selected
                    ? MarketplaceTheme.ink
                    : MarketplaceTheme.inkSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Real Wolt / Bolt Food Storefront Carousel Card:
/// - Clean `16:9` cover image (`borderRadius: 14`) with zero muddy dark gradient
/// - Top-left promo/price pill + top-right translucent white circle heart
/// - Overlapping store logo avatar (`38x38`, `2.5px` white ring) at bottom-left of cover
/// - Pure white 2-line metadata below: `[Shop Name]` + `[ETA pill]`, then `★ 4.8 · 1.2 km · Free delivery`
class _WoltShopCarouselCard extends StatelessWidget {
  const _WoltShopCarouselCard({
    required this.shop,
    required this.isFavorite,
    required this.onToggleFavorite,
    required this.onTap,
    this.sw = false,
  });

  final MarketplaceShop shop;
  final bool isFavorite;
  final VoidCallback onToggleFavorite;
  final VoidCallback onTap;
  final bool sw;

  @override
  Widget build(BuildContext context) {
    final deliveryText = shop.freeDeliveryOverTzs != null
        ? (sw ? 'Usafiri bure' : 'Free delivery')
        : formatTzs(shop.deliveryFeeTzs);

    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: SizedBox(
        width: 266,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              height: 152,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    height: 140,
                    child: ShopPhoto(
                      shopId: shop.id,
                      imageUrl: shop.imageUrl,
                      radius: 14,
                      fit: BoxFit.cover,
                    ),
                  ),
                  Positioned(
                    top: 10,
                    left: 10,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: shop.freeDeliveryOverTzs != null
                            ? MarketplaceTheme.positiveFg
                            : Colors.white.withValues(alpha: 0.95),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        shop.freeDeliveryOverTzs != null
                            ? (sw ? 'Usafiri 0 TZS' : '0 TZS delivery')
                            : (sw ? 'Bei za dukani' : 'In-store prices'),
                        style: AzaText.label.copyWith(
                          fontSize: 10.5,
                          color: shop.freeDeliveryOverTzs != null
                              ? Colors.white
                              : MarketplaceTheme.ink,
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    top: 8,
                    right: 8,
                    child: GestureDetector(
                      onTap: onToggleFavorite,
                      child: Container(
                        width: 32,
                        height: 32,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.94),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          isFavorite
                              ? Icons.favorite_rounded
                              : Icons.favorite_border_rounded,
                          size: 16,
                          color: isFavorite
                              ? MarketplaceTheme.danger
                              : MarketplaceTheme.ink,
                        ),
                      ),
                    ),
                  ),
                  // Overlapping Store Logo Badge
                  Positioned(
                    bottom: 0,
                    left: 12,
                    child: _ShopLogoBadge(name: shop.name, size: 38),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                Expanded(
                  child: Text(
                    shop.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AzaText.modalTitle.copyWith(fontSize: 15.5),
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3.5,
                  ),
                  decoration: BoxDecoration(
                    color: MarketplaceTheme.controlFill,
                    borderRadius: BorderRadius.circular(AzaRadius.pill),
                  ),
                  child: Text(
                    shop.etaMinutes,
                    style: AzaText.label.copyWith(fontSize: 11),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 3),
            Row(
              children: [
                const Icon(
                  Icons.star_rounded,
                  size: 14,
                  color: MarketplaceTheme.star,
                ),
                const SizedBox(width: 3),
                Text(
                  shop.rating.toStringAsFixed(1),
                  style: AzaText.label.copyWith(fontSize: 12),
                ),
                Expanded(
                  child: Text(
                    ' (${shop.reviewCount}) · ${shop.distanceKm.toStringAsFixed(1)} km · $deliveryText',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AzaText.caption.copyWith(fontSize: 12),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Real Instacart / Wolt Borderless `1:1` Retail Product Tile:
/// - No outer card border or shadow (sits cleanly on `#FFFFFF`)
/// - `1:1` `#F7F8FA` rounded (`14px`) product image stage
/// - Floating `+` / `[- 1 +]` button anchored at bottom-right corner of the image
/// - Price-first typography below image: Bold Price -> 2-line Title -> Unit/Shop
class _RetailProductTile extends StatelessWidget {
  const _RetailProductTile({
    required this.product,
    required this.bestListing,
    required this.bestShop,
    required this.qtyInCart,
    required this.isFavorite,
    required this.onToggleFavorite,
    required this.onTap,
    this.sw = false,
    this.onAdd,
    this.onIncrement,
    this.onDecrement,
  });

  final CanonicalProduct product;
  final ShopListing? bestListing;
  final MarketplaceShop? bestShop;
  final int qtyInCart;
  final bool isFavorite;
  final VoidCallback onToggleFavorite;
  final VoidCallback onTap;
  final bool sw;
  final VoidCallback? onAdd;
  final VoidCallback? onIncrement;
  final VoidCallback? onDecrement;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Stack(
              children: [
                Positioned.fill(
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF7F8FA),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: ProductPhoto(
                      skuKey: product.skuKey,
                      category: product.category,
                      imageUrl: product.imageUrl,
                      radius: 8,
                      fit: BoxFit.contain,
                    ),
                  ),
                ),
                Positioned(
                  top: 8,
                  right: 8,
                  child: GestureDetector(
                    onTap: onToggleFavorite,
                    child: Container(
                      width: 28,
                      height: 28,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.92),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        isFavorite
                            ? Icons.favorite_rounded
                            : Icons.favorite_border_rounded,
                        size: 15,
                        color: isFavorite
                            ? MarketplaceTheme.danger
                            : MarketplaceTheme.subInk,
                      ),
                    ),
                  ),
                ),
                if (bestListing != null)
                  Positioned(
                    right: 8,
                    bottom: 8,
                    child: _FloatingImageAddButton(
                      qtyInCart: qtyInCart,
                      onAdd: onAdd,
                      onIncrement: onIncrement,
                      onDecrement: onDecrement,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          // Row 1: Price ABOVE Name (Instacart / Uber Eats Grocery standard)
          Text(
            bestListing != null
                ? formatTzs(bestListing!.priceTzs)
                : (sw ? 'Imeisha' : 'Out of stock'),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AzaText.rowAmount.copyWith(
              fontSize: 15,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 2),
          // Row 2: Product Name (2 lines max)
          Text(
            '${product.brand} ${product.name}',
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: AzaText.rowTitle.copyWith(
              fontSize: 13,
              fontWeight: FontWeight.w500,
              height: 1.25,
            ),
          ),
          const SizedBox(height: 2),
          // Row 3: Weight / Size & Shop
          Text(
            bestShop != null
                ? '${product.sizeLabel} · ${bestShop!.name}'
                : product.sizeLabel,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AzaText.caption.copyWith(fontSize: 11.5),
          ),
        ],
      ),
    );
  }
}

class _FloatingImageAddButton extends StatelessWidget {
  const _FloatingImageAddButton({
    required this.qtyInCart,
    this.onAdd,
    this.onIncrement,
    this.onDecrement,
  });

  final int qtyInCart;
  final VoidCallback? onAdd;
  final VoidCallback? onIncrement;
  final VoidCallback? onDecrement;

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: AzaMotion.fast,
      child: qtyInCart > 0
          ? Container(
              key: const ValueKey<String>('qty'),
              height: 32,
              decoration: BoxDecoration(
                color: MarketplaceTheme.primary,
                borderRadius: BorderRadius.circular(AzaRadius.pill),
                boxShadow: MarketplaceTheme.dishDashShadow,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  GestureDetector(
                    onTap: onDecrement,
                    behavior: HitTestBehavior.opaque,
                    child: const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                      child: Icon(
                        Icons.remove_rounded,
                        size: 14,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  Text(
                    '$qtyInCart',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                      fontFeatures: AzaText.tabular,
                    ),
                  ),
                  GestureDetector(
                    onTap: onIncrement,
                    behavior: HitTestBehavior.opaque,
                    child: const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                      child: Icon(
                        Icons.add,
                        size: 14,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ],
              ),
            )
          : GestureDetector(
              key: const ValueKey<String>('add'),
              onTap: onAdd,
              child: Container(
                width: 34,
                height: 34,
                alignment: Alignment.center,
                decoration: const BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                  boxShadow: MarketplaceTheme.dishDashShadow,
                ),
                child: const Icon(
                  Icons.add,
                  size: 19,
                  color: MarketplaceTheme.ink,
                ),
              ),
            ),
    );
  }
}

class _ShopLogoBadge extends StatelessWidget {
  const _ShopLogoBadge({required this.name, this.size = 40});

  final String name;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: MarketplaceTheme.toneFor(name),
        borderRadius: BorderRadius.circular(11),
        border: Border.all(color: Colors.white, width: 2.5),
        boxShadow: const <BoxShadow>[
          BoxShadow(
            color: Color(0x1F0F172A),
            blurRadius: 8,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Text(
        MarketplaceTheme.monogramFor(name),
        style: TextStyle(
          color: Colors.white,
          fontSize: size * 0.36,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.3,
        ),
      ),
    );
  }
}

/// Full-width Wolt / Bolt Food Storefront Feed Card used in `StoresScreen` list view:
/// - Wide `16:9` cover image (`height: 158`, `radius: 14`)
/// - Overlapping store logo badge at bottom-left of cover photo
/// - Line 1: Bold Shop Name + `#F3F4F6` ETA pill
/// - Line 2: Single dot-separated metadata string (`★ 4.8 (124) · 1.2 km · Free delivery · 8 items`)
class AndroidShopListCard extends StatelessWidget {
  const AndroidShopListCard({
    super.key,
    required this.shop,
    required this.itemCount,
    required this.isFavorite,
    required this.onToggleFavorite,
    required this.onTap,
  });

  final MarketplaceShop shop;
  final int itemCount;
  final bool isFavorite;
  final VoidCallback onToggleFavorite;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final deliveryLabel = shop.freeDeliveryOverTzs != null
        ? 'Free delivery'
        : 'Delivery ${formatTzs(shop.deliveryFeeTzs)}';

    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              height: 168,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    height: 154,
                    child: ShopPhoto(
                      shopId: shop.id,
                      imageUrl: shop.imageUrl,
                      radius: 14,
                      fit: BoxFit.cover,
                    ),
                  ),
                  Positioned(
                    top: 10,
                    left: 10,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: shop.freeDeliveryOverTzs != null
                            ? MarketplaceTheme.positiveFg
                            : Colors.white.withValues(alpha: 0.95),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        shop.freeDeliveryOverTzs != null
                            ? '0 TZS delivery'
                            : 'In-store prices',
                        style: AzaText.label.copyWith(
                          fontSize: 11,
                          color: shop.freeDeliveryOverTzs != null
                              ? Colors.white
                              : MarketplaceTheme.ink,
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    top: 10,
                    right: 10,
                    child: GestureDetector(
                      onTap: onToggleFavorite,
                      child: Container(
                        width: 34,
                        height: 34,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.94),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          isFavorite
                              ? Icons.favorite_rounded
                              : Icons.favorite_border_rounded,
                          size: 17,
                          color: isFavorite
                              ? MarketplaceTheme.danger
                              : MarketplaceTheme.ink,
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    bottom: 0,
                    left: 14,
                    child: _ShopLogoBadge(name: shop.name, size: 42),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: Text(
                    shop.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AzaText.modalTitle.copyWith(fontSize: 16.5),
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: MarketplaceTheme.controlFill,
                    borderRadius: BorderRadius.circular(AzaRadius.pill),
                  ),
                  child: Text(
                    shop.etaMinutes,
                    style: AzaText.label.copyWith(fontSize: 11.5),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 3),
            Row(
              children: [
                const Icon(
                  Icons.star_rounded,
                  size: 14,
                  color: MarketplaceTheme.star,
                ),
                const SizedBox(width: 3),
                Text(
                  '${shop.rating.toStringAsFixed(1)} (${shop.reviewCount})',
                  style: AzaText.label.copyWith(fontSize: 12.5),
                ),
                Expanded(
                  child: Text(
                    ' · ${shop.distanceKm.toStringAsFixed(1)} km · $deliveryLabel · $itemCount items',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AzaText.caption.copyWith(fontSize: 12.5),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Clean 2-column Shop Grid Tile used in `StoresScreen` grid mode.
class AzaShopCard extends StatelessWidget {
  const AzaShopCard({
    super.key,
    required this.shop,
    required this.itemCount,
    required this.isFavorite,
    required this.onToggleFavorite,
    required this.onTap,
  });

  final MarketplaceShop shop;
  final int itemCount;
  final bool isFavorite;
  final VoidCallback onToggleFavorite;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned.fill(
                  bottom: 8,
                  child: ShopPhoto(
                    shopId: shop.id,
                    radius: 14,
                    fit: BoxFit.cover,
                  ),
                ),
                Positioned(
                  top: 8,
                  right: 8,
                  child: GestureDetector(
                    onTap: onToggleFavorite,
                    child: Container(
                      width: 30,
                      height: 30,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.94),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        isFavorite
                            ? Icons.favorite_rounded
                            : Icons.favorite_border_rounded,
                        size: 15,
                        color: isFavorite
                            ? MarketplaceTheme.danger
                            : MarketplaceTheme.ink,
                      ),
                    ),
                  ),
                ),
                Positioned(
                  bottom: 0,
                  left: 10,
                  child: _ShopLogoBadge(name: shop.name, size: 34),
                ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          Text(
            shop.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AzaText.rowTitle.copyWith(
              fontSize: 14.5,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            '★ ${shop.rating.toStringAsFixed(1)} · ${shop.distanceKm.toStringAsFixed(1)} km · ${shop.etaMinutes}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AzaText.caption.copyWith(fontSize: 11.5),
          ),
        ],
      ),
    );
  }
}
