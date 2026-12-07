import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../service/pos_local_store.dart';
import '../../service/pos_suspended_sale_model.dart';
import '../../utils/currency_formatter.dart';
import '../core/square_core.dart';

/// Prompt to name an open ticket / saved basket before suspending the sale.
class SquareSaveTicketSheet {
  SquareSaveTicketSheet._();

  static Future<SuspendedSale?> show(
    BuildContext context, {
    String? initialCustomerName,
  }) async {
    final store = context.read<PosLocalStore>();
    final sw = store.languageCode == 'sw';
    final nameCtrl = TextEditingController(
      text: initialCustomerName?.trim() ?? '',
    );
    final noteCtrl = TextEditingController();

    final result = await showModalBottomSheet<({String name, String note})>(
      context: context,
      isScrollControlled: true,
      backgroundColor: SqColors.surface,
      builder: (sheetCtx) => SqSheetScope(
        disposables: [nameCtrl, noteCtrl],
        builder: (sheetCtx) {
          final bottom = MediaQuery.viewInsetsOf(sheetCtx).bottom;
        return Padding(
          padding: EdgeInsets.only(bottom: bottom),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(sheetCtx).height * 0.72,
            ),
            child: SafeArea(
              top: false,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SqModalHeader(
                    title: sw ? 'Hifadhi tiketi' : 'Save open ticket',
                    actionLabel: sw ? 'Hifadhi' : 'Save',
                    onAction: () => Navigator.of(sheetCtx).pop((
                      name: nameCtrl.text.trim(),
                      note: noteCtrl.text.trim(),
                    )),
                  ),
                  Flexible(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            sw ? 'JINA LA TIKETI / MTEJA' : 'TICKET NAME / TABLE',
                            style: SqText.sectionLabel,
                          ),
                          const SizedBox(height: 8),
                          TextField(
                            controller: nameCtrl,
                            autofocus: true,
                            textInputAction: TextInputAction.next,
                            decoration: InputDecoration(
                              hintText: sw
                                  ? 'Mf. Meza 4 au Juma'
                                  : 'e.g. Table 4 or Walk-in customer',
                            ),
                          ),
                          const SizedBox(height: 16),
                          Text(
                            sw ? 'MAELEZO (SI LAZIMA)' : 'NOTE (OPTIONAL)',
                            style: SqText.sectionLabel,
                          ),
                          const SizedBox(height: 8),
                          TextField(
                            controller: noteCtrl,
                            maxLines: 2,
                            textInputAction: TextInputAction.done,
                            onSubmitted: (_) => Navigator.of(sheetCtx).pop((
                              name: nameCtrl.text.trim(),
                              note: noteCtrl.text.trim(),
                            )),
                            decoration: InputDecoration(
                              hintText: sw
                                  ? 'Maelezo mafupi ya oda...'
                                  : 'Order note or pickup details...',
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
    );

    if (result == null) return null;

    return store.suspendCurrentSale(
      customerName: result.name.isEmpty ? null : result.name,
      comment: result.note.isEmpty ? null : result.note,
    );
  }
}

/// Exact Square POS Mobile "Saved baskets" (Open Tickets) sheet.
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
                title: sw ? 'Kapu la sasa lina bidhaa' : 'Current sale not empty',
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      sw
                          ? 'Changanya na mauzo ya sasa au yabadilishe?'
                          : 'Merge this ticket with the current sale, or replace it?',
                      style: SqText.rowSubtitle,
                    ),
                    const SizedBox(height: 16),
                    SqPrimaryPillButton(
                      label:
                          sw ? 'Badilisha kapu la sasa' : 'Replace current sale',
                      onPressed: () => Navigator.of(sheetCtx).pop('replace'),
                    ),
                    const SizedBox(height: 10),
                    SqSecondaryPillButton(
                      label:
                          sw ? 'Changanya kwenye kapu' : 'Merge into current sale',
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
        sw ? 'Tiketi imerejeshwa ($label)' : 'Resumed ticket ($label)',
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
                ? 'Tiketi wazi (${baskets.length})'
                : 'Open tickets (${baskets.length})',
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
                              : 'No open tickets',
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
                                final ok = await showDialog<bool>(
                                  context: context,
                                  builder: (dCtx) => AlertDialog(
                                    title: Text(
                                      sw ? 'Futa tiketi?' : 'Delete ticket?',
                                    ),
                                    actions: [
                                      TextButton(
                                        onPressed: () =>
                                            Navigator.of(dCtx).pop(false),
                                        child: Text(sw ? 'Ghairi' : 'Cancel'),
                                      ),
                                      TextButton(
                                        onPressed: () =>
                                            Navigator.of(dCtx).pop(true),
                                        child: Text(
                                          sw ? 'Futa' : 'Delete',
                                          style: TextStyle(
                                            color: SqColors.negativeFg,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                );
                                if (ok == true && context.mounted) {
                                  store.deleteSuspendedSale(sale.id);
                                  showSqToast(
                                    context,
                                    sw ? 'Tiketi imefutwa' : 'Ticket removed',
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
