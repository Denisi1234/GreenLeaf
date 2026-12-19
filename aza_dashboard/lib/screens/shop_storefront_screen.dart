import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/marketplace_models.dart';
import '../services/bolt_launcher_service.dart';
import '../state/marketplace_state.dart';
import '../theme/marketplace_theme.dart';
import '../widgets/aza_ui.dart';
import '../widgets/floating_cart_bar.dart';
import '../widgets/minimal_thumb.dart';
import 'basket_screen.dart';
import 'item_detail_sheet.dart';

/// Real Retail / Grocery Shop Storefront modeled on Instacart & Wolt Market:
/// - Pure `#FFFFFF` retail canvas (no heavy card wrappers)
/// - Collapsible cover photo (`190px`) with crisp white rounded cap + store avatar
/// - Tight single-line trust metadata (`★ 4.8 · 1.2 km · 15–25 min · Store info`)
/// - Pinned aisle tabs (`SliverPersistentHeader`) with `2.5px` dark bottom underline
/// - 2-column borderless `1:1` product tiles with floating corner `+` button &
///   price-first typography (`Price` -> `2-line Name` -> `Size / Stock`)
class ShopStorefrontScreen extends StatefulWidget {
  const ShopStorefrontScreen({super.key, required this.shop});
  final MarketplaceShop shop;

  @override
  State<ShopStorefrontScreen> createState() => _ShopStorefrontScreenState();
}

class _ShopStorefrontScreenState extends State<ShopStorefrontScreen> {
  final ScrollController _scrollCtrl = ScrollController();
  final TextEditingController _searchCtrl = TextEditingController();
  bool _isCollapsed = false;
  bool _showSearch = false;
  String _query = '';
  String _selectedCategory = 'All';

  @override
  void initState() {
    super.initState();
    _scrollCtrl.addListener(_onScroll);
  }

  void _onScroll() {
    final collapsed = _scrollCtrl.hasClients && _scrollCtrl.offset > 125;
    if (collapsed != _isCollapsed) {
      setState(() => _isCollapsed = collapsed);
    }
  }

  @override
  void dispose() {
    _scrollCtrl.removeListener(_onScroll);
    _scrollCtrl.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _launchBolt(BuildContext context, MarketplaceShop shop) async {
    final addr = context.read<MarketplaceState>().activeAddress;
    final res = await BoltLauncherService().openBoltForDelivery(
      shopName: shop.name,
      shopAddress: shop.address,
      dropoffAddress: '${addr.street}, ${addr.area}',
    );
    if (!context.mounted) return;
    final msg = switch (res.status) {
      BoltLaunchStatus.openedBoltApp =>
        'Opening Bolt app — pickup & drop-off copied',
      BoltLaunchStatus.openedStoreOrWeb =>
        'Opened Bolt — pickup & drop-off copied',
      BoltLaunchStatus.copiedDetailsOnly =>
        'Pickup & drop-off details copied for Bolt',
    };
    showAzaToast(context, msg);
  }

  Future<void> _callShop(String? phone) async {
    if (phone == null || phone.trim().isEmpty) return;
    final uri = Uri(scheme: 'tel', path: phone.replaceAll(' ', ''));
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri);
    }
  }

  Future<void> _showShopInfoSheet(
    BuildContext context,
    MarketplaceShop shop,
  ) async {
    await showAzaModalSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AzaModalHeader(
              title: shop.name,
              subtitle: shop.category,
            ),
            AzaRow(
              leading: const Icon(
                Icons.location_on_outlined,
                size: 20,
                color: MarketplaceTheme.ink,
              ),
              title: 'Address',
              subtitle:
                  '${shop.address} · ${shop.distanceKm.toStringAsFixed(1)} km away',
            ),
            AzaRow(
              leading: const Icon(
                Icons.schedule_rounded,
                size: 20,
                color: MarketplaceTheme.ink,
              ),
              title: 'Opening hours',
              subtitle: shop.openHours,
              trailing: const AzaStatusPill(
                label: 'Open now',
                tone: AzaTone.positive,
              ),
            ),
            AzaRow(
              leading: const Icon(
                Icons.delivery_dining_outlined,
                size: 20,
                color: MarketplaceTheme.ink,
              ),
              title: 'Delivery & pickup',
              subtitle: shop.freeDeliveryOverTzs != null
                  ? 'Bolt delivery ${formatTzs(shop.deliveryFeeTzs)} (Free over ${formatTzs(shop.freeDeliveryOverTzs!)}) · Pickup free'
                  : 'Bolt delivery ${formatTzs(shop.deliveryFeeTzs)} · Shop pickup free',
              showDivider: false,
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
              child: Row(
                children: [
                  if (shop.phone != null && shop.phone!.trim().isNotEmpty) ...[
                    Expanded(
                      child: AzaOutlinedActionButton(
                        height: 44,
                        icon: Icons.call_outlined,
                        label: 'Call shop',
                        onPressed: () => _callShop(shop.phone),
                      ),
                    ),
                    const SizedBox(width: 10),
                  ],
                  Expanded(
                    child: AzaPrimaryPillButton(
                      height: 44,
                      icon: Icons.open_in_new_rounded,
                      label: 'Open Bolt',
                      onPressed: () {
                        Navigator.of(ctx).pop();
                        _launchBolt(context, shop);
                      },
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showShopReviewsSheet(
    BuildContext context,
    MarketplaceState state,
    MarketplaceShop shop,
  ) async {
    final userReviews = state.reviewsForShop(shop.id);
    final totalCount = shop.reviewCount + userReviews.length;
    final sampleReviews =
        <({String author, int rating, String comment, String date})>[
      (
        author: 'Neema M.',
        rating: 5,
        comment:
            'Prices matched the Aza POS shelf labels and packing was neat.',
        date: '2 days ago',
      ),
      (
        author: 'Juma K.',
        rating: 5,
        comment: 'Quick confirmation and easy pickup for my Bolt courier.',
        date: '1 week ago',
      ),
    ];

    await showAzaModalSheet<void>(
      context: context,
      builder: (ctx) => SizedBox(
        height: MediaQuery.sizeOf(ctx).height * 0.68,
        child: SafeArea(
          top: false,
          child: Column(
            children: [
              AzaModalHeader(
                title: shop.name,
                subtitle:
                    '★ ${shop.rating.toStringAsFixed(1)} · $totalCount verified ratings',
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
                  children: [
                    if (userReviews.isNotEmpty) ...[
                      const Padding(
                        padding: EdgeInsets.only(bottom: 8),
                        child:
                            Text('YOUR REVIEWS', style: AzaText.sectionLabel),
                      ),
                      for (final r in userReviews)
                        _ReviewTile(
                          author: r.customerName,
                          rating: r.rating,
                          comment: r.comment.isEmpty
                              ? 'Verified Aza Market order'
                              : r.comment,
                          badge: 'Verified order',
                        ),
                      const SizedBox(height: 12),
                    ],
                    const Padding(
                      padding: EdgeInsets.only(bottom: 8),
                      child: Text(
                        'RECENT SHOPPER FEEDBACK',
                        style: AzaText.sectionLabel,
                      ),
                    ),
                    for (final s in sampleReviews)
                      _ReviewTile(
                        author: s.author,
                        rating: s.rating,
                        comment: s.comment,
                        badge: s.date,
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<MarketplaceState>();
    final shop = widget.shop;
    final isFav = state.isShopFavorite(shop.id);
    final shopListings = state.listingsForShop(shop.id);
    final shopReviewCount =
        shop.reviewCount + state.reviewsForShop(shop.id).length;

    final allPairs = shopListings
        .map((l) {
          final p = state.productById(l.productId);
          return p == null ? null : (l, p);
        })
        .whereType<(ShopListing, CanonicalProduct)>()
        .toList();

    final categories = <String>{
      'All',
      ...allPairs.map((e) => e.$2.category),
    }.toList();

    final q = _query.trim().toLowerCase();
    final filtered = allPairs.where((entry) {
      if (_selectedCategory != 'All' &&
          entry.$2.category != _selectedCategory) {
        return false;
      }
      if (q.isEmpty) return true;
      return entry.$2.name.toLowerCase().contains(q) ||
          entry.$2.brand.toLowerCase().contains(q) ||
          entry.$2.sizeLabel.toLowerCase().contains(q) ||
          entry.$2.category.toLowerCase().contains(q);
    }).toList();

    final grouped = <String, List<(ShopListing, CanonicalProduct)>>{};
    for (final pair in filtered) {
      grouped.putIfAbsent(pair.$2.category, () => []).add(pair);
    }

    return Scaffold(
      backgroundColor: MarketplaceTheme.surface,
      body: CustomScrollView(
        controller: _scrollCtrl,
        slivers: <Widget>[
          SliverAppBar(
            expandedHeight: 192,
            pinned: true,
            backgroundColor: MarketplaceTheme.surface,
            foregroundColor: MarketplaceTheme.ink,
            elevation: 0,
            centerTitle: true,
            title: AnimatedOpacity(
              opacity: _isCollapsed ? 1 : 0,
              duration: AzaMotion.medium,
              child: Text(
                shop.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AzaText.modalTitle,
              ),
            ),
            leadingWidth: 58,
            leading: Padding(
              padding: const EdgeInsets.only(left: 14),
              child: Center(
                child: AzaCircleButton(
                  icon: Icons.arrow_back_rounded,
                  backgroundColor: Colors.white.withValues(alpha: 0.95),
                  onTap: () => Navigator.of(context).pop(),
                ),
              ),
            ),
            actions: [
              AzaCircleButton(
                icon: _showSearch ? Icons.close_rounded : Icons.search_rounded,
                backgroundColor: Colors.white.withValues(alpha: 0.95),
                onTap: () => setState(() {
                  _showSearch = !_showSearch;
                  if (!_showSearch) {
                    _searchCtrl.clear();
                    _query = '';
                  }
                }),
              ),
              const SizedBox(width: 8),
              AzaCircleButton(
                icon: isFav
                    ? Icons.favorite_rounded
                    : Icons.favorite_border_rounded,
                backgroundColor: Colors.white.withValues(alpha: 0.95),
                iconColor:
                    isFav ? MarketplaceTheme.danger : MarketplaceTheme.ink,
                onTap: () => state.toggleShopFavorite(shop.id),
              ),
              const SizedBox(width: 14),
            ],
            flexibleSpace: FlexibleSpaceBar(
              background: Stack(
                fit: StackFit.expand,
                children: [
                  ShopPhoto(
                    shopId: shop.id,
                    imageUrl: shop.imageUrl,
                    radius: 0,
                    fit: BoxFit.cover,
                  ),
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: <Color>[
                          Color(0x42000000),
                          Color(0x00000000),
                          Color(0x22000000),
                        ],
                      ),
                    ),
                  ),
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: -1,
                    child: Container(
                      height: 22,
                      decoration: const BoxDecoration(
                        color: MarketplaceTheme.surface,
                        borderRadius: BorderRadius.vertical(
                          top: Radius.circular(AzaRadius.sheet),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Compact Wolt / Instacart Store Identity Block
          SliverToBoxAdapter(
            child: Container(
              color: MarketplaceTheme.surface,
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: MarketplaceTheme.toneFor(shop.name),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          MarketplaceTheme.monogramFor(shop.name),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(shop.name, style: AzaText.pageTitle),
                            const SizedBox(height: 2),
                            Text(
                              '${shop.category} · In-store Aza POS prices',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AzaText.caption,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  // Single dot-separated trust & logistics line
                  Row(
                    children: [
                      GestureDetector(
                        onTap: () => _showShopReviewsSheet(context, state, shop),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.star_rounded,
                              size: 15,
                              color: MarketplaceTheme.star,
                            ),
                            const SizedBox(width: 3),
                            Text(
                              '${shop.rating.toStringAsFixed(1)} ($shopReviewCount)',
                              style: AzaText.label.copyWith(fontSize: 12.5),
                            ),
                          ],
                        ),
                      ),
                      Expanded(
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () => _showShopInfoSheet(context, shop),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  ' · ${shop.distanceKm.toStringAsFixed(1)} km · ${shop.etaMinutes} · ${shop.freeDeliveryOverTzs != null ? 'Free delivery' : formatTzs(shop.deliveryFeeTzs)}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AzaText.rowSubtitle
                                      .copyWith(fontSize: 12.5),
                                ),
                              ),
                              const SizedBox(width: 4),
                              Text(
                                'More',
                                style: AzaText.label.copyWith(
                                  fontSize: 12.5,
                                  color: MarketplaceTheme.accentBlue,
                                ),
                              ),
                              const Icon(
                                Icons.chevron_right_rounded,
                                size: 16,
                                color: MarketplaceTheme.accentBlue,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (_showSearch) ...[
                    const SizedBox(height: 12),
                    AzaSearchField(
                      controller: _searchCtrl,
                      autofocus: true,
                      pill: true,
                      hintText:
                          'Search ${allPairs.length} items in ${shop.name}...',
                      onChanged: (v) => setState(() => _query = v),
                    ),
                  ],
                ],
              ),
            ),
          ),

          // Sticky Aisle Tabs (`2.5px` crisp dark active underline)
          SliverPersistentHeader(
            pinned: true,
            delegate: _StickyAisleBarDelegate(
              categories: categories,
              selected: _selectedCategory,
              onSelect: (c) => setState(() => _selectedCategory = c),
            ),
          ),

          // 2-Column Borderless Retail Product Grid Grouped by Aisle
          if (grouped.isEmpty)
            const SliverFillRemaining(
              hasScrollBody: false,
              child: Center(
                child: Text(
                  'No matching products in this shop.',
                  style: AzaText.rowSubtitle,
                ),
              ),
            )
          else
            ...grouped.entries.expand((section) {
              return <Widget>[
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 18, 16, 12),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          section.key,
                          style: AzaText.pageTitle.copyWith(fontSize: 18),
                        ),
                        Text(
                          '${section.value.length} items',
                          style: AzaText.caption,
                        ),
                      ],
                    ),
                  ),
                ),
                SliverPadding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  sliver: SliverGrid(
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 2,
                      mainAxisSpacing: 18,
                      crossAxisSpacing: 12,
                      mainAxisExtent: 234,
                    ),
                    delegate: SliverChildBuilderDelegate(
                      (context, idx) {
                        final pair = section.value[idx];
                        final listing = pair.$1;
                        final product = pair.$2;
                        final qty = state.qtyInCartForListing(listing.id);
                        final competing = state.listingsForProduct(product.id);
                        final highestPrice = competing.isEmpty
                            ? listing.priceTzs
                            : competing
                                .map((l) => l.priceTzs)
                                .reduce((a, b) => a > b ? a : b);

                        return _StorefrontRetailTile(
                          product: product,
                          listing: listing,
                          qtyInCart: qty,
                          compareHighPrice: highestPrice > listing.priceTzs
                              ? highestPrice
                              : null,
                          onTap: () => showItemDetailSheet(
                            context,
                            product,
                            preferredListing: listing,
                          ),
                          onAdd: () {
                            HapticFeedback.selectionClick();
                            state.addToCart(listing, product);
                          },
                          onIncrement: () =>
                              state.updateCartQty(listing.id, 1),
                          onDecrement: () =>
                              state.updateCartQty(listing.id, -1),
                        );
                      },
                      childCount: section.value.length,
                    ),
                  ),
                ),
              ];
            }),

          const SliverToBoxAdapter(child: SizedBox(height: 28)),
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

class _StickyAisleBarDelegate extends SliverPersistentHeaderDelegate {
  _StickyAisleBarDelegate({
    required this.categories,
    required this.selected,
    required this.onSelect,
  });

  final List<String> categories;
  final String selected;
  final ValueChanged<String> onSelect;

  @override
  double get minExtent => 44;
  @override
  double get maxExtent => 44;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    return Container(
      height: 44,
      decoration: const BoxDecoration(
        color: MarketplaceTheme.surface,
        border: Border(
          top: BorderSide(color: MarketplaceTheme.hairline),
          bottom: BorderSide(color: MarketplaceTheme.divider),
        ),
      ),
      child: ListView.separated(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        scrollDirection: Axis.horizontal,
        itemCount: categories.length,
        separatorBuilder: (_, _) => const SizedBox(width: 22),
        itemBuilder: (context, idx) {
          final cat = categories[idx];
          final active = cat == selected;
          return GestureDetector(
            onTap: () {
              HapticFeedback.selectionClick();
              onSelect(cat);
            },
            behavior: HitTestBehavior.opaque,
            child: Container(
              alignment: Alignment.center,
              decoration: BoxDecoration(
                border: Border(
                  bottom: BorderSide(
                    color: active ? MarketplaceTheme.ink : Colors.transparent,
                    width: 2.5,
                  ),
                ),
              ),
              child: Text(
                cat,
                style: AzaText.button.copyWith(
                  fontSize: 13.5,
                  fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                  color:
                      active ? MarketplaceTheme.ink : MarketplaceTheme.subInk,
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  @override
  bool shouldRebuild(covariant _StickyAisleBarDelegate oldDelegate) {
    return oldDelegate.selected != selected ||
        oldDelegate.categories.length != categories.length;
  }
}

/// Instacart / Wolt In-Store Retail Product Tile:
/// - Borderless on `#FFFFFF` surface
/// - `1:1` `#F7F8FA` rounded (`14px`) product image stage
/// - Floating white circular `+` (`Icons.add`) in bottom-right of image box,
///   morphing in-place into dark `[ -  1  + ]` pill when in cart
/// - Price-first typography below image: `Price (+ strikethrough)` -> `Name` -> `Size`
class _StorefrontRetailTile extends StatelessWidget {
  const _StorefrontRetailTile({
    required this.product,
    required this.listing,
    required this.qtyInCart,
    required this.compareHighPrice,
    required this.onTap,
    required this.onAdd,
    required this.onIncrement,
    required this.onDecrement,
  });

  final CanonicalProduct product;
  final ShopListing listing;
  final int qtyInCart;
  final int? compareHighPrice;
  final VoidCallback onTap;
  final VoidCallback onAdd;
  final VoidCallback onIncrement;
  final VoidCallback onDecrement;

  @override
  Widget build(BuildContext context) {
    final outOfStock = listing.stockCount <= 0;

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
                if (!outOfStock)
                  Positioned(
                    right: 8,
                    bottom: 8,
                    child: _StorefrontCornerStepper(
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
          // Row 1: Price FIRST (aligned horizontally across every row)
          Row(
            children: [
              Flexible(
                child: Text(
                  formatTzs(listing.priceTzs),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AzaText.rowAmount.copyWith(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: compareHighPrice != null
                        ? MarketplaceTheme.positiveFg
                        : MarketplaceTheme.ink,
                  ),
                ),
              ),
              if (compareHighPrice != null) ...[
                const SizedBox(width: 5),
                Text(
                  formatShortTzs(compareHighPrice!),
                  style: AzaText.caption.copyWith(
                    fontSize: 11.5,
                    decoration: TextDecoration.lineThrough,
                  ),
                ),
              ],
            ],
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
          // Row 3: Weight / Unit & Stock
          Text(
            outOfStock
                ? '${product.sizeLabel} · Out of stock'
                : '${product.sizeLabel} · In stock',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AzaText.caption.copyWith(fontSize: 11.5),
          ),
        ],
      ),
    );
  }
}

class _StorefrontCornerStepper extends StatelessWidget {
  const _StorefrontCornerStepper({
    required this.qtyInCart,
    required this.onAdd,
    required this.onIncrement,
    required this.onDecrement,
  });

  final int qtyInCart;
  final VoidCallback onAdd;
  final VoidCallback onIncrement;
  final VoidCallback onDecrement;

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

class _ReviewTile extends StatelessWidget {
  const _ReviewTile({
    required this.author,
    required this.rating,
    required this.comment,
    required this.badge,
  });

  final String author;
  final int rating;
  final String comment;
  final String badge;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: MarketplaceTheme.surfaceSubtle,
        borderRadius: BorderRadius.circular(AzaRadius.md),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  author,
                  style: AzaText.label.copyWith(fontWeight: FontWeight.w700),
                ),
              ),
              Text(badge, style: AzaText.caption),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            children: List<Widget>.generate(5, (i) {
              return Icon(
                i < rating ? Icons.star_rounded : Icons.star_border_rounded,
                size: 14,
                color: MarketplaceTheme.star,
              );
            }),
          ),
          const SizedBox(height: 6),
          Text(comment, style: AzaText.rowSubtitle),
        ],
      ),
    );
  }
}
