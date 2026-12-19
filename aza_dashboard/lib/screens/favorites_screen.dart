import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../state/marketplace_state.dart';
import '../theme/marketplace_theme.dart';
import '../widgets/aza_ui.dart';
import '../widgets/minimal_thumb.dart';
import 'item_detail_sheet.dart';
import 'shop_storefront_screen.dart';

/// Saved Shops & Saved Products aligned with Aza POS (`AzaTopBar` + `AzaRow`).
class FavoritesScreen extends StatelessWidget {
  const FavoritesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<MarketplaceState>();
    final favShops = state.favoriteShops;
    final favProducts = state.favoriteProducts;

    return Scaffold(
      backgroundColor: MarketplaceTheme.canvas,
      body: Column(
        children: [
          AzaTopBar(
            title: 'Saved',
            subtitle: '${state.savedCount} items',
            showBack: true,
          ),
          Expanded(
            child: favShops.isEmpty && favProducts.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(32),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 64,
                            height: 64,
                            alignment: Alignment.center,
                            decoration: const BoxDecoration(
                              color: MarketplaceTheme.controlFill,
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.favorite_border_rounded,
                              size: 28,
                              color: MarketplaceTheme.ink,
                            ),
                          ),
                          const SizedBox(height: 16),
                          const Text(
                            'No saved shops or items yet',
                            style: AzaText.modalTitle,
                          ),
                          const SizedBox(height: 6),
                          const Text(
                            'Tap the heart icon on any shop or product to keep it here for fast reordering.',
                            textAlign: TextAlign.center,
                            style: AzaText.rowSubtitle,
                          ),
                        ],
                      ),
                    ),
                  )
                : ListView(
                    padding: const EdgeInsets.only(bottom: 28),
                    children: [
                      if (favShops.isNotEmpty) ...[
                        AzaSectionHeader(
                          title: 'SAVED SHOPS (${favShops.length})',
                          subtleBackground: true,
                        ),
                        ...favShops.map(
                          (shop) => AzaRow(
                            minHeight: 70,
                            leading: ShopPhoto(
                              shopId: shop.id,
                              imageUrl: shop.imageUrl,
                              width: 48,
                              height: 48,
                              radius: AzaRadius.md,
                            ),
                            title: shop.name,
                            subtitle:
                                '${shop.distanceKm.toStringAsFixed(1)} km · ${shop.etaMinutes} · ★ ${shop.rating.toStringAsFixed(1)}',
                            trailing: AzaCircleButton(
                              size: 34,
                              iconSize: 17,
                              icon: Icons.favorite_rounded,
                              iconColor: MarketplaceTheme.danger,
                              onTap: () => state.toggleShopFavorite(shop.id),
                            ),
                            onTap: () {
                              Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) =>
                                      ShopStorefrontScreen(shop: shop),
                                ),
                              );
                            },
                          ),
                        ),
                      ],
                      if (favProducts.isNotEmpty) ...[
                        AzaSectionHeader(
                          title: 'SAVED PRODUCTS (${favProducts.length})',
                          subtleBackground: true,
                        ),
                        ...favProducts.map((product) {
                          final best = state.lowestInStockListing(product.id);
                          final bestShop =
                              best != null ? state.shopById(best.shopId) : null;
                          return AzaRow(
                            minHeight: 70,
                            leading: Container(
                              width: 48,
                              height: 48,
                              padding: const EdgeInsets.all(4),
                              decoration: BoxDecoration(
                                color: MarketplaceTheme.surfaceSubtle,
                                borderRadius:
                                    BorderRadius.circular(AzaRadius.md),
                                border: Border.all(
                                  color: MarketplaceTheme.hairline,
                                ),
                              ),
                              child: ProductPhoto(
                                skuKey: product.skuKey,
                                category: product.category,
                                imageUrl: product.imageUrl,
                                radius: AzaRadius.sm,
                              ),
                            ),
                            title: '${product.brand} ${product.name}',
                            subtitle: best != null && bestShop != null
                                ? '${formatTzs(best.priceTzs)} · ${bestShop.name}'
                                : product.sizeLabel,
                            trailing: AzaCircleButton(
                              size: 34,
                              iconSize: 17,
                              icon: Icons.favorite_rounded,
                              iconColor: MarketplaceTheme.danger,
                              onTap: () =>
                                  state.toggleProductFavorite(product.id),
                            ),
                            onTap: () => showItemDetailSheet(
                              context,
                              product,
                              preferredListing: best,
                            ),
                          );
                        }),
                      ],
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}
