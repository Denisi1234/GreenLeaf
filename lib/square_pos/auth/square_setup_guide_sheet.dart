import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../service/pos_local_store.dart';
import '../../ui/products/inventory_product_item.dart';
import '../core/square_core.dart';
import '../items/square_item_editor_screen.dart';
import '../receipt/square_receipt_preview_screen.dart';
import '../settings/square_business_profile_screen.dart';

/// Authentic Square POS Mobile interactive "Setup Guide" checklist sheet.
/// Tracks the 4 live readiness milestones from [PosLocalStore]:
/// 1. Business profile named
/// 2. First item added to library
/// 3. Bluetooth receipt printer paired
/// 4. First sale completed
class SquareSetupGuideSheet extends StatelessWidget {
  const SquareSetupGuideSheet({super.key});

  static int completedCount(PosLocalStore store) {
    var done = 0;
    if (store.profile.storeName.trim().isNotEmpty) done++;
    if (store.inventory.isNotEmpty) done++;
    if (store.storePreferences.thermalPrinterAddress.trim().isNotEmpty) done++;
    if (store.orders.isNotEmpty) done++;
    return done;
  }

  static const int totalMilestones = 4;

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: SqColors.surface,
      builder: (_) => const SquareSetupGuideSheet(),
    );
  }

  @override
  Widget build(BuildContext context) {
    SqThemeScope.watch(context);
    final store = context.watch<PosLocalStore>();
    final sw = store.languageCode == 'sw';

    final hasProfile = store.profile.storeName.trim().isNotEmpty;
    final hasItems = store.inventory.isNotEmpty;
    final hasPrinter =
        store.storePreferences.thermalPrinterAddress.trim().isNotEmpty;
    final hasSale = store.orders.isNotEmpty;
    final done = completedCount(store);

    return SafeArea(
      top: false,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SqModalHeader(
            title: sw ? 'Mwongozo wa kuanza' : 'Setup Guide',
            subtitle: sw
                ? '$done kati ya $totalMilestones zimekamilika'
                : '$done of $totalMilestones completed',
          ),
          _MilestoneRow(
            done: hasProfile,
            title: sw ? 'Kamilisha taarifa za biashara' : 'Set up business profile',
            subtitle: hasProfile
                ? store.profile.storeName.trim()
                : (sw
                    ? 'Ongeza jina la duka, anwani na nembo'
                    : 'Add your store name, address, and logo'),
            onTap: () {
              Navigator.of(context).pop();
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const SquareBusinessProfileScreen(),
                ),
              );
            },
          ),
          _MilestoneRow(
            done: hasItems,
            title: sw ? 'Ongeza bidhaa ya kwanza' : 'Add your first item',
            subtitle: hasItems
                ? '${store.inventory.length} ${sw ? 'bidhaa kwenye stoo' : 'item(s) in library'}'
                : (sw
                    ? 'Unda bidhaa yenye bei na idadi ya stoo'
                    : 'Create an item with price and stock count'),
            onTap: () async {
              final nav = Navigator.of(context);
              nav.pop();
              final created = await nav.push<InventoryProductItem>(
                MaterialPageRoute<InventoryProductItem>(
                  builder: (_) => SquareItemEditorScreen(
                    nextCode: store.nextAutoProductCode(),
                  ),
                ),
              );
              if (created != null) {
                await store.addProduct(created);
              }
            },
          ),
          _MilestoneRow(
            done: hasPrinter,
            title: sw ? 'Unganisha printa ya risiti' : 'Connect receipt printer',
            subtitle: hasPrinter
                ? (store.storePreferences.thermalPrinterName.isNotEmpty
                    ? store.storePreferences.thermalPrinterName
                    : store.storePreferences.thermalPrinterAddress)
                : (sw
                    ? 'Oanisha printa ya Bluetooth (58mm / 80mm)'
                    : 'Pair a 58mm or 80mm Bluetooth thermal printer'),
            onTap: () async {
              final picked = await showSquarePrinterPicker(context);
              if (picked == null) return;
              await store.setStorePreferences(
                store.storePreferences.copyWith(
                  thermalPrinterName: picked.name,
                  thermalPrinterAddress: picked.address,
                ),
              );
            },
          ),
          _MilestoneRow(
            done: hasSale,
            showDivider: false,
            title: sw ? 'Fanya mauzo yako ya kwanza' : 'Take your first payment',
            subtitle: hasSale
                ? '${store.orders.length} ${sw ? 'miamala imerekodiwa' : 'sale(s) recorded'}'
                : (sw
                    ? 'Tumia kikokotoo au orodha ya bidhaa kwenye Mauzo'
                    : 'Use Keypad or Library on Checkout to ring up a sale'),
            onTap: () => Navigator.of(context).pop(),
          ),
          const SizedBox(height: 12),
        ],
      ),
    );
  }
}

class _MilestoneRow extends StatelessWidget {
  const _MilestoneRow({
    required this.done,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.showDivider = true,
  });

  final bool done;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final bool showDivider;

  @override
  Widget build(BuildContext context) {
    return SqRow(
      minHeight: 62,
      showDivider: showDivider,
      leading: Container(
        width: 26,
        height: 26,
        decoration: BoxDecoration(
          color: done ? SqColors.primary : SqColors.canvas,
          shape: BoxShape.circle,
          border: Border.all(
            color: done ? SqColors.primary : SqColors.borderStrong,
            width: 1.5,
          ),
        ),
        alignment: Alignment.center,
        child: done
            ? Icon(SqIcons.check, size: 15, color: SqColors.onPrimary)
            : null,
      ),
      title: title,
      subtitle: subtitle,
      showChevron: !done,
      onTap: onTap,
    );
  }
}
