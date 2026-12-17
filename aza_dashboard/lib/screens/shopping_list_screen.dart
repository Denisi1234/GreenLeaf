import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../models/marketplace_models.dart';
import '../state/marketplace_state.dart';
import '../theme/marketplace_theme.dart';
import '../widgets/aza_ui.dart';
import 'basket_screen.dart';

/// Clean Shopping List Comparator: paste or type a list in English or Swahili
/// (e.g. "2x Korie oil, Sembe 2kg, Sukari, Maziwa") to compare complete-shop
/// totals vs. split-across-shops total and add the winning basket in one tap.
class ShoppingListScreen extends StatefulWidget {
  const ShoppingListScreen({super.key});

  @override
  State<ShoppingListScreen> createState() => _ShoppingListScreenState();
}

class _ShoppingListScreenState extends State<ShoppingListScreen> {
  final TextEditingController _listCtrl = TextEditingController();
  FulfilmentType _fulfilment = FulfilmentType.delivery;

  static const String _sampleList =
      '1x Korie cooking oil\n1x Azam sembe\n1x Sukari 1kg\n2x Tanga Fresh milk';

  @override
  void dispose() {
    _listCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<MarketplaceState>();
    final sw = state.isSwahili;
    final raw = _listCtrl.text.trim();
    final comparison = raw.isEmpty
        ? null
        : state.compareShoppingList(raw, _fulfilment);

    return Scaffold(
      backgroundColor: MarketplaceTheme.homeCanvas,
      body: Column(
        children: [
          AzaTopBar(
            title: sw ? 'Linganisha Orodha' : 'Shopping list',
            subtitle: sw
                ? 'Linganisha jumla ya maduka yote'
                : 'Compare total cost across nearby shops',
            showBack: true,
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
              children: [
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: MarketplaceTheme.surface,
                    borderRadius: BorderRadius.circular(AzaRadius.lg),
                    boxShadow: MarketplaceTheme.cardShadow,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            sw ? 'ORODHA YA BIDHAA' : 'YOUR ITEMS',
                            style: AzaText.sectionLabel,
                          ),
                          const Spacer(),
                          GestureDetector(
                            onTap: () {
                              HapticFeedback.selectionClick();
                              _listCtrl.text = _sampleList;
                              setState(() {});
                            },
                            child: Text(
                              sw ? 'Tumia mfano' : 'Try sample list',
                              style: AzaText.label.copyWith(
                                fontSize: 12,
                                color: MarketplaceTheme.positiveFg,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: _listCtrl,
                        minLines: 3,
                        maxLines: 6,
                        onChanged: (_) => setState(() {}),
                        style: AzaText.rowTitle.copyWith(fontSize: 14.5),
                        decoration: InputDecoration(
                          hintText: sw
                              ? 'Andika bidhaa kwa mstari (mf. 2x Mafuta, Sembe, Sukari, Maziwa)'
                              : 'Type or paste items separated by commas or new lines\nExample: Korie oil, Sembe 2kg, Sugar, 2x Milk',
                          alignLabelWithHint: true,
                        ),
                      ),
                      const SizedBox(height: 12),
                      AzaSegmentedControl<FulfilmentType>(
                        value: _fulfilment,
                        options: const [
                          (
                            value: FulfilmentType.delivery,
                            label: 'Include delivery',
                          ),
                          (
                            value: FulfilmentType.pickup,
                            label: 'Pickup only',
                          ),
                        ],
                        onChanged: (v) => setState(() => _fulfilment = v),
                      ),
                    ],
                  ),
                ),

                if (comparison != null) ...[
                  const SizedBox(height: 18),
                  if (comparison.matched.isEmpty)
                    Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: MarketplaceTheme.surface,
                        borderRadius: BorderRadius.circular(AzaRadius.lg),
                      ),
                      child: const Text(
                        'No catalog products matched those words yet. Try brand names or staples such as Korie, Sembe, Sugar, Rice, Milk, or Omo.',
                        style: AzaText.rowSubtitle,
                      ),
                    )
                  else ...[
                    // Clean matched items summary
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: MarketplaceTheme.surface,
                        borderRadius: BorderRadius.circular(AzaRadius.lg),
                        boxShadow: MarketplaceTheme.cardShadow,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'MATCHED (${comparison.matched.length})',
                            style: AzaText.sectionLabel,
                          ),
                          const SizedBox(height: 8),
                          for (var i = 0; i < comparison.matched.length; i++)
                            Padding(
                              padding: EdgeInsets.only(
                                bottom: i == comparison.matched.length - 1
                                    ? 0
                                    : 6,
                              ),
                              child: Row(
                                children: [
                                  Text(
                                    '${comparison.matched[i].quantity}×',
                                    style: AzaText.label.copyWith(
                                      color: MarketplaceTheme.subInk,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      '${comparison.matched[i].product.brand} ${comparison.matched[i].product.name}',
                                      style: AzaText.rowTitle.copyWith(
                                        fontSize: 14,
                                      ),
                                    ),
                                  ),
                                  Text(
                                    comparison.matched[i].product.sizeLabel,
                                    style: AzaText.caption,
                                  ),
                                ],
                              ),
                            ),
                          if (comparison.unmatched.isNotEmpty) ...[
                            const Divider(height: 18),
                            Text(
                              'Not found: ${comparison.unmatched.join(', ')}',
                              style: AzaText.caption,
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),

                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Shop comparison',
                          style: AzaText.modalTitle,
                        ),
                        Text(
                          'Split best: ${formatTzs(comparison.splitBestTotalTzs)}',
                          style: AzaText.caption,
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),

                    ...comparison.shopOptions.map((opt) {
                      final isLowestComplete = opt.allItemsAvailable &&
                          comparison.shopOptions
                                  .where((o) => o.allItemsAvailable)
                                  .firstOrNull
                                  ?.shop
                                  .id ==
                              opt.shop.id;

                      return Container(
                        margin: const EdgeInsets.only(bottom: 12),
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: MarketplaceTheme.surface,
                          borderRadius: BorderRadius.circular(AzaRadius.lg),
                          boxShadow: MarketplaceTheme.cardShadow,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    opt.shop.name,
                                    style: AzaText.modalTitle.copyWith(
                                      fontSize: 15.5,
                                    ),
                                  ),
                                ),
                                Text(
                                  formatTzs(opt.estimatedTotalTzs),
                                  style: AzaText.rowAmount.copyWith(
                                    fontSize: 16,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              opt.allItemsAvailable
                                  ? '${opt.availableCount}/${opt.totalRequestedCount} in stock · Items ${formatTzs(opt.itemsSubtotalTzs)} + Delivery ${opt.deliveryFeeTzs == 0 ? 'Free' : formatTzs(opt.deliveryFeeTzs)}'
                                  : '${opt.availableCount}/${opt.totalRequestedCount} available · Missing: ${opt.missingItems.join(', ')}',
                              style: AzaText.caption,
                            ),
                            if (isLowestComplete) ...[
                              const SizedBox(height: 4),
                              Text(
                                'Lowest single-shop total',
                                style: AzaText.caption.copyWith(
                                  color: MarketplaceTheme.positiveFg,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                            if (opt.availableCount > 0) ...[
                              const SizedBox(height: 12),
                              isLowestComplete
                                  ? AzaPrimaryPillButton(
                                      height: 42,
                                      label:
                                          'Add ${opt.availableCount} items from ${opt.shop.name}',
                                      onPressed: () {
                                        final count =
                                            state.addMatchedListFromShop(
                                          opt.shop,
                                          comparison.matched,
                                        );
                                        showAzaToast(
                                          context,
                                          'Added $count items from ${opt.shop.name}',
                                        );
                                        showCheckoutSheet(
                                          context,
                                          onOrderPlaced: () =>
                                              Navigator.of(context).pop(),
                                        );
                                      },
                                    )
                                  : AzaOutlinedActionButton(
                                      height: 40,
                                      label:
                                          'Add ${opt.availableCount} items from ${opt.shop.name}',
                                      onPressed: () {
                                        final count =
                                            state.addMatchedListFromShop(
                                          opt.shop,
                                          comparison.matched,
                                        );
                                        showAzaToast(
                                          context,
                                          'Added $count items from ${opt.shop.name}',
                                        );
                                      },
                                    ),
                            ],
                          ],
                        ),
                      );
                    }),
                  ],
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
