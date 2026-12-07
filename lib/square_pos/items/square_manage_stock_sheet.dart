import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../service/pos_local_store.dart';
import '../../ui/products/inventory_product_item.dart';
import '../../utils/quantity_formatter.dart';
import '../core/square_core.dart';

/// Result returned by [SquareManageStockSheet.showWithReason].
class SquareStockAdjustmentResult {
  const SquareStockAdjustmentResult({
    required this.nextStock,
    required this.reasonId,
    required this.reasonLabel,
  });

  final double nextStock;
  final String reasonId;
  final String reasonLabel;
}

/// Exact Square POS Mobile "Manage Stock" bottom sheet with all 6 Square stock
/// reasons and live Current → New total tabular preview.
class SquareManageStockSheet {
  const SquareManageStockSheet._();

  static Future<double?> show(
    BuildContext context, {
    required InventoryProductItem product,
  }) async {
    final res = await showWithReason(context, product: product);
    return res?.nextStock;
  }

  static Future<SquareStockAdjustmentResult?> showWithReason(
    BuildContext context, {
    required InventoryProductItem product,
  }) async {
    final sw = context.read<PosLocalStore>().languageCode == 'sw';
    final ctrl = TextEditingController();
    String selected = 'received';

    final actions = <({String id, String label, String mode})>[
      (id: 'received', label: sw ? 'Mzigo umepokelewa' : 'Stock received', mode: '+'),
      (id: 'recount', label: sw ? 'Hesabu upya stoo' : 'Inventory recount', mode: '='),
      (id: 'damage', label: sw ? 'Uharibifu' : 'Damage', mode: '-'),
      (id: 'loss', label: sw ? 'Upotevu' : 'Loss', mode: '-'),
      (id: 'theft', label: sw ? 'Wizi' : 'Theft', mode: '-'),
      (id: 'return', label: sw ? 'Rudisha stoo' : 'Restock return', mode: '+'),
    ];

    double compute(String id, String raw) {
      final delta = double.tryParse(raw.trim().replaceAll(',', '')) ?? 0;
      final mode = actions.firstWhere((a) => a.id == id).mode;
      if (mode == '+') return roundQuantity(product.stockCount + delta);
      if (mode == '-') {
        return roundQuantity((product.stockCount - delta).clamp(0, 1e12));
      }
      return roundQuantity(delta.clamp(0, 1e12));
    }

    final result = await showModalBottomSheet<SquareStockAdjustmentResult>(
      context: context,
      isScrollControlled: true,
      backgroundColor: SqColors.surface,
      builder: (sheetCtx) => SqSheetScope(
        disposables: [ctrl],
        builder: (sheetCtx) => StatefulBuilder(
        builder: (sheetCtx, setSheet) {
          final selectedAction = actions.firstWhere((a) => a.id == selected);
          final mode = selectedAction.mode;
          final nextTotal = compute(selected, ctrl.text);
          final bottomInset = MediaQuery.viewInsetsOf(sheetCtx).bottom;

          return Padding(
            padding: EdgeInsets.only(bottom: bottomInset),
            child: SafeArea(
              top: false,
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.sizeOf(sheetCtx).height * 0.85,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SqModalHeader(
                      title: sw ? 'Rekebisha stoo' : 'Manage stock',
                      subtitle: product.name,
                      actionLabel: sw ? 'Hifadhi' : 'Save',
                      onAction: ctrl.text.trim().isEmpty
                          ? null
                          : () => Navigator.of(sheetCtx).pop(
                                SquareStockAdjustmentResult(
                                  nextStock: nextTotal,
                                  reasonId: selectedAction.id,
                                  reasonLabel: selectedAction.label,
                                ),
                              ),
                    ),
                    Flexible(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              (sw ? 'SABABU YA MAREKEBISHO' : 'STOCK ACTION'),
                              style: SqText.sectionLabel,
                            ),
                            const SizedBox(height: 10),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                for (final a in actions)
                                  SqFilterChip(
                                    label: a.label,
                                    selected: selected == a.id,
                                    onTap: () {
                                      setSheet(() {
                                        selected = a.id;
                                        if (a.mode == '=' &&
                                            ctrl.text.trim().isEmpty) {
                                          ctrl.text = formatQuantity(
                                              product.stockCount);
                                        }
                                      });
                                    },
                                  ),
                              ],
                            ),
                            const SizedBox(height: 16),
                            Text(
                              (mode == '='
                                  ? (sw
                                      ? 'IDADI MPYA STOO'
                                      : 'NEW STOCK COUNT')
                                  : mode == '+'
                                      ? (sw
                                          ? 'IDADI YA KUONGEZA'
                                          : 'QUANTITY TO ADD')
                                      : (sw
                                          ? 'IDADI YA KUTOA'
                                          : 'QUANTITY TO REMOVE')),
                              style: SqText.sectionLabel,
                            ),
                            const SizedBox(height: 8),
                            TextField(
                              controller: ctrl,
                              autofocus: true,
                              onChanged: (_) => setSheet(() {}),
                              keyboardType: product.allowFractional
                                  ? const TextInputType.numberWithOptions(
                                      decimal: true)
                                  : TextInputType.number,
                              style: SqText.rowAmount.copyWith(fontSize: 16),
                              decoration: InputDecoration(
                                hintText: '0',
                                suffixText: product.unit,
                              ),
                            ),
                            const SizedBox(height: 10),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                for (final step in const [1, 5, 10, 24])
                                  SqFilterChip(
                                    label: '+$step',
                                    selected: false,
                                    onTap: () {
                                      final cur = double.tryParse(
                                            ctrl.text
                                                .trim()
                                                .replaceAll(',', ''),
                                          ) ??
                                          0;
                                      final next = cur + step;
                                      ctrl.text = formatQuantity(next);
                                      setSheet(() {});
                                    },
                                  ),
                              ],
                            ),
                            const SizedBox(height: 14),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 14, vertical: 13),
                              decoration: BoxDecoration(
                                color: SqColors.surfaceSubtle,
                                borderRadius:
                                    BorderRadius.circular(SqRadius.md),
                              ),
                              child: Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    '${sw ? 'Sasa' : 'Current'}: ${formatStockWithUnit(product.stockCount, product.unit)}',
                                    style: SqText.rowSubtitle,
                                  ),
                                  Text(
                                    '→ ${formatStockWithUnit(nextTotal, product.unit)}',
                                    style: SqText.rowAmount.copyWith(
                                      color: nextTotal <= 0
                                          ? SqColors.negativeFg
                                          : SqColors.ink,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
      ),
    );
    return result;
  }
}
