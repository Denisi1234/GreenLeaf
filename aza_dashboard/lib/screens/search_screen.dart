import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../state/marketplace_state.dart';
import '../theme/marketplace_theme.dart';
import '../widgets/aza_ui.dart';
import '../widgets/minimal_thumb.dart';
import 'item_detail_sheet.dart';
import 'shop_storefront_screen.dart';
import 'shopping_list_screen.dart';

/// Full-screen Search with barcode/item-code price check & Shopping List comparator.
class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final TextEditingController _ctrl = TextEditingController();
  String _query = '';

  static const List<String> _trendingTerms = <String>[
    'Korie',
    'Sembe',
    'Sugar',
    'Milk',
    'Rice',
    'Omo',
    'Mikocheni',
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
      backgroundColor: MarketplaceTheme.canvas,
      body: Column(
        children: [
          const AzaTopBar(
            title: 'Search',
            showBack: true,
            showDivider: false,
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            child: AzaSearchField(
              controller: _ctrl,
              autofocus: true,
              pill: true,
              hintText: 'Search shops, products, or barcode...',
              onChanged: (v) => setState(() => _query = v),
            ),
          ),
          const Divider(height: 1, color: MarketplaceTheme.divider),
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
                    title: 'Compare a shopping list',
                    subtitle: 'Paste items to find the lowest total across shops',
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
                    title: 'Check price by barcode',
                    subtitle: 'Look up an exact product across nearby shops',
                    showChevron: true,
                    onTap: () => _showBarcodeLookupSheet(context, state),
                  ),
                  const AzaSectionHeader(
                    title: 'POPULAR SEARCHES',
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
                        minHeight: 66,
                        leading: ShopPhoto(
                          shopId: shop.id,
                          width: 44,
                          height: 44,
                          radius: AzaRadius.md,
                        ),
                        title: shop.name,
                        subtitle: '${shop.area} · ${shop.distanceKm} km',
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
                      return AzaRow(
                        minHeight: 66,
                        leading: Container(
                          width: 44,
                          height: 44,
                          padding: const EdgeInsets.all(4),
                          decoration: BoxDecoration(
                            color: MarketplaceTheme.surfaceSubtle,
                            borderRadius: BorderRadius.circular(AzaRadius.md),
                            border:
                                Border.all(color: MarketplaceTheme.hairline),
                          ),
                          child: ProductPhoto(
                            skuKey: product.skuKey,
                            category: product.category,
                            radius: AzaRadius.sm,
                          ),
                        ),
                        title: '${product.brand} ${product.name}',
                        subtitle: best != null && shop != null
                            ? '${product.sizeLabel} · ${shop.name}'
                            : product.sizeLabel,
                        trailingText:
                            best != null ? formatTzs(best.priceTzs) : null,
                        showChevron: true,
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
