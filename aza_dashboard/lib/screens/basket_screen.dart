import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../models/marketplace_models.dart';
import '../state/marketplace_state.dart';
import '../theme/marketplace_theme.dart';
import '../widgets/aza_ui.dart';
import '../widgets/minimal_thumb.dart';
import 'checkout_confirm_screen.dart';

/// Launches the Current Basket modal bottom sheet modeled on Aza POS's
/// `SquareReviewSaleSheet`: clean cart review first, pushing
/// `CheckoutConfirmScreen` for fulfilment, payment, and Bolt delivery.
Future<void> showCheckoutSheet(
  BuildContext context, {
  required VoidCallback onOrderPlaced,
}) {
  return showAzaModalSheet<void>(
    context: context,
    builder: (sheetCtx) => SizedBox(
      height: MediaQuery.sizeOf(sheetCtx).height * 0.88,
      child: BasketScreen(
        embedded: false,
        onOrderPlaced: () {
          Navigator.of(sheetCtx).pop();
          onOrderPlaced();
        },
      ),
    ),
  );
}

class BasketScreen extends StatelessWidget {
  const BasketScreen({
    super.key,
    required this.onOrderPlaced,
    this.onBrowseShops,
    this.embedded = true,
  });

  final VoidCallback onOrderPlaced;
  final VoidCallback? onBrowseShops;
  final bool embedded;

  Future<void> _openCheckout(BuildContext context) async {
    final placed = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => const CheckoutConfirmScreen(),
      ),
    );
    if (placed == true && context.mounted) {
      onOrderPlaced();
    }
  }

  Future<void> _showWholeBasketCompare(
    BuildContext context,
    MarketplaceState state,
  ) async {
    final result = state.compareBasket(FulfilmentType.delivery);
    final cheapestComplete =
        result.shopOptions.where((o) => o.allItemsAvailable).firstOrNull;

    await showAzaModalSheet<void>(
      context: context,
      builder: (ctx) => SizedBox(
        height: MediaQuery.sizeOf(ctx).height * 0.80,
        child: SafeArea(
          top: false,
          child: Column(
            children: [
              AzaModalHeader(
                title: 'Compare whole basket',
                subtitle:
                    'Split best across shops: ${formatTzs(result.splitBestTotalTzs)}',
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.only(bottom: 24),
                  children: [
                    AzaSectionHeader(
                      title: 'PARTICIPATING SHOPS (${result.shopOptions.length})',
                      subtleBackground: true,
                    ),
                    ...result.shopOptions.map((opt) {
                      final isBest = cheapestComplete?.shop.id == opt.shop.id;
                      return Container(
                        decoration: const BoxDecoration(
                          border: Border(
                            bottom: BorderSide(color: MarketplaceTheme.hairline),
                          ),
                        ),
                        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Row(
                                    children: [
                                      Flexible(
                                        child: Text(
                                          opt.shop.name,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: AzaText.rowTitle.copyWith(
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                      if (isBest) ...[
                                        const SizedBox(width: 8),
                                        const AzaStatusPill(
                                          label: 'Lowest total',
                                          tone: AzaTone.positive,
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  formatTzs(opt.estimatedTotalTzs),
                                  style: AzaText.rowAmount,
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              opt.allItemsAvailable
                                  ? 'All ${opt.totalRequestedCount} items in stock · Items ${formatTzs(opt.itemsSubtotalTzs)} + Delivery ${formatTzs(opt.deliveryFeeTzs)}'
                                  : '${opt.availableCount}/${opt.totalRequestedCount} available · Missing: ${opt.missingItems.join(', ')}',
                              style: AzaText.rowSubtitle,
                            ),
                            if (opt.allItemsAvailable) ...[
                              const SizedBox(height: 12),
                              AzaPrimaryPillButton(
                                height: 42,
                                label: 'Switch basket to ${opt.shop.name}',
                                onPressed: () {
                                  state.switchBasketToShop(opt.shop);
                                  Navigator.of(ctx).pop();
                                  showAzaToast(
                                    context,
                                    'Switched basket to ${opt.shop.name}',
                                  );
                                },
                              ),
                            ],
                          ],
                        ),
                      );
                    }),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _shareBasket(
    BuildContext context,
    MarketplaceState state,
  ) async {
    final text = state.formatBasketShareText(FulfilmentType.delivery);
    if (text.isEmpty) return;
    try {
      await SharePlus.instance.share(
        ShareParams(text: text, subject: 'Aza Market Basket'),
      );
    } catch (_) {
      await Clipboard.setData(ClipboardData(text: text));
      if (!context.mounted) return;
      showAzaToast(context, 'Basket summary copied to clipboard');
    }
  }

  Widget _buildOverflowMenu(BuildContext context, MarketplaceState state) {
    return PopupMenuButton<String>(
      padding: EdgeInsets.zero,
      icon: Container(
        width: 38,
        height: 38,
        decoration: const BoxDecoration(
          color: MarketplaceTheme.controlFill,
          shape: BoxShape.circle,
        ),
        child: const Icon(
          Icons.more_horiz_rounded,
          size: 18,
          color: MarketplaceTheme.ink,
        ),
      ),
      onSelected: (val) async {
        if (val == 'compare') {
          await _showWholeBasketCompare(context, state);
        } else if (val == 'share') {
          await _shareBasket(context, state);
        } else if (val == 'clear') {
          final confirmed = await showAzaConfirmSheet(
            context,
            title: 'Clear basket',
            message: 'Remove all items currently in your basket?',
            confirmLabel: 'Clear items',
            cancelLabel: 'Keep items',
          );
          if (confirmed && context.mounted) {
            state.clearCart();
            showAzaToast(context, 'Basket cleared');
            if (!embedded && Navigator.of(context).canPop()) {
              Navigator.of(context).pop();
            }
          }
        }
      },
      itemBuilder: (_) => const [
        PopupMenuItem(
          value: 'compare',
          child: Text('Compare across shops'),
        ),
        PopupMenuItem(
          value: 'share',
          child: Text('Share basket'),
        ),
        PopupMenuItem(
          value: 'clear',
          child: Text(
            'Clear items',
            style: TextStyle(color: MarketplaceTheme.danger),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<MarketplaceState>();
    final sw = state.isSwahili;
    final items = state.cart;
    final primaryShop =
        items.isNotEmpty ? state.shopById(items.first.shopId) : null;

    final headerTitle = items.isEmpty
        ? (sw ? 'Kikapu' : 'Cart')
        : (sw
            ? 'Kikapu (${state.cartCount})'
            : 'Current basket (${state.cartCount})');

    final header = embedded
        ? AzaTopBar(
            title: headerTitle,
            subtitle: primaryShop?.name,
            actions: [
              if (items.isNotEmpty) _buildOverflowMenu(context, state),
            ],
          )
        : AzaModalHeader(
            title: headerTitle,
            subtitle: primaryShop?.name,
            trailing: items.isNotEmpty
                ? _buildOverflowMenu(context, state)
                : const SizedBox(width: 38),
          );

    if (items.isEmpty) {
      return Container(
        color: MarketplaceTheme.canvas,
        child: Column(
          children: [
            header,
            Expanded(
              child: Center(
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
                          AzaIcons.cart,
                          size: 28,
                          color: MarketplaceTheme.ink,
                        ),
                      ),
                      const SizedBox(height: 16),
                      const Text(
                        'Your cart is empty',
                        style: AzaText.modalTitle,
                      ),
                      const SizedBox(height: 6),
                      const Text(
                        'Browse nearby shops and add products to compare prices or checkout.',
                        textAlign: TextAlign.center,
                        style: AzaText.rowSubtitle,
                      ),
                      if (onBrowseShops != null) ...[
                        const SizedBox(height: 20),
                        SizedBox(
                          width: 210,
                          child: AzaPrimaryPillButton(
                            label: sw ? 'Gundua Maduka' : 'Explore shops',
                            onPressed: onBrowseShops,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    }

    final subtotal = state.cartSubtotalTzs;

    return Container(
      color: MarketplaceTheme.canvas,
      child: SafeArea(
        top: false,
        child: Column(
          children: [
            header,
            Expanded(
              child: ListView(
                padding: const EdgeInsets.only(bottom: 16),
                children: [
                  for (final item in items)
                    _AzaCartItemRow(
                      item: item,
                      product: state.productById(item.productId),
                      onDecrement: () {
                        HapticFeedback.selectionClick();
                        state.updateCartQty(item.listingId, -1);
                      },
                      onIncrement: () {
                        HapticFeedback.selectionClick();
                        state.updateCartQty(item.listingId, 1);
                      },
                      onRemove: () {
                        HapticFeedback.selectionClick();
                        state.removeCartItem(item.listingId);
                      },
                    ),
                  AzaRow(
                    minHeight: 54,
                    leading: const Icon(
                      Icons.compare_arrows_rounded,
                      size: 19,
                      color: MarketplaceTheme.accentBlue,
                    ),
                    title: 'Compare whole basket across shops',
                    titleColor: MarketplaceTheme.accentBlue,
                    showChevron: true,
                    onTap: () => _showWholeBasketCompare(context, state),
                  ),
                ],
              ),
            ),

            // Pinned clean subtotal + single Checkout CTA
            const Divider(
              height: 1,
              thickness: 1,
              color: MarketplaceTheme.divider,
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        sw ? 'Jumla ndogo' : 'Subtotal',
                        style: AzaText.modalTitle,
                      ),
                      Text(
                        formatTzs(subtotal),
                        style: AzaText.kpiValue.copyWith(fontSize: 18),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      sw
                          ? 'Usafiri na malipo vinathibitishwa hatua inayofuata'
                          : 'Delivery or pickup confirmed at checkout',
                      style: AzaText.caption,
                    ),
                  ),
                  const SizedBox(height: 12),
                  AzaPrimaryPillButton(
                    label: 'Checkout · ${formatTzs(subtotal)}',
                    onPressed: () => _openCheckout(context),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AzaCartItemRow extends StatelessWidget {
  const _AzaCartItemRow({
    required this.item,
    required this.product,
    required this.onDecrement,
    required this.onIncrement,
    required this.onRemove,
  });

  final CartItem item;
  final CanonicalProduct? product;
  final VoidCallback onDecrement;
  final VoidCallback onIncrement;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: MarketplaceTheme.hairline)),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: 52,
            height: 52,
            padding: const EdgeInsets.all(5),
            decoration: BoxDecoration(
              color: MarketplaceTheme.surfaceSubtle,
              borderRadius: BorderRadius.circular(AzaRadius.md),
              border: Border.all(color: MarketplaceTheme.hairline),
            ),
            child: ProductPhoto(
              skuKey: product?.skuKey ?? item.itemCode,
              category: product?.category ?? 'General',
              imageUrl: product?.imageUrl,
              radius: 6,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${item.brand} ${item.name}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AzaText.rowTitle.copyWith(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 2),
                Text(
                  '${formatTzs(item.priceTzs)} each · ${item.sizeLabel}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AzaText.caption,
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Container(
                      decoration: BoxDecoration(
                        color: MarketplaceTheme.controlFill,
                        borderRadius: BorderRadius.circular(AzaRadius.pill),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          InkWell(
                            onTap: onDecrement,
                            borderRadius: BorderRadius.circular(AzaRadius.pill),
                            child: const Padding(
                              padding: EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 5,
                              ),
                              child: Icon(
                                Icons.remove_rounded,
                                size: 15,
                                color: MarketplaceTheme.ink,
                              ),
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            child: Text(
                              '${item.quantity}',
                              style: AzaText.label.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          InkWell(
                            onTap: onIncrement,
                            borderRadius: BorderRadius.circular(AzaRadius.pill),
                            child: const Padding(
                              padding: EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 5,
                              ),
                              child: Icon(
                                Icons.add_rounded,
                                size: 15,
                                color: MarketplaceTheme.ink,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    GestureDetector(
                      onTap: onRemove,
                      child: const Icon(
                        Icons.delete_outline_rounded,
                        size: 18,
                        color: MarketplaceTheme.subInk,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            formatTzs(item.lineTotalTzs),
            style: AzaText.rowAmount,
          ),
        ],
      ),
    );
  }
}
