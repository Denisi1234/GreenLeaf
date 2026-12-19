import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../models/marketplace_models.dart';
import '../state/marketplace_state.dart';
import '../theme/marketplace_theme.dart';
import '../widgets/aza_ui.dart';
import '../widgets/floating_cart_bar.dart';
import '../widgets/minimal_thumb.dart';
import 'basket_screen.dart';
import 'item_detail_sheet.dart';
import 'shop_storefront_screen.dart';
import 'shopping_list_screen.dart';

/// Production Search screen modeled on Instacart & Wolt:
/// - Pure `#FFFFFF` canvas + borderless `#F3F4F6` pill search input
/// - Universal grocery staple quick-chips (no hardcoded neighborhood names)
/// - Instant `+` / `[- 1 +]` quick-add stepper directly on product search rows
/// - Docked `FloatingCartBar` so shoppers can add multiple items & open basket
class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final TextEditingController _ctrl = TextEditingController();
  String _query = '';

  static const List<String> _trendingTerms = <String>[
    'Cooking Oil',
    'Sembe',
    'Sugar',
    'Milk',
    'Rice',
    'Water',
    'Omo',
  ];

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _showBarcodeLookupSheet(
    BuildContext context,
    MarketplaceState state,
  ) async {
    final codeCtrl = TextEditingController();
    String? err;

    await showAzaModalSheet<void>(
      context: context,
      builder: (ctx) => AzaSheetScope(
        disposables: <ChangeNotifier>[codeCtrl],
        builder: (ctx) => StatefulBuilder(
          builder: (ctx, setSheet) {
            return Padding(
              padding: EdgeInsets.only(
                bottom: MediaQuery.viewInsetsOf(ctx).bottom,
              ),
              child: SafeArea(
                top: false,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const AzaModalHeader(
                      title: 'Check price by barcode',
                      subtitle: 'Compare nearby shop prices for an exact item',
                    ),
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          TextField(
                            controller: codeCtrl,
                            autofocus: true,
                            decoration: const InputDecoration(
                              labelText: 'Barcode or item code',
                              hintText: 'Example: 6201001 or KORE-1L',
                              prefixIcon: Icon(
                                Icons.qr_code_2_rounded,
                                size: 20,
                              ),
                            ),
                            onChanged: (_) {
                              if (err != null) setSheet(() => err = null);
                            },
                          ),
                          if (err != null) ...[
                            const SizedBox(height: 8),
                            Text(
                              err!,
                              style: AzaText.caption.copyWith(
                                color: MarketplaceTheme.danger,
                              ),
                            ),
                          ],
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: state.allProducts
                                .where((p) => p.barcode != null)
                                .take(4)
                                .map((p) {
                              return AzaFilterChip(
                                label: '${p.brand} (${p.barcode})',
                                selected: false,
                                onTap: () {
                                  codeCtrl.text = p.barcode!;
                                  setSheet(() => err = null);
                                },
                              );
                            }).toList(),
                          ),
                          const SizedBox(height: 16),
                          AzaPrimaryPillButton(
                            label: 'Compare prices',
                            onPressed: () {
                              final prod = state.findProductByBarcodeOrCode(
                                codeCtrl.text,
                              );
                              if (prod == null) {
                                setSheet(
                                  () => err =
                                      'No matching item found for that barcode.',
                                );
                                return;
                              }
                              final best = state.lowestInStockListing(prod.id);
                              Navigator.of(ctx).pop();
                              showItemDetailSheet(
                                context,
                                prod,
                                preferredListing: best,
                              );
                            },
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<MarketplaceState>();
    final sw = state.isSwahili;
    final q = _query.trim().toLowerCase();

    final matchedShops = state.allShops.where((s) {
      if (q.isEmpty) return false;
      return s.name.toLowerCase().contains(q) ||
          s.area.toLowerCase().contains(q) ||
          s.category.toLowerCase().contains(q);
    }).toList();

    final matchedProducts = state.allProducts.where((p) {
      if (q.isEmpty) return false;
      return p.name.toLowerCase().contains(q) ||
          p.brand.toLowerCase().contains(q) ||
          p.sizeLabel.toLowerCase().contains(q) ||
          p.category.toLowerCase().contains(q) ||
          (p.barcode != null && p.barcode!.toLowerCase().contains(q));
    }).toList();

    return Scaffold(
      backgroundColor: MarketplaceTheme.surface,
      body: Column(
        children: [
          AzaTopBar(
            title: sw ? 'Tafuta' : 'Search',
            showBack: true,
            showDivider: false,
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            child: AzaSearchField(
              controller: _ctrl,
              autofocus: true,
              pill: true,
              hintText: sw
                  ? 'Tafuta maduka, bidhaa au msimbopau...'
                  : 'Search shops, groceries, or barcode...',
              onChanged: (v) => setState(() => _query = v),
            ),
          ),
          const Divider(height: 1, color: MarketplaceTheme.hairline),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.only(bottom: 28),
              children: [
                if (q.isEmpty) ...[
                  AzaRow(
                    leading: const Icon(
                      Icons.checklist_rounded,
                      size: 20,
                      color: MarketplaceTheme.ink,
                    ),
                    title: sw
                        ? 'Linganisha orodha ya manunuzi'
                        : 'Compare a shopping list',
                    subtitle: sw
                        ? 'Bandika bidhaa upate duka lenye bei nafuu'
                        : 'Paste items to find the lowest total across shops',
                    showChevron: true,
                    onTap: () {
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const ShoppingListScreen(),
                        ),
                      );
                    },
                  ),
                  AzaRow(
                    leading: const Icon(
                      Icons.qr_code_scanner_rounded,
                      size: 20,
                      color: MarketplaceTheme.ink,
                    ),
                    title: sw
                        ? 'Angalia bei kwa msimbopau'
                        : 'Check price by barcode',
                    subtitle: sw
                        ? 'Tafuta bidhaa halisi kwenye maduka ya karibu'
                        : 'Look up an exact product across nearby shops',
                    showChevron: true,
                    showDivider: false,
                    onTap: () => _showBarcodeLookupSheet(context, state),
                  ),
                  AzaSectionHeader(
                    title: sw ? ' BIDHAA MAARUFU' : 'POPULAR SEARCHES',
                    subtleBackground: true,
                  ),
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: _trendingTerms.map((term) {
                        return AzaFilterChip(
                          label: term,
                          selected: false,
                          onTap: () {
                            _ctrl.text = term;
                            setState(() => _query = term);
                          },
                        );
                      }).toList(),
                    ),
                  ),
                ] else ...[
                  if (matchedShops.isNotEmpty) ...[
                    AzaSectionHeader(
                      title: 'SHOPS (${matchedShops.length})',
                      subtleBackground: true,
                    ),
                    ...matchedShops.map(
                      (shop) => AzaRow(
                        minHeight: 68,
                        leading: ShopPhoto(
                          shopId: shop.id,
                          imageUrl: shop.imageUrl,
                          width: 46,
                          height: 46,
                          radius: 12,
                        ),
                        title: shop.name,
                        subtitle:
                            '★ ${shop.rating.toStringAsFixed(1)} · ${shop.distanceKm.toStringAsFixed(1)} km · ${shop.etaMinutes}',
                        showChevron: true,
                        onTap: () {
                          Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => ShopStorefrontScreen(shop: shop),
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                  AzaSectionHeader(
                    title: 'PRODUCTS (${matchedProducts.length})',
                    subtleBackground: true,
                  ),
                  if (matchedProducts.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 32),
                      child: Center(
                        child: Text(
                          'No matching products.',
                          style: AzaText.rowSubtitle,
                        ),
                      ),
                    )
                  else
                    ...matchedProducts.map((product) {
                      final best = state.lowestInStockListing(product.id);
                      final shop =
                          best != null ? state.shopById(best.shopId) : null;
                      final qty =
                          best != null ? state.qtyInCartForListing(best.id) : 0;

                      return _SearchProductRow(
                        product: product,
                        bestListing: best,
                        bestShop: shop,
                        qtyInCart: qty,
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
                    }),
                ],
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: FloatingCartBar(
        onTap: () => showCheckoutSheet(
          context,
          onOrderPlaced: () => Navigator.of(context).pop(),
        ),
      ),
    );
  }
}

class _SearchProductRow extends StatelessWidget {
  const _SearchProductRow({
    required this.product,
    required this.bestListing,
    required this.bestShop,
    required this.qtyInCart,
    required this.onTap,
    this.onAdd,
    this.onIncrement,
    this.onDecrement,
  });

  final CanonicalProduct product;
  final ShopListing? bestListing;
  final MarketplaceShop? bestShop;
  final int qtyInCart;
  final VoidCallback onTap;
  final VoidCallback? onAdd;
  final VoidCallback? onIncrement;
  final VoidCallback? onDecrement;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Container(
        decoration: const BoxDecoration(
          border: Border(bottom: BorderSide(color: MarketplaceTheme.hairline)),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
        child: Row(
          children: [
            Container(
              width: 54,
              height: 54,
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: const Color(0xFFF7F8FA),
                borderRadius: BorderRadius.circular(12),
              ),
              child: ProductPhoto(
                skuKey: product.skuKey,
                category: product.category,
                imageUrl: product.imageUrl,
                radius: 6,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (bestListing != null)
                    Text(
                      formatTzs(bestListing!.priceTzs),
                      style: AzaText.rowAmount.copyWith(fontSize: 14.5),
                    ),
                  Text(
                    '${product.brand} ${product.name}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AzaText.rowTitle.copyWith(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 1),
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
            ),
            if (bestListing != null) ...[
              const SizedBox(width: 10),
              AnimatedSwitcher(
                duration: AzaMotion.fast,
                child: qtyInCart > 0
                    ? Container(
                        key: const ValueKey<String>('qty'),
                        height: 32,
                        decoration: BoxDecoration(
                          color: MarketplaceTheme.primary,
                          borderRadius: BorderRadius.circular(AzaRadius.pill),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            GestureDetector(
                              onTap: onDecrement,
                              behavior: HitTestBehavior.opaque,
                              child: const Padding(
                                padding: EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 6,
                                ),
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
                                padding: EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 6,
                                ),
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
                            color: MarketplaceTheme.controlFill,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.add,
                            size: 18,
                            color: MarketplaceTheme.ink,
                          ),
                        ),
                      ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
