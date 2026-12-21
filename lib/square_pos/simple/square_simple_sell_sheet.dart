import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../service/pos_local_store.dart';
import '../../ui/products/inventory_product_item.dart';
import '../../utils/currency_formatter.dart';
import '../../utils/quantity_formatter.dart';
import '../core/square_core.dart';

enum SimpleRowOption { addToSale, editItem, adjustStock }

/// Compact row action sheet opened only from a row's trailing `⋮` button
/// or long-press, keeping normal row taps purely 1-tap add-to-sale.
class SquareSimpleItemOptionsSheet extends StatelessWidget {
  const SquareSimpleItemOptionsSheet({super.key, required this.item});

  final InventoryProductItem item;

  static Future<SimpleRowOption?> show(
    BuildContext context, {
    required InventoryProductItem item,
  }) {
    return showModalBottomSheet<SimpleRowOption>(
      context: context,
      backgroundColor: SqColors.surface,
      builder: (_) => SquareSimpleItemOptionsSheet(item: item),
    );
  }

  @override
  Widget build(BuildContext context) {
    SqThemeScope.watch(context);
    final store = context.watch<PosLocalStore>();
    final sw = store.languageCode == 'sw';
    final currency = store.profile.currency;
    final canManageInv = store.hasPermission('Manage Inventory');
    final unit = item.unit.trim().isEmpty ? 'Pcs' : item.unit.trim();
    final stockDesc = !item.trackStock
        ? (sw ? 'Wazi' : 'Unlimited')
        : (item.isAmountOnly
            ? formatMoney(item.stockCount, currency)
            : formatStockWithUnit(item.stockCount, unit));

    return SafeArea(
      top: false,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SqModalHeader(
            title: item.name,
            subtitle:
                '${item.isAmountOnly ? (sw ? 'Kwa pesa' : 'By amount') : formatMoney(item.sellingPrice, currency)} · ${sw ? 'Stoo' : 'Stock'}: $stockDesc',
          ),
          SqRow(
            leading: Icon(SqIcons.add, size: 20, color: SqColors.ink),
            title: sw ? 'Ongeza kwenye mauzo' : 'Add to sale',
            showDivider: canManageInv,
            onTap: () => Navigator.of(context).pop(SimpleRowOption.addToSale),
          ),
          if (canManageInv) ...[
            SqRow(
              leading: Icon(Icons.edit_outlined, size: 20, color: SqColors.ink),
              title: sw ? 'Badili bei / bidhaa' : 'Edit item & price',
              showDivider: item.trackStock,
              showChevron: true,
              onTap: () => Navigator.of(context).pop(SimpleRowOption.editItem),
            ),
            if (item.trackStock)
              SqRow(
                leading: Icon(Icons.tune_rounded, size: 20, color: SqColors.ink),
                title: sw ? 'Rekebisha stoo' : 'Adjust stock',
                showDivider: false,
                showChevron: true,
                onTap: () =>
                    Navigator.of(context).pop(SimpleRowOption.adjustStock),
              ),
          ],
          const SizedBox(height: 8),
        ],
      ),
    );
  }
}
