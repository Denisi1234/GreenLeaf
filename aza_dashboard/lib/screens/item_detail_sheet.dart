import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../models/marketplace_models.dart';
import '../screens/shop_storefront_screen.dart';
import '../state/marketplace_state.dart';
import '../theme/marketplace_theme.dart';
import '../widgets/aza_ui.dart';
import '../widgets/minimal_thumb.dart';
import '../widgets/price_history_chart.dart';

/// Minimal-first Product Detail sheet:
/// Shows Photo, Brand/Name/Price, `Available At` shop comparison, and quantity
/// CTA upfront; delegates Price History + Alerts to `ItemPriceInsightsScreen`
/// and Notes + Substitution preferences to `ItemOrderOptionsScreen`.
Future<void> showItemDetailSheet(
  BuildContext context,
  CanonicalProduct product, {
  ShopListing? preferredListing,
}) {
  return showAzaModalSheet<void>(
    context: context,
    builder: (ctx) => _ItemDetailSheet(
      product: product,
      preferredListing: preferredListing,
    ),
  );
}

class _ItemDetailSheet extends StatefulWidget {
  const _ItemDetailSheet({
    required this.product,
    this.preferredListing,
  });

  final CanonicalProduct product;
  final ShopListing? preferredListing;

  @override
  State<_ItemDetailSheet> createState() => _ItemDetailSheetState();
}

class _ItemDetailSheetState extends State<_ItemDetailSheet> {
  int _quantity = 1;
  SubstitutionPreference _substitution = SubstitutionPreference.bestMatch;
  String _note = '';
  late String? _selectedListingId;

  @override
  void initState() {
    super.initState();
    _selectedListingId = widget.preferredListing?.id;
  }

  Future<void> _openPriceInsights(
    BuildContext context,
    CanonicalProduct product,
    int currentLowestTzs,
  ) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ItemPriceInsightsScreen(
          product: product,
          currentLowestTzs: currentLowestTzs,
        ),
      ),
    );
  }

  Future<void> _openOrderOptions(BuildContext context) async {
    final res = await Navigator.of(context).push<ItemOrderNoteResult>(
      MaterialPageRoute<ItemOrderNoteResult>(
        builder: (_) => ItemOrderOptionsScreen(
          initialNote: _note,
          initialSubstitution: _substitution,
        ),
      ),
    );
    if (res != null && mounted) {
      setState(() {
        _note = res.note;
        _substitution = res.substitution;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<MarketplaceState>();
    final product = widget.product;
    final isFav = state.isProductFavorite(product.id);
    final listings = state.listingsForProduct(product.id);
    final inStock = listings.where((l) => l.stockCount > 0).toList();

    final activeListing = listings
            .where((l) => l.id == _selectedListingId)
            .firstOrNull ??
        inStock.firstOrNull ??
        listings.firstOrNull;
    final activeShop =
        activeListing != null ? state.shopById(activeListing.shopId) : null;
    final unitPrice = activeListing?.priceTzs ?? 0;
    final ctaTotal = unitPrice * _quantity;
    final stats = state.marketPriceStats(product.id);
    final alert = state.alertForProduct(product.id);
    final lowestTzs = stats?.minTzs ?? unitPrice;

    final priceInsightsSubtitle = alert != null
        ? 'Alert active at ${formatTzs(alert.targetPriceTzs)} · View trend'
        : stats != null && stats.maxTzs > stats.minTzs
            ? 'Range ${formatTzs(stats.minTzs)} – ${formatTzs(stats.maxTzs)} · Price trend'
            : 'View price history & set a drop alert';

    final orderOptionsSubtitle = _note.trim().isNotEmpty
        ? '${_substitution.label} · ${_note.trim()}'
        : _substitution.label;

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.88,
      minChildSize: 0.6,
      maxChildSize: 0.96,
      builder: (context, scrollController) {
        return Column(
          children: [
            Expanded(
              child: ListView(
                controller: scrollController,
                padding: const EdgeInsets.only(bottom: 20),
                children: [
                  Container(
                    height: 205,
                    width: double.infinity,
                    color: MarketplaceTheme.surfaceSubtle,
                    child: Stack(
                      children: [
                        const Positioned(
                          top: 0,
                          left: 0,
                          right: 0,
                          child: AzaDragHandle(),
                        ),
                        Center(
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
                            child: ProductPhoto(
                              skuKey: product.skuKey,
                              category: product.category,
                              imageUrl: product.imageUrl,
                              radius: AzaRadius.lg,
                              fit: BoxFit.contain,
                            ),
                          ),
                        ),
                        Positioned(
                          top: 16,
                          left: 16,
                          child: AzaCircleButton(
                            icon: Icons.close_rounded,
                            backgroundColor: Colors.white,
                            onTap: () => Navigator.of(context).pop(),
                          ),
                        ),
                        Positioned(
                          top: 16,
                          right: 16,
                          child: AzaCircleButton(
                            icon: isFav
                                ? Icons.favorite_rounded
                                : Icons.favorite_border_rounded,
                            backgroundColor: Colors.white,
                            iconColor: isFav
                                ? MarketplaceTheme.danger
                                : MarketplaceTheme.ink,
                            onTap: () =>
                                state.toggleProductFavorite(product.id),
                          ),
                        ),
                      ],
                    ),
                  ),

                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${product.brand} · ${product.sizeLabel}',
                          style: AzaText.caption.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Text(
                                product.name,
                                style: AzaText.pageTitle.copyWith(fontSize: 20),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Text(
                              formatTzs(unitPrice),
                              style: AzaText.kpiValue.copyWith(fontSize: 18),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          product.description,
                          style: AzaText.rowSubtitle.copyWith(height: 1.4),
                        ),
                      ],
                    ),
                  ),

                  const AzaSectionHeader(
                    title: 'Available At',
                    trailing: 'Select 1 shop',
                    subtleBackground: true,
                    uppercase: false,
                  ),
                  ...listings.map((listing) {
                    final shop = state.shopById(listing.shopId);
                    if (shop == null) return const SizedBox.shrink();
                    final sel = activeListing?.id == listing.id;
                    final isLowest = inStock.isNotEmpty &&
                        inStock.first.id == listing.id &&
                        inStock.length > 1;
                    final updatedLabel = listing.updatedMinutesAgo <= 1
                        ? 'just now'
                        : '${listing.updatedMinutesAgo}m ago';
                    return Container(
                      decoration: const BoxDecoration(
                        border: Border(
                          bottom: BorderSide(color: MarketplaceTheme.hairline),
                        ),
                      ),
                      child: InkWell(
                        onTap: listing.stockCount <= 0
                            ? null
                            : () {
                                HapticFeedback.selectionClick();
                                setState(() => _selectedListingId = listing.id);
                              },
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 12,
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 36,
                                height: 36,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: MarketplaceTheme.toneFor(shop.name),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Text(
                                  MarketplaceTheme.monogramFor(shop.name),
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Flexible(
                                          child: Text(
                                            shop.name,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: AzaText.rowTitle.copyWith(
                                              fontSize: 14.5,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ),
                                        if (isLowest) ...[
                                          const SizedBox(width: 6),
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 6,
                                              vertical: 2,
                                            ),
                                            decoration: BoxDecoration(
                                              color:
                                                  MarketplaceTheme.positiveBg,
                                              borderRadius:
                                                  BorderRadius.circular(6),
                                            ),
                                            child: Text(
                                              'Best price',
                                              style: AzaText.caption.copyWith(
                                                fontSize: 10.5,
                                                fontWeight: FontWeight.w700,
                                                color:
                                                    MarketplaceTheme.positiveFg,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                    const SizedBox(height: 1),
                                    Text(
                                      '${shop.distanceKm.toStringAsFixed(1)} km · ${listing.stockCount.round()} in stock · $updatedLabel',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: AzaText.caption,
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                formatTzs(listing.priceTzs),
                                style: AzaText.rowAmount.copyWith(
                                  fontSize: 14,
                                  color: isLowest
                                      ? MarketplaceTheme.positiveFg
                                      : MarketplaceTheme.ink,
                                ),
                              ),
                              const SizedBox(width: 10),
                              GestureDetector(
                                onTap: () {
                                  Navigator.of(context).pop();
                                  Navigator.of(context).push(
                                    MaterialPageRoute<void>(
                                      builder: (_) =>
                                          ShopStorefrontScreen(shop: shop),
                                    ),
                                  );
                                },
                                child: const Icon(
                                  AzaIcons.shop,
                                  size: 18,
                                  color: MarketplaceTheme.accentBlue,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Icon(
                                sel
                                    ? Icons.radio_button_checked_rounded
                                    : Icons.radio_button_off_rounded,
                                size: 20,
                                color: sel
                                    ? MarketplaceTheme.primary
                                    : MarketplaceTheme.borderStrong,
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  }),

                  // Clean 2-row supporting links instead of stacking charts & forms inline
                  AzaRow(
                    minHeight: 58,
                    leading: const Icon(
                      Icons.show_chart_rounded,
                      size: 20,
                      color: MarketplaceTheme.ink,
                    ),
                    title: 'Price history & alerts',
                    subtitle: priceInsightsSubtitle,
                    showChevron: true,
                    onTap: () =>
                        _openPriceInsights(context, product, lowestTzs),
                  ),
                  AzaRow(
                    minHeight: 58,
                    leading: const Icon(
                      Icons.edit_note_rounded,
                      size: 20,
                      color: MarketplaceTheme.ink,
                    ),
                    title: 'Note & substitution',
                    subtitle: orderOptionsSubtitle,
                    showChevron: true,
                    showDivider: false,
                    onTap: () => _openOrderOptions(context),
                  ),
                ],
              ),
            ),

            if (activeListing != null && activeShop != null)
              Container(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
                decoration: const BoxDecoration(
                  color: MarketplaceTheme.canvas,
                  border: Border(
                    top: BorderSide(color: MarketplaceTheme.divider),
                  ),
                ),
                child: SafeArea(
                  top: false,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        children: [
                          const Text(
                            'Item quantity',
                            style: AzaText.modalTitle,
                          ),
                          const Spacer(),
                          AzaCircleButton(
                            size: 34,
                            iconSize: 17,
                            icon: Icons.remove_rounded,
                            onTap: _quantity > 1
                                ? () => setState(() => _quantity--)
                                : null,
                          ),
                          SizedBox(
                            width: 40,
                            child: Text(
                              '$_quantity',
                              textAlign: TextAlign.center,
                              style: AzaText.rowAmount,
                            ),
                          ),
                          AzaCircleButton(
                            size: 34,
                            iconSize: 17,
                            icon: Icons.add_rounded,
                            backgroundColor: MarketplaceTheme.primary,
                            iconColor: Colors.white,
                            onTap: _quantity < activeListing.stockCount
                                ? () => setState(() => _quantity++)
                                : null,
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      AzaPrimaryPillButton(
                        label: 'Add to cart · ${formatTzs(ctaTotal)}',
                        onPressed: activeListing.stockCount <= 0
                            ? null
                            : () {
                                HapticFeedback.lightImpact();
                                state.addToCart(
                                  activeListing,
                                  product,
                                  quantity: _quantity,
                                  substitution: _substitution,
                                  note: _note.trim(),
                                );
                                Navigator.of(context).pop();
                                showAzaToast(
                                  context,
                                  'Added $_quantity × ${product.name}',
                                );
                              },
                      ),
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

/// Dedicated supporting screen for Product Price History chart, market range,
/// and Price Drop Alert setup.
class ItemPriceInsightsScreen extends StatefulWidget {
  const ItemPriceInsightsScreen({
    super.key,
    required this.product,
    required this.currentLowestTzs,
  });

  final CanonicalProduct product;
  final int currentLowestTzs;

  @override
  State<ItemPriceInsightsScreen> createState() =>
      _ItemPriceInsightsScreenState();
}

class _ItemPriceInsightsScreenState extends State<ItemPriceInsightsScreen> {
  late final TextEditingController _alertCtrl;

  @override
  void initState() {
    super.initState();
    final state = context.read<MarketplaceState>();
    final existing = state.alertForProduct(widget.product.id);
    final suggested = existing?.targetPriceTzs ??
        (widget.currentLowestTzs > 500
            ? widget.currentLowestTzs - 200
            : widget.currentLowestTzs);
    _alertCtrl = TextEditingController(text: '$suggested');
  }

  @override
  void dispose() {
    _alertCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<MarketplaceState>();
    final stats = state.marketPriceStats(widget.product.id);
    final existing = state.alertForProduct(widget.product.id);

    return Scaffold(
      backgroundColor: MarketplaceTheme.canvas,
      body: Column(
        children: [
          AzaModalHeader(
            title: 'Price history & alerts',
            subtitle: '${widget.product.brand} ${widget.product.name}',
            useBack: true,
            showDragHandle: false,
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.only(bottom: 32),
              children: [
                if (stats != null && stats.shopCount > 1)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Range: ${formatTzs(stats.minTzs)} – ${formatTzs(stats.maxTzs)} · Avg ${formatTzs(stats.avgTzs)} (${stats.shopCount} shops)',
                          style: AzaText.rowSubtitle,
                        ),
                        if (stats.maxTzs > stats.minTzs) ...[
                          const SizedBox(height: 4),
                          Text(
                            'Save up to ${formatTzs(stats.maxTzs - stats.minTzs)} by picking the lowest listing',
                            style: AzaText.caption.copyWith(
                              color: MarketplaceTheme.positiveFg,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
                  child: PriceHistoryChart(
                    observations: widget.product.priceHistory,
                  ),
                ),
                const AzaSectionHeader(
                  title: 'PRICE DROP ALERT',
                  subtleBackground: true,
                ),
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      TextField(
                        controller: _alertCtrl,
                        keyboardType: TextInputType.number,
                        style: AzaText.rowAmount,
                        decoration: const InputDecoration(
                          labelText: 'Notify when price drops to or below',
                          prefixText: 'TZS ',
                        ),
                      ),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          if (existing != null) ...[
                            Expanded(
                              child: AzaSecondaryPillButton(
                                label: 'Remove',
                                destructive: true,
                                onPressed: () {
                                  state.removePriceAlert(widget.product.id);
                                  showAzaToast(context, 'Price alert removed');
                                },
                              ),
                            ),
                            const SizedBox(width: 10),
                          ],
                          Expanded(
                            flex: 2,
                            child: AzaPrimaryPillButton(
                              label: existing != null
                                  ? 'Update alert'
                                  : 'Save alert',
                              onPressed: () {
                                final parsed = int.tryParse(
                                      _alertCtrl.text
                                          .replaceAll(',', '')
                                          .trim(),
                                    ) ??
                                    0;
                                if (parsed <= 0) return;
                                state.setPriceAlert(
                                  product: widget.product,
                                  targetPriceTzs: parsed,
                                );
                                showAzaToast(
                                  context,
                                  'Alert set at ${formatTzs(parsed)}',
                                );
                              },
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
        ],
      ),
    );
  }
}

class ItemOrderNoteResult {
  const ItemOrderNoteResult({
    required this.note,
    required this.substitution,
  });

  final String note;
  final SubstitutionPreference substitution;
}

/// Dedicated supporting screen for optional item note & substitution preference.
class ItemOrderOptionsScreen extends StatefulWidget {
  const ItemOrderOptionsScreen({
    super.key,
    required this.initialNote,
    required this.initialSubstitution,
  });

  final String initialNote;
  final SubstitutionPreference initialSubstitution;

  @override
  State<ItemOrderOptionsScreen> createState() => _ItemOrderOptionsScreenState();
}

class _ItemOrderOptionsScreenState extends State<ItemOrderOptionsScreen> {
  late final TextEditingController _noteCtrl;
  late SubstitutionPreference _substitution;

  @override
  void initState() {
    super.initState();
    _noteCtrl = TextEditingController(text: widget.initialNote);
    _substitution = widget.initialSubstitution;
  }

  @override
  void dispose() {
    _noteCtrl.dispose();
    super.dispose();
  }

  void _done() {
    Navigator.of(context).pop(
      ItemOrderNoteResult(
        note: _noteCtrl.text.trim(),
        substitution: _substitution,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: MarketplaceTheme.canvas,
      body: Column(
        children: [
          AzaModalHeader(
            title: 'Note & substitution',
            useBack: true,
            showDragHandle: false,
            actionLabel: 'Done',
            onAction: _done,
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.only(bottom: 24),
              children: [
                const AzaSectionHeader(
                  title: 'IF OUT OF STOCK',
                  subtleBackground: true,
                ),
                for (var i = 0; i < SubstitutionPreference.values.length; i++)
                  AzaRow(
                    title: SubstitutionPreference.values[i].label,
                    trailing: Icon(
                      _substitution == SubstitutionPreference.values[i]
                          ? Icons.radio_button_checked_rounded
                          : Icons.radio_button_off_rounded,
                      size: 20,
                      color: _substitution == SubstitutionPreference.values[i]
                          ? MarketplaceTheme.primary
                          : MarketplaceTheme.borderStrong,
                    ),
                    showDivider: i < SubstitutionPreference.values.length - 1,
                    onTap: () => setState(
                      () => _substitution = SubstitutionPreference.values[i],
                    ),
                  ),
                const AzaSectionHeader(
                  title: 'SHOP NOTE (OPTIONAL)',
                  subtleBackground: true,
                ),
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: TextField(
                    controller: _noteCtrl,
                    maxLines: 3,
                    maxLength: 200,
                    decoration: const InputDecoration(
                      hintText: 'Example: call before substituting',
                    ),
                  ),
                ),
              ],
            ),
          ),
          Container(
            decoration: const BoxDecoration(
              color: MarketplaceTheme.canvas,
              border: Border(top: BorderSide(color: MarketplaceTheme.divider)),
            ),
            child: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
                child: AzaPrimaryPillButton(
                  label: 'Apply options',
                  onPressed: _done,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
