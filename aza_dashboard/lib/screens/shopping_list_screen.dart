import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../models/marketplace_models.dart';
import '../state/marketplace_state.dart';
import '../theme/marketplace_theme.dart';
import '../widgets/aza_ui.dart';
import 'basket_screen.dart';

/// Production Shopping List Comparator on a pure `#FFFFFF` surface:
/// Paste or type a grocery list in English or Swahili to compare complete-shop
/// totals vs. split-across-shops total and load the winning basket in one tap.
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
    final comparison =
        raw.isEmpty ? null : state.compareShoppingList(raw, _fulfilment);

    return Scaffold(
      backgroundColor: MarketplaceTheme.surface,
      body: Column(
        children: [
          AzaTopBar(
            title: sw ? 'Linganisha Orodha' : 'Shopping list',
            subtitle: sw
                ? 'Linganisha jumla ya maduka yaliyo karibu'
                : 'Compare total cost across nearby shops',
            showBack: true,
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.only(bottom: 32),
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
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
                                fontSize: 12.5,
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
                        options: [
                          (
                            value: FulfilmentType.delivery,
                            label: sw
                                ? 'Pamoja na usafiri'
                                : 'Include delivery',
                          ),
                          (
                            value: FulfilmentType.pickup,
                            label: sw ? 'Chukua dukani' : 'Pickup only',
                          ),
                        ],
                        onChanged: (v) => setState(() => _fulfilment = v),
                      ),
                    ],
                  ),
                ),

                if (comparison != null) ...[
                  if (comparison.matched.isEmpty)
                    const Padding(
                      padding: EdgeInsets.fromLTRB(16, 12, 16, 20),
                      child: Text(
                        'No catalog products matched those words yet. Try brand names or staples such as Korie, Sembe, Sugar, Rice, Milk, or Omo.',
                        style: AzaText.rowSubtitle,
                      ),
                    )
                  else ...[
                    AzaSectionHeader(
                      title: 'MATCHED ITEMS (${comparison.matched.length})',
                      trailing: comparison.unmatched.isNotEmpty
                          ? '${comparison.unmatched.length} unmatched'
                          : null,
                      subtleBackground: true,
                    ),
                    for (var i = 0; i < comparison.matched.length; i++)
                      Container(
                        decoration: const BoxDecoration(
                          border: Border(
                            bottom: BorderSide(color: MarketplaceTheme.hairline),
                          ),
                        ),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 11,
                        ),
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 2.5,
                              ),
                              decoration: BoxDecoration(
                                color: MarketplaceTheme.controlFill,
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                '${comparison.matched[i].quantity}×',
                                style: AzaText.label.copyWith(fontSize: 12),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                '${comparison.matched[i].product.brand} ${comparison.matched[i].product.name}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AzaText.rowTitle.copyWith(fontSize: 14),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              comparison.matched[i].product.sizeLabel,
                              style: AzaText.caption,
                            ),
                          ],
                        ),
                      ),
                    if (comparison.unmatched.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
                        child: Text(
                          'Not found: ${comparison.unmatched.join(', ')}',
                          style: AzaText.caption,
                        ),
                      ),

                    AzaSectionHeader(
                      title: sw ? 'ULINGANISHAJI WA MADUKA' : 'SHOP COMPARISON',
                      trailing:
                          'Split best: ${formatTzs(comparison.splitBestTotalTzs)}',
                      subtleBackground: true,
                    ),

                    ...comparison.shopOptions.map((opt) {
                      final isLowestComplete = opt.allItemsAvailable &&
                          comparison.shopOptions
                                  .where((o) => o.allItemsAvailable)
                                  .firstOrNull
                                  ?.shop
                                  .id ==
                              opt.shop.id;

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
                                Container(
                                  width: 38,
                                  height: 38,
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    color: MarketplaceTheme.toneFor(
                                      opt.shop.name,
                                    ),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Text(
                                    MarketplaceTheme.monogramFor(opt.shop.name),
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Flexible(
                                            child: Text(
                                              opt.shop.name,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: AzaText.modalTitle
                                                  .copyWith(fontSize: 15.5),
                                            ),
                                          ),
                                          if (isLowestComplete) ...[
                                            const SizedBox(width: 8),
                                            const AzaStatusPill(
                                              label: 'Best total',
                                              tone: AzaTone.positive,
                                            ),
                                          ],
                                        ],
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        opt.allItemsAvailable
                                            ? '${opt.availableCount}/${opt.totalRequestedCount} in stock · Items ${formatTzs(opt.itemsSubtotalTzs)} + Delivery ${opt.deliveryFeeTzs == 0 ? 'Free' : formatTzs(opt.deliveryFeeTzs)}'
                                            : '${opt.availableCount}/${opt.totalRequestedCount} available · Missing: ${opt.missingItems.join(', ')}',
                                        style: AzaText.caption,
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  formatTzs(opt.estimatedTotalTzs),
                                  style: AzaText.rowAmount.copyWith(
                                    fontSize: 15.5,
                                    color: isLowestComplete
                                        ? MarketplaceTheme.positiveFg
                                        : MarketplaceTheme.ink,
                                  ),
                                ),
                              ],
                            ),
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
