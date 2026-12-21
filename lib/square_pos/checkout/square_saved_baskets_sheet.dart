import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../service/pos_local_store.dart';
import '../../service/pos_suspended_sale_model.dart';
import '../../utils/currency_formatter.dart';
import '../core/square_core.dart';

/// Saved carts management sheet ("Saved carts").
class SquareSavedBasketsSheet extends StatelessWidget {
  const SquareSavedBasketsSheet({super.key});

  static Future<SuspendedSale?> show(BuildContext context) {
    return showModalBottomSheet<SuspendedSale>(
      context: context,
      isScrollControlled: true,
      backgroundColor: SqColors.surface,
      builder: (sheetCtx) => SizedBox(
        height: MediaQuery.sizeOf(sheetCtx).height * 0.80,
        child: const SquareSavedBasketsSheet(),
      ),
    );
  }

  Future<void> _resume(BuildContext context, SuspendedSale sale) async {
    final store = context.read<PosLocalStore>();
    final sw = store.languageCode == 'sw';

    if (store.cartItems.isNotEmpty) {
      final action = await showModalBottomSheet<String>(
        context: context,
        backgroundColor: SqColors.surface,
        builder: (sheetCtx) => SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SqModalHeader(
                title: sw ? 'Kapu la sasa lina bidhaa' : 'Current cart not empty',
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      sw
                          ? 'Changanya na mauzo ya sasa au yabadilishe?'
                          : 'Merge this saved cart with the current sale, or replace it?',
                      style: SqText.rowSubtitle,
                    ),
                    const SizedBox(height: 16),
                    SqPrimaryPillButton(
                      label:
                          sw ? 'Badilisha kapu la sasa' : 'Replace current cart',
                      onPressed: () => Navigator.of(sheetCtx).pop('replace'),
                    ),
                    const SizedBox(height: 10),
                    SqSecondaryPillButton(
                      label:
                          sw ? 'Changanya kwenye kapu' : 'Merge into current cart',
                      onPressed: () => Navigator.of(sheetCtx).pop('merge'),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
      if (action == null) return;
      if (action == 'replace') {
        await store.clearCart();
      }
    }

    await store.resumeSuspendedSale(sale.id);
    if (context.mounted) {
      Navigator.of(context).pop(sale);
      final label = sale.customerName?.trim().isNotEmpty == true
          ? sale.customerName!.trim()
          : sale.id;
      showSqToast(
        context,
        sw ? 'Kapu limerejeshwa ($label)' : 'Resumed cart ($label)',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    SqThemeScope.watch(context);
    final store = context.watch<PosLocalStore>();
    final sw = store.languageCode == 'sw';
    final currency = store.profile.currency;
    final baskets = store.suspendedSales;
    final fmt = DateFormat('h:mm a · d MMM');

    return SafeArea(
      top: false,
      child: Column(
        children: [
          SqModalHeader(
            title: sw
                ? 'Makapu yaliyohifadhiwa (${baskets.length})'
                : 'Saved carts (${baskets.length})',
          ),
          Expanded(
            child: baskets.isEmpty
                ? Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(SqIcons.hold,
                            size: 38, color: SqColors.inkMuted),
                        const SizedBox(height: 12),
                        Text(
                          sw
                              ? 'Hakuna makapu yaliyohifadhiwa'
                              : 'No saved carts',
                          style: SqText.modalTitle,
                        ),
                      ],
                    ),
                  )
                : ListView.builder(
                    itemCount: baskets.length,
                    itemBuilder: (context, index) {
                      final sale = baskets[index];
                      final note = sale.comment?.trim() ?? '';
                      final baseSub =
                          '${sale.itemCount} ${sw ? 'bidhaa' : 'items'} · ${fmt.format(sale.createdAt)}';
                      return SqRow(
                        minHeight: 68,
                        subtitleMaxLines: 2,
                        onTap: () => _resume(context, sale),
                        title: sale.customerName?.trim().isNotEmpty == true
                            ? sale.customerName!.trim()
                            : sale.id,
                        subtitle: note.isNotEmpty ? '$baseSub\n$note' : baseSub,
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              formatMoney(sale.total, currency),
                              style: SqText.rowAmount,
                            ),
                            const SizedBox(width: 8),
                            IconButton(
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints(
                                minWidth: 36,
                                minHeight: 36,
                              ),
                              icon: Icon(
                                SqIcons.delete,
                                size: 18,
                                color: SqColors.inkMuted,
                              ),
                              onPressed: () async {
                                final ok = await showSqConfirmSheet(
                                  context,
                                  title: sw
                                      ? 'Futa kapu?'
                                      : 'Delete saved cart?',
                                  cancelLabel: sw ? 'Ghairi' : 'Cancel',
                                  confirmLabel: sw ? 'Futa' : 'Delete',
                                );
                                if (ok && context.mounted) {
                                  store.deleteSuspendedSale(sale.id);
                                  showSqToast(
                                    context,
                                    sw ? 'Kapu limefutwa' : 'Cart removed',
                                  );
                                }
                              },
                            ),
                          ],
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
