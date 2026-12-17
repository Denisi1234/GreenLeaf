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

/// Consumer Android Shop Storefront modeled on Wolt / Bolt Food / Ordering.co:
/// - Collapsible full-bleed store cover photo hero (`210px`) with pinned title reveal
/// - Store identity card with fresh green `Open now` indicator, rating pill,
///   `Delivery | Pickup` toggle + 1-tap `Bolt` pill, and live Free-Delivery progress bar
/// - Sticky underline category tabs (`SliverPersistentHeader`)
/// - Elevated white "Popular in this shop" quick-add horizontal cards
/// - Elevated white category-grouped product cards on `#F6F7F9` breathable canvas
///   with savings tags and emerald `+` -> dark `- 1 +` animated steppers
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
    final collapsed = _scrollCtrl.hasClients && _scrollCtrl.offset > 135;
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
              subtitle: '${shop.address} · ${shop.distanceKm.toStringAsFixed(1)} km away',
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
    final sampleReviews = <({String author, int rating, String comment, String date})>[
      (
        author: 'Neema M.',
        rating: 5,
        comment: 'Prices matched the Aza POS shelf labels and packing was neat.',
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
                        child: Text('YOUR REVIEWS', style: AzaText.sectionLabel),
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
      backgroundColor: MarketplaceTheme.homeCanvas,
      body: CustomScrollView(
        controller: _scrollCtrl,
        slivers: <Widget>[
          SliverAppBar(
            expandedHeight: 205,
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
                  backgroundColor: Colors.white.withValues(alpha: 0.94),
                  onTap: () => Navigator.of(context).pop(),
                ),
              ),
            ),
            actions: [
              AzaCircleButton(
                icon: _showSearch ? Icons.close_rounded : Icons.search_rounded,
                backgroundColor: Colors.white.withValues(alpha: 0.94),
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
                backgroundColor: Colors.white.withValues(alpha: 0.94),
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
                    radius: 0,
                    fit: BoxFit.cover,
                  ),
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: <Color>[
                          Color(0x55000000),
                          Color(0x00000000),
                          Color(0x55000000),
                        ],
                        stops: <double>[0.0, 0.45, 1.0],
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

          // Store Identity Header on clean white card cap
          SliverToBoxAdapter(
            child: Container(
              color: MarketplaceTheme.surface,
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(shop.name, style: AzaText.pageTitle),
                      ),
                      const SizedBox(width: 8),
                      AzaPressScale(
                        scale: 0.96,
                        child: GestureDetector(
                          onTap: () =>
                              _showShopReviewsSheet(context, state, shop),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: MarketplaceTheme.surfaceSubtle,
                              borderRadius:
                                  BorderRadius.circular(AzaRadius.pill),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.star_rounded,
                                  size: 14,
                                  color: MarketplaceTheme.star,
                                ),
                                const SizedBox(width: 3),
                                Text(
                                  '${shop.rating.toStringAsFixed(1)} ($shopReviewCount)',
                                  style: AzaText.label.copyWith(fontSize: 12),
                                ),
                                const SizedBox(width: 2),
                                const Icon(
                                  Icons.chevron_right_rounded,
                                  size: 14,
                                  color: MarketplaceTheme.subInk,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 5),
                  GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => _showShopInfoSheet(context, shop),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      child: Row(
                        children: [
                          Container(
                            width: 7,
                            height: 7,
                            decoration: const BoxDecoration(
                              color: MarketplaceTheme.positiveFg,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              'Open · ${shop.openHours} · ${shop.distanceKm.toStringAsFixed(1)} km · ${shop.etaMinutes}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style:
                                  AzaText.rowSubtitle.copyWith(fontSize: 12.5),
                            ),
                          ),
                          const Icon(
                            Icons.info_outline_rounded,
                            size: 16,
                            color: MarketplaceTheme.subInk,
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (_showSearch) ...[
                    const SizedBox(height: 12),
                    AzaSearchField(
                      controller: _searchCtrl,
                      autofocus: true,
                      pill: true,
                      hintText:
                          'Search ${allPairs.length} items in ${shop.name}',
                      onChanged: (v) => setState(() => _query = v),
                    ),
                  ],
                ],
              ),
            ),
          ),

          // Sticky underline category tabs
          SliverPersistentHeader(
            pinned: true,
            delegate: _StickyCategoryBarDelegate(
              categories: categories,
              selected: _selectedCategory,
              onSelect: (c) => setState(() => _selectedCategory = c),
            ),
          ),

          // Elevated Category-Grouped Product Cards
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
            SliverPadding(
              padding: EdgeInsets.fromLTRB(
                16,
                16,
                16,
                state.cartCount > 0 ? 24 : 32,
              ),
              sliver: SliverList(
                delegate: SliverChildListDelegate(
                  grouped.entries.expand((section) {
                    return <Widget>[
                      Padding(
                        padding: const EdgeInsets.only(top: 6, bottom: 10),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              section.key,
                              style: AzaText.pageTitle.copyWith(fontSize: 17.5),
                            ),
                            Text(
                              '${section.value.length} items',
                              style: AzaText.caption,
                            ),
                          ],
                        ),
                      ),
                      ...section.value.map((pair) {
                        final listing = pair.$1;
                        final product = pair.$2;
                        final qty = state.qtyInCartForListing(listing.id);
                        final competing = state.listingsForProduct(product.id);
                        final highestPrice = competing.isEmpty
                            ? listing.priceTzs
                            : competing
                                .map((l) => l.priceTzs)
                                .reduce((a, b) => a > b ? a : b);

                        return Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: _ShopProductCard(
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
                          ),
                        );
                      }),
                      const SizedBox(height: 6),
                    ];
                  }).toList(),
                ),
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

class _StickyCategoryBarDelegate extends SliverPersistentHeaderDelegate {
  _StickyCategoryBarDelegate({
    required this.categories,
    required this.selected,
    required this.onSelect,
  });

  final List<String> categories;
  final String selected;
  final ValueChanged<String> onSelect;

  @override
  double get minExtent => AzaSize.controlHeight;
  @override
  double get maxExtent => AzaSize.controlHeight;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    return Container(
      height: AzaSize.controlHeight,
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
            child: Container(
              alignment: Alignment.center,
              decoration: BoxDecoration(
                border: Border(
                  bottom: BorderSide(
                    color: active
                        ? MarketplaceTheme.positiveFg
                        : Colors.transparent,
                    width: 2.5,
                  ),
                ),
              ),
              child: Text(
                cat,
                style: AzaText.button.copyWith(
                  fontSize: 14,
                  fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                  color: active
                      ? MarketplaceTheme.ink
                      : MarketplaceTheme.subInk,
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  @override
  bool shouldRebuild(covariant _StickyCategoryBarDelegate oldDelegate) {
    return oldDelegate.selected != selected ||
        oldDelegate.categories.length != categories.length;
  }
}

class _ShopProductCard extends StatelessWidget {
  const _ShopProductCard({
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
    return AzaPressScale(
      scale: 0.99,
      child: AnimatedContainer(
        duration: AzaMotion.fast,
        decoration: MarketplaceTheme.elevatedCard(
          radius: AzaRadius.lg,
          highlighted: qtyInCart > 0,
        ),
        clipBehavior: Clip.antiAlias,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(13),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${product.brand} ${product.name}',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: AzaText.rowTitle.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          '${product.sizeLabel} · ${listing.stockCount.round()} in stock',
                          style: AzaText.caption,
                        ),
                        const SizedBox(height: 5),
                        Text(
                          product.description,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: AzaText.rowSubtitle.copyWith(fontSize: 12),
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Text(
                              formatTzs(listing.priceTzs),
                              style: AzaText.rowAmount,
                            ),
                            if (compareHighPrice != null) ...[
                              const SizedBox(width: 8),
                              Text(
                                formatTzs(compareHighPrice!),
                                style: AzaText.caption.copyWith(
                                  decoration: TextDecoration.lineThrough,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 14),
                  SizedBox(
                    width: 100,
                    height: 100,
                    child: Stack(
                      children: [
                        Container(
                          width: 100,
                          height: 100,
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: MarketplaceTheme.surfaceSubtle,
                            borderRadius: BorderRadius.circular(AzaRadius.md),
                          ),
                          child: ProductPhoto(
                            skuKey: product.skuKey,
                            category: product.category,
                            radius: AzaRadius.sm,
                            fit: BoxFit.contain,
                          ),
                        ),
                        Positioned(
                          right: 6,
                          bottom: 6,
                          child: _QuickAddControl(
                            qtyInCart: qtyInCart,
                            disabled: listing.stockCount <= 0,
                            onAdd: onAdd,
                            onIncrement: onIncrement,
                            onDecrement: onDecrement,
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
      ),
    );
  }
}

class _QuickAddControl extends StatelessWidget {
  const _QuickAddControl({
    required this.qtyInCart,
    required this.disabled,
    required this.onAdd,
    required this.onIncrement,
    required this.onDecrement,
  });

  final int qtyInCart;
  final bool disabled;
  final VoidCallback onAdd;
  final VoidCallback onIncrement;
  final VoidCallback onDecrement;

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: AzaMotion.fast,
      child: qtyInCart > 0
          ? Container(
              key: const ValueKey<String>('stepper'),
              decoration: BoxDecoration(
                color: MarketplaceTheme.primary,
                borderRadius: BorderRadius.circular(AzaRadius.pill),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  GestureDetector(
                    onTap: onDecrement,
                    child: const Padding(
                      padding: EdgeInsets.all(6),
                      child: Icon(
                        Icons.remove_rounded,
                        size: 14,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: Text(
                      '$qtyInCart',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                        fontFeatures: AzaText.tabular,
                      ),
                    ),
                  ),
                  GestureDetector(
                    onTap: onIncrement,
                    child: const Padding(
                      padding: EdgeInsets.all(6),
                      child: Icon(
                        Icons.add_rounded,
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
              onTap: disabled ? null : onAdd,
              child: Container(
                width: 34,
                height: 34,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: disabled
                      ? MarketplaceTheme.disabledFill
                      : MarketplaceTheme.positiveFg,
                  shape: BoxShape.circle,
                  boxShadow: MarketplaceTheme.dishDashShadow,
                ),
                child: Icon(
                  Icons.add,
                  size: 19,
                  color: disabled ? MarketplaceTheme.disabledInk : Colors.white,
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
      padding: const EdgeInsets.all(14),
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
                  style: AzaText.label.copyWith(fontSize: 13.5),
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
                color: i < rating
                    ? MarketplaceTheme.star
                    : MarketplaceTheme.borderStrong,
              );
            }),
          ),
          const SizedBox(height: 6),
          Text(
            comment,
            style: AzaText.rowSubtitle.copyWith(
              color: MarketplaceTheme.ink,
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }
}
