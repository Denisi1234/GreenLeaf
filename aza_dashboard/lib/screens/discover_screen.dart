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

/// Calm, clean Android consumer Home screen:
/// - Clean white header with Aza logo, tappable Location selector & Saved button
/// - Capsule Search bar + Map shortcut
/// - Minimal single-row Category pill filter strip
/// - Single uncluttered "Nearby shops" horizontal carousel (no duplicate list)
/// - Clean, airy 2-column "Popular products" studio grid with unobstructed photos
///   and bottom-aligned Price + circular quick-add stepper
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
      color: MarketplaceTheme.homeCanvas,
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
                // Calm White Top Header + Capsule Search Bar
                SliverToBoxAdapter(
                  child: Container(
                    color: MarketplaceTheme.surface,
                    padding: const EdgeInsets.only(bottom: 14),
                    child: SafeArea(
                      bottom: false,
                      child: Column(
                        children: [
                          Padding(
                            padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
                            child: Row(
                              children: [
                                Image.asset(
                                  'assets/images/app_logo.png',
                                  width: 28,
                                  height: 28,
                                  errorBuilder: (_, _, _) => const Icon(
                                    AzaIcons.shopActive,
                                    size: 24,
                                    color: MarketplaceTheme.ink,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: GestureDetector(
                                    behavior: HitTestBehavior.opaque,
                                    onTap: () =>
                                        showAddressPickerSheet(context),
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
                                            const Icon(
                                              Icons.location_on_rounded,
                                              size: 14,
                                              color:
                                                  MarketplaceTheme.positiveFg,
                                            ),
                                            const SizedBox(width: 3),
                                            Flexible(
                                              child: Text(
                                                shortArea,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: AzaText.modalTitle
                                                    .copyWith(fontSize: 15.5),
                                              ),
                                            ),
                                            const Icon(
                                              Icons.keyboard_arrow_down_rounded,
                                              size: 18,
                                              color: MarketplaceTheme.ink,
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                                AzaCircleButton(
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

                          // Capsule Search + Map Shortcut
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            child: Row(
                              children: [
                                Expanded(
                                  child: AzaPressScale(
                                    scale: 0.99,
                                    child: Material(
                                      color: MarketplaceTheme.controlFill,
                                      shape: const StadiumBorder(),
                                      clipBehavior: Clip.antiAlias,
                                      child: InkWell(
                                        onTap: () {
                                          Navigator.of(context).push(
                                            MaterialPageRoute<void>(
                                              builder: (_) =>
                                                  const SearchScreen(),
                                            ),
                                          );
                                        },
                                        child: SizedBox(
                                          height: 44,
                                          child: Padding(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 14,
                                            ),
                                            child: Row(
                                              children: [
                                                const Icon(
                                                  Icons.search_rounded,
                                                  size: 19,
                                                  color:
                                                      MarketplaceTheme.subInk,
                                                ),
                                                const SizedBox(width: 10),
                                                Expanded(
                                                  child: Text(
                                                    sw
                                                        ? 'Tafuta bidhaa au maduka...'
                                                        : 'Search shops or products...',
                                                    maxLines: 1,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style: AzaText.rowSubtitle
                                                        .copyWith(fontSize: 14),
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
                                const SizedBox(width: 10),
                                AzaCircleButton(
                                  size: 44,
                                  iconSize: 19,
                                  icon: Icons.map_outlined,
                                  tooltip: 'View shops on map',
                                  onTap: onOpenStoresMap ?? onOpenStoresTab,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),

                // Minimal Single-Row Category Pills
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.only(top: 14, bottom: 4),
                    child: SizedBox(
                      height: 36,
                      child: ListView(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        scrollDirection: Axis.horizontal,
                        children: <(String, String)>[
                          ('All', sw ? 'Zote' : 'All'),
                          ('Cooking Essentials', sw ? 'Mafuta' : 'Oil'),
                          ('Grains & Flour', sw ? 'Nafaka' : 'Grains'),
                          ('Dairy & Drinks', sw ? 'Vinywaji' : 'Drinks'),
                          ('Household Care', sw ? 'Nyumbani' : 'Household'),
                        ].map((cat) {
                          final selected = state.selectedCategory == cat.$1;
                          return Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: _CleanCategoryPill(
                              label: cat.$2,
                              selected: selected,
                              onTap: () => state.setCategory(cat.$1),
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                  ),
                ),

                // Live Active Order Tracker Pill (only visible while an order is active)
                if (activeOrder != null)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
                      child: AzaPressScale(
                        scale: 0.99,
                        child: Container(
                          decoration: MarketplaceTheme.elevatedCard(
                            radius: AzaRadius.lg,
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: Material(
                            color: Colors.transparent,
                            child: InkWell(
                              onTap: onOpenOrdersTab,
                              child: Padding(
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
                    ),
                  ),

                // Clean Uncluttered "Nearby shops" Horizontal Carousel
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
                              style: AzaText.pageTitle.copyWith(fontSize: 18.5),
                            ),
                            GestureDetector(
                              onTap: onOpenStoresTab,
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    sw ? 'Ona yote' : 'See all',
                                    style: AzaText.label.copyWith(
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
                          ],
                        ),
                      ),
                      SizedBox(
                        height: 214,
                        child: ListView.separated(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          scrollDirection: Axis.horizontal,
                          itemCount: shops.length,
                          separatorBuilder: (_, _) => const SizedBox(width: 12),
                          itemBuilder: (context, idx) {
                            final shop = shops[idx];
                            return _CleanShopCard(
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

                // Clean 2-Column "Popular products" Grid right on Home
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 24, 16, 12),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          sw ? 'Bidhaa Maarufu' : 'Popular products',
                          style: AzaText.pageTitle.copyWith(fontSize: 18.5),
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
                        mainAxisSpacing: 12,
                        crossAxisSpacing: 12,
                        mainAxisExtent: 246,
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
                          return _CleanProductGridCard(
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

class _CleanCategoryPill extends StatelessWidget {
  const _CleanCategoryPill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return AzaPressScale(
      scale: 0.95,
      child: GestureDetector(
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        child: AnimatedContainer(
          duration: AzaMotion.fast,
          padding: const EdgeInsets.symmetric(horizontal: 15),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected
                ? MarketplaceTheme.primary
                : MarketplaceTheme.surface,
            borderRadius: BorderRadius.circular(AzaRadius.pill),
            boxShadow: selected ? null : MarketplaceTheme.cardShadow,
          ),
          child: Text(
            label,
            style: AzaText.label.copyWith(
              fontSize: 13,
              color: selected ? Colors.white : MarketplaceTheme.ink,
            ),
          ),
        ),
      ),
    );
  }
}

class _CleanShopCard extends StatelessWidget {
  const _CleanShopCard({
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
    return AzaPressScale(
      scale: 0.98,
      child: Container(
        width: 256,
        decoration: MarketplaceTheme.elevatedCard(radius: 18),
        clipBehavior: Clip.antiAlias,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  height: 118,
                  width: double.infinity,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      ShopPhoto(
                        shopId: shop.id,
                        radius: 0,
                        fit: BoxFit.cover,
                      ),
                      const DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: <Color>[
                              Color(0x14000000),
                              Color(0x00000000),
                              Color(0x36000000),
                            ],
                          ),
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
                            decoration: const BoxDecoration(
                              color: Colors.white,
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
                      Positioned(
                        bottom: 8,
                        left: 10,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3.5,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.94),
                            borderRadius: BorderRadius.circular(AzaRadius.pill),
                          ),
                          child: Text(
                            shop.etaMinutes,
                            style: AzaText.label.copyWith(fontSize: 10.5),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              shop.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AzaText.modalTitle.copyWith(fontSize: 15),
                            ),
                          ),
                          const SizedBox(width: 6),
                          const Icon(
                            Icons.star_rounded,
                            size: 14,
                            color: MarketplaceTheme.star,
                          ),
                          const SizedBox(width: 2),
                          Text(
                            shop.rating.toStringAsFixed(1),
                            style: AzaText.label.copyWith(fontSize: 12),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${shop.distanceKm.toStringAsFixed(1)} km · ${shop.category}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AzaText.caption,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        shop.freeDeliveryOverTzs != null
                            ? (sw
                                ? 'Usafiri bure juu ya ${formatShortTzs(shop.freeDeliveryOverTzs!)}'
                                : 'Free delivery over ${formatShortTzs(shop.freeDeliveryOverTzs!)}')
                            : (sw
                                ? 'Usafiri ${formatTzs(shop.deliveryFeeTzs)}'
                                : 'Delivery ${formatTzs(shop.deliveryFeeTzs)}'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AzaText.caption.copyWith(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: shop.freeDeliveryOverTzs != null
                              ? MarketplaceTheme.positiveFg
                              : MarketplaceTheme.inkSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Ultra-clean 2-column Home Product Card:
/// - Unobstructed studio photo stage with generous padding & subtle corner heart
/// - Crisp title + single-line size/shop subtitle
/// - Clean bottom row pairing bold tabular price with an inline `+` / `- 1 +` pill
class _CleanProductGridCard extends StatelessWidget {
  const _CleanProductGridCard({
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
    return AzaPressScale(
      scale: 0.98,
      child: AnimatedContainer(
        duration: AzaMotion.fast,
        decoration: MarketplaceTheme.elevatedCard(
          radius: 18,
          highlighted: qtyInCart > 0,
        ),
        clipBehavior: Clip.antiAlias,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Unobstructed studio product stage
                  Expanded(
                    child: Stack(
                      children: [
                        Positioned.fill(
                          child: Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: MarketplaceTheme.surfaceSubtle,
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: ProductPhoto(
                              skuKey: product.skuKey,
                              category: product.category,
                              radius: AzaRadius.sm,
                              fit: BoxFit.contain,
                            ),
                          ),
                        ),
                        Positioned(
                          top: 6,
                          right: 6,
                          child: GestureDetector(
                            onTap: onToggleFavorite,
                            child: Container(
                              width: 28,
                              height: 28,
                              alignment: Alignment.center,
                              decoration: const BoxDecoration(
                                color: Colors.white,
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
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    '${product.brand} ${product.name}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AzaText.label.copyWith(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    bestShop != null
                        ? '${product.sizeLabel} · ${bestShop!.name}'
                        : product.sizeLabel,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AzaText.caption.copyWith(fontSize: 11.5),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(
                        child: Text(
                          bestListing != null
                              ? formatTzs(bestListing!.priceTzs)
                              : (sw ? 'Imeisha' : 'Out of stock'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AzaText.rowAmount.copyWith(fontSize: 14.5),
                        ),
                      ),
                      if (bestListing != null) ...[
                        const SizedBox(width: 6),
                        AnimatedSwitcher(
                          duration: AzaMotion.fast,
                          child: qtyInCart > 0
                              ? Container(
                                  key: const ValueKey<String>('qty'),
                                  height: 30,
                                  decoration: BoxDecoration(
                                    color: MarketplaceTheme.primary,
                                    borderRadius:
                                        BorderRadius.circular(AzaRadius.pill),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      GestureDetector(
                                        onTap: onDecrement,
                                        child: const Padding(
                                          padding: EdgeInsets.symmetric(
                                            horizontal: 6,
                                          ),
                                          child: Icon(
                                            Icons.remove_rounded,
                                            size: 13,
                                            color: Colors.white,
                                          ),
                                        ),
                                      ),
                                      Text(
                                        '$qtyInCart',
                                        style: const TextStyle(
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w700,
                                          color: Colors.white,
                                          fontFeatures: AzaText.tabular,
                                        ),
                                      ),
                                      GestureDetector(
                                        onTap: onIncrement,
                                        child: const Padding(
                                          padding: EdgeInsets.symmetric(
                                            horizontal: 6,
                                          ),
                                          child: Icon(
                                            Icons.add_rounded,
                                            size: 13,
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
                                    width: 30,
                                    height: 30,
                                    alignment: Alignment.center,
                                    decoration: const BoxDecoration(
                                      color: MarketplaceTheme.primary,
                                      shape: BoxShape.circle,
                                    ),
                                    child: const Icon(
                                      Icons.add_rounded,
                                      size: 17,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                        ),
                      ],
                    ],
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

/// Elevated Android horizontal Shop card used in `StoresScreen`.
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
    return AzaPressScale(
      scale: 0.99,
      child: Container(
        decoration: MarketplaceTheme.elevatedCard(radius: AzaRadius.lg),
        clipBehavior: Clip.antiAlias,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  ShopPhoto(
                    shopId: shop.id,
                    width: 82,
                    height: 82,
                    radius: AzaRadius.md,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                shop.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AzaText.modalTitle.copyWith(
                                  fontSize: 15.5,
                                ),
                              ),
                            ),
                            GestureDetector(
                              onTap: onToggleFavorite,
                              child: Padding(
                                padding: const EdgeInsets.only(left: 6),
                                child: Icon(
                                  isFavorite
                                      ? Icons.favorite_rounded
                                      : Icons.favorite_border_rounded,
                                  size: 19,
                                  color: isFavorite
                                      ? MarketplaceTheme.danger
                                      : MarketplaceTheme.inkTertiary,
                                ),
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
                              style: AzaText.label.copyWith(fontSize: 12),
                            ),
                            Expanded(
                              child: Text(
                                ' · ${shop.etaMinutes} · ${shop.distanceKm.toStringAsFixed(1)} km',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AzaText.caption.copyWith(fontSize: 12),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${shop.category} · ${shop.area.split(',').first}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AzaText.caption.copyWith(fontSize: 11.5),
                        ),
                        const SizedBox(height: 7),
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          children: [
                            if (shop.freeDeliveryOverTzs != null)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: MarketplaceTheme.positiveBg,
                                  borderRadius:
                                      BorderRadius.circular(AzaRadius.pill),
                                ),
                                child: const Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.local_shipping_outlined,
                                      size: 11.5,
                                      color: MarketplaceTheme.positiveFg,
                                    ),
                                    SizedBox(width: 4),
                                    Text(
                                      'Free delivery',
                                      style: TextStyle(
                                        fontFamily: AzaText.fontFamily,
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w700,
                                        color: MarketplaceTheme.positiveFg,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: MarketplaceTheme.surfaceSubtle,
                                borderRadius:
                                    BorderRadius.circular(AzaRadius.pill),
                              ),
                              child: Text(
                                '$itemCount items',
                                style: AzaText.caption.copyWith(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w600,
                                  color: MarketplaceTheme.inkSecondary,
                                ),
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
}

/// Elevated 2-column Shop Grid Card used in `StoresScreen`.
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
    return AzaPressScale(
      scale: 0.98,
      child: Container(
        decoration: MarketplaceTheme.elevatedCard(radius: AzaRadius.lg),
        clipBehavior: Clip.antiAlias,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Stack(
                      children: [
                        Positioned.fill(
                          child: ShopPhoto(
                            shopId: shop.id,
                            radius: AzaRadius.md,
                            fit: BoxFit.cover,
                          ),
                        ),
                        Positioned(
                          top: 6,
                          right: 6,
                          child: GestureDetector(
                            onTap: onToggleFavorite,
                            child: Container(
                              width: 30,
                              height: 30,
                              alignment: Alignment.center,
                              decoration: const BoxDecoration(
                                color: Colors.white,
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
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    shop.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AzaText.rowTitle.copyWith(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '$itemCount items · ${shop.etaMinutes}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AzaText.caption,
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${shop.distanceKm.toStringAsFixed(1)} km',
                          style: AzaText.rowAmount.copyWith(fontSize: 13),
                        ),
                      ),
                      const Icon(
                        Icons.star_rounded,
                        size: 15,
                        color: MarketplaceTheme.star,
                      ),
                      const SizedBox(width: 2),
                      Text(
                        shop.rating.toStringAsFixed(1),
                        style: AzaText.label.copyWith(fontSize: 12.5),
                      ),
                    ],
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
