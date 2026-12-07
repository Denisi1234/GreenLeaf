import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../service/esc_pos_receipt_builder.dart';
import '../../service/pos_local_store.dart';
import '../../service/pos_order_models.dart';
import '../../service/thermal_printer_service.dart';
import '../../ui/receipt/receipt_document.dart';
import '../../utils/currency_formatter.dart';
import '../../utils/quantity_formatter.dart';
import '../core/square_core.dart';
import '../receipt/square_receipt_preview_screen.dart';

/// Exact Square POS Mobile "Transaction details" screen:
/// - `←` circle left | centered `Transaction details`
/// - Top stacked full-width 48px `#F5F5F5` bordered buttons: `Issue refund` & `New receipt`
/// - `Payment` header + timestamp, tender row, itemized receipt breakdown & total
class SquareTransactionDetailScreen extends StatefulWidget {
  const SquareTransactionDetailScreen({
    super.key,
    required this.order,
  });

  final CompletedOrder order;

  @override
  State<SquareTransactionDetailScreen> createState() =>
      _SquareTransactionDetailScreenState();
}

class _SquareTransactionDetailScreenState
    extends State<SquareTransactionDetailScreen> {
  bool _processingRefund = false;

  bool _isReversed(CompletedOrder order) => order.isReversed;

  Future<void> _issueRefund(CompletedOrder liveOrder, bool sw) async {
    if (_processingRefund) return;
    final store = context.read<PosLocalStore>();
    final currency = store.profile.currency;

    final reasons = <String>[
      sw ? 'Mteja amerudisha' : 'Customer return',
      sw ? 'Bidhaa imeharibika' : 'Damaged item',
      sw ? 'Kosa la bei' : 'Pricing mistake',
      sw ? 'Malipo mara mbili' : 'Duplicate charge',
      sw ? 'Nyingine' : 'Other',
    ];
    String selectedReason = reasons.first;
    bool restock = true;

    final confirmed = await showModalBottomSheet<({String reason, bool restock})>(
      context: context,
      isScrollControlled: true,
      backgroundColor: SqColors.surface,
      builder: (sheetCtx) => StatefulBuilder(
        builder: (sheetCtx, setSheet) => ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(sheetCtx).height * 0.85,
          ),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SqModalHeader(
                  title: sw ? 'Rudisha malipo' : 'Issue refund',
                ),
                Flexible(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.only(top: 16, bottom: 20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Text(
                                formatMoney(liveOrder.total, currency),
                                style: SqText.displayAmount
                                    .copyWith(fontSize: 32),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                sw
                                    ? 'Risiti ${liveOrder.receiptNo} itatiwa alama ya marejesho.'
                                    : 'Receipt ${liveOrder.receiptNo} will be marked as refunded.',
                                style: SqText.rowSubtitle.copyWith(fontSize: 14),
                              ),
                              const SizedBox(height: 18),
                              Text(
                                sw ? 'SABABU YA MAREJESHO' : 'REFUND REASON',
                                style: SqText.sectionLabel,
                              ),
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: [
                                  for (final r in reasons)
                                    SqFilterChip(
                                      label: r,
                                      selected: selectedReason == r,
                                      onTap: () =>
                                          setSheet(() => selectedReason = r),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 12),
                            ],
                          ),
                        ),
                        SqSwitchRow(
                          title: sw
                              ? 'Rudisha bidhaa kwenye stoo'
                              : 'Restock items to inventory',
                          subtitle: sw
                              ? 'Zima kama bidhaa zimeharibika'
                              : 'Turn off for damaged items',
                          value: restock,
                          onChanged: (v) => setSheet(() => restock = v),
                        ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 20, 16, 0),
                          child: SqPrimaryPillButton(
                            label: sw
                                ? 'Thibitisha marejesho'
                                : 'Confirm refund',
                            backgroundColor: SqColors.destructiveFill,
                            onPressed: () => Navigator.of(sheetCtx).pop((
                              reason: selectedReason,
                              restock: restock,
                            )),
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
      ),
    );

    if (confirmed == null || !mounted) return;
    setState(() => _processingRefund = true);
    try {
      await store.voidOrder(
        liveOrder.id,
        reason: confirmed.reason,
        restock: confirmed.restock,
      );
      if (!mounted) return;
      showSqToast(
        context,
        sw ? 'Malipo yamerudishwa' : 'Refund issued',
      );
    } catch (e) {
      if (mounted) showSqToast(context, e.toString(), isError: true);
    } finally {
      if (mounted) setState(() => _processingRefund = false);
    }
  }

  Future<void> _printThermal(CompletedOrder liveOrder, bool sw) async {
    final store = context.read<PosLocalStore>();
    final profile = store.profile;
    final receipt = ReceiptDocument(
      order: liveOrder,
      languageCode: store.languageCode,
      storeName: profile.storeName,
      storeAddress: profile.physicalAddress,
      storePhone: profile.contactNumber,
      storeTaxId: profile.taxId,
      storeLogoPath: profile.logoPath,
      currency: profile.currency,
      settings: store.receiptSettings,
    );
    var prefs = store.storePreferences;
    var address = prefs.thermalPrinterAddress.trim();
    if (address.isEmpty) {
      final picked = await showSquarePrinterPicker(context);
      if (picked == null || !context.mounted) return;
      address = picked.address;
      prefs = prefs.copyWith(
        thermalPrinterName: picked.name,
        thermalPrinterAddress: picked.address,
      );
      await store.setStorePreferences(prefs);
    }
    try {
      await ThermalPrinterService.instance.printReceipt(
        receipt: receipt,
        address: address,
        paperWidth: ThermalPaperWidth.fromMm(prefs.thermalPaperWidthMm),
        openCashDrawer: prefs.openCashDrawerOnPrint,
      );
      if (mounted) {
        showSqToast(context, sw ? 'Risiti imechapishwa' : 'Receipt printed');
      }
    } catch (e) {
      if (mounted) showSqToast(context, e.toString(), isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    SqThemeScope.watch(context);
    final store = context.watch<PosLocalStore>();
    final sw = store.languageCode == 'sw';
    final currency = store.profile.currency;

    final liveOrder = store.orders.firstWhere(
      (o) => o.id == widget.order.id,
      orElse: () => widget.order,
    );
    final reversed = _isReversed(liveOrder);
    final canRefund = !reversed && store.hasPermission('Process Returns');
    final linesSubtotal = liveOrder.lines
        .fold<double>(0.0, (sum, l) => sum + l.lineTotal);
    final discAmt = liveOrder.discountAmount ?? 0.0;
    final exclusiveTax =
        (liveOrder.total - (linesSubtotal - discAmt).clamp(0.0, double.infinity));

    return Scaffold(
      backgroundColor: SqColors.canvas,
      body: Column(
        children: [
          SqModalHeader(
            title: sw ? 'Maelezo ya muamala' : 'Transaction details',
            useBack: true,
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.only(bottom: 32),
              children: [
                // Top stacked Square action buttons (Issue refund & View receipt)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
                  child: Column(
                    children: [
                      if (canRefund) ...[
                        SizedBox(
                          width: double.infinity,
                          child: SqSecondaryPillButton(
                            height: 48,
                            destructive: true,
                            label: _processingRefund
                                ? (sw ? 'Inarejesha…' : 'Issuing refund…')
                                : (sw ? 'Rudisha malipo' : 'Issue refund'),
                            onPressed: _processingRefund
                                ? null
                                : () => _issueRefund(liveOrder, sw),
                          ),
                        ),
                        const SizedBox(height: 10),
                      ],
                      Row(
                        children: [
                          Expanded(
                            child: SqSecondaryPillButton(
                              height: 48,
                              label: sw ? 'Tazama risiti' : 'View receipt',
                              onPressed: () {
                                Navigator.of(context).push(
                                  MaterialPageRoute<void>(
                                    builder: (_) => SquareReceiptPreviewScreen(
                                        order: liveOrder),
                                  ),
                                );
                              },
                            ),
                          ),
                          const SizedBox(width: 8),
                          SqCircleButton(
                            size: 48,
                            iconSize: 20,
                            icon: Icons.shopping_bag_outlined,
                            tooltip:
                                sw ? 'Ongeza tena kapuni' : 'Ring up again',
                            onTap: () async {
                              final added = await store
                                  .duplicateOrderToCart(liveOrder.id);
                              if (!context.mounted) return;
                              showSqToast(
                                context,
                                added > 0
                                    ? (sw
                                        ? 'Bidhaa $added zimeongezwa kwenye mauzo'
                                        : 'Added $added item${added == 1 ? '' : 's'} to current sale')
                                    : (sw
                                        ? 'Bidhaa hazina stoo ya kutosha'
                                        : 'Items are currently out of stock'),
                                isError: added == 0,
                              );
                            },
                          ),
                          const SizedBox(width: 8),
                          SqCircleButton(
                            size: 48,
                            iconSize: 20,
                            icon: SqIcons.print,
                            tooltip: sw ? 'Chapisha' : 'Print',
                            onTap: () => _printThermal(liveOrder, sw),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                Divider(height: 1, thickness: 1, color: SqColors.divider),

                // Payment Header + Timestamp
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 18, 16, 8),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        sw ? 'Malipo' : 'Payment',
                        style: SqText.modalTitle.copyWith(fontSize: 17),
                      ),
                      Text(
                        '${liveOrder.date} · ${liveOrder.time}',
                        style: SqText.rowSubtitle,
                      ),
                    ],
                  ),
                ),

                // Tender & Receipt Summary Row
                SqRow(
                  leading: Icon(
                    _iconForMethod(liveOrder.paymentMethod),
                    size: 22,
                    color: SqColors.inkSecondary,
                  ),
                  title: liveOrder.paymentMethod,
                  subtitle: [
                    liveOrder.receiptNo,
                    if (liveOrder.customerName?.trim().isNotEmpty == true)
                      liveOrder.customerName!.trim(),
                    if (liveOrder.cashierName.trim().isNotEmpty)
                      liveOrder.cashierName.trim(),
                    if (liveOrder.register.trim().isNotEmpty)
                      liveOrder.register.trim(),
                  ].join(' · '),
                  trailing: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        formatMoney(liveOrder.total, currency),
                        style: SqText.rowAmount,
                      ),
                      if (reversed) ...[
                        const SizedBox(height: 3),
                        SqStatusPill(
                          label: liveOrder.status,
                          tone: SqTone.negative,
                        ),
                      ],
                    ],
                  ),
                ),

                // Itemized Breakdown
                SqSectionHeader(
                  title: sw ? 'BIDHAA' : 'ITEMS',
                ),
                for (final line in liveOrder.lines)
                  SqRow(
                    minHeight: 54,
                    title: line.itemName,
                    subtitle:
                        '${formatQtyForReceipt(line.quantity, line.unit)} × ${formatMoney(line.unitPriceValue, currency)}',
                    trailing: Text(
                      formatMoney(line.lineTotal, currency),
                      style: SqText.rowAmount,
                    ),
                  ),

                // Subtotal, Discount, Tax, Total & Cash Breakdown
                if (discAmt > 0 || exclusiveTax > 0.005) ...[
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          sw ? 'Jumla ndogo' : 'Subtotal',
                          style: SqText.rowSubtitle,
                        ),
                        Text(
                          formatMoney(linesSubtotal, currency),
                          style: SqText.rowSubtitle,
                        ),
                      ],
                    ),
                  ),
                  if (discAmt > 0)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            liveOrder.discountLabel?.trim().isNotEmpty == true
                                ? liveOrder.discountLabel!.trim()
                                : (sw ? 'Punguzo' : 'Discount'),
                            style: SqText.rowSubtitle,
                          ),
                          Text(
                            '−${formatMoney(discAmt, currency)}',
                            style: SqText.rowSubtitle
                                .copyWith(color: SqColors.ink),
                          ),
                        ],
                      ),
                    ),
                  if (exclusiveTax > 0.005)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            store.taxSettings.taxLabel.isNotEmpty
                                ? store.taxSettings.taxLabel
                                : (sw ? 'Kodi' : 'Tax'),
                            style: SqText.rowSubtitle,
                          ),
                          Text(
                            formatMoney(exclusiveTax, currency),
                            style: SqText.rowSubtitle,
                          ),
                        ],
                      ),
                    ),
                ],
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        sw ? 'Jumla' : 'Total',
                        style: SqText.modalTitle,
                      ),
                      Text(
                        formatMoney(liveOrder.total, currency),
                        style: SqText.kpiValue,
                      ),
                    ],
                  ),
                ),
                if (liveOrder.cashTendered > 0)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          sw ? 'Taslimu iliyopokelewa' : 'Cash tendered',
                          style: SqText.rowSubtitle,
                        ),
                        Text(
                          formatMoney(liveOrder.cashTendered, currency),
                          style: SqText.rowSubtitle.copyWith(
                            color: SqColors.ink,
                          ),
                        ),
                      ],
                    ),
                  ),
                if (liveOrder.changeDue > 0)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          sw ? 'Chenji' : 'Change due',
                          style: SqText.rowSubtitle,
                        ),
                        Text(
                          formatMoney(liveOrder.changeDue, currency),
                          style: SqText.rowSubtitle.copyWith(
                            color: SqColors.ink,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  IconData _iconForMethod(String method) {
    final lower = method.toLowerCase();
    if (lower.contains('card')) return SqIcons.card;
    if (lower.contains('mobile')) return SqIcons.mobileMoney;
    if (lower.contains('credit') || lower.contains('debit')) {
      return SqIcons.credit;
    }
    return SqIcons.cash;
  }
}
