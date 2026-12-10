import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../service/app_notification_service.dart';
import '../../service/pos_local_store.dart';
import '../../service/pos_suspended_sale_model.dart';
import '../../ui/models/product_item.dart';
import '../../ui/payment/payment_view_model.dart';
import '../../utils/currency_formatter.dart';
import '../../utils/quantity_formatter.dart';
import '../core/square_core.dart';
import '../customers/square_customers_screen.dart';
import '../receipt/square_receipt_screen.dart';
import 'square_payment_sheets.dart';

enum _TenderStage { selectType, cash, split }

/// Exact 2025–2026 Square POS Mobile Tender / Payment Flow:
/// 1. Select Payment Type:
///    - Top bar: `×` circle left | underlined `Split payment` right
///    - Left-aligned 40px bold tabular total + subtle Customer / Discount pills
///    - Primary `#F7F7F7` card with solid `#000000` pill `Pay exact cash`
///    - Flat 56px hairline tender rows (zero left icons, thin `>` chevron):
///      Cash, Mobile Money, Card, Customer Credit
/// 2. Cash Tender Sub-View:
///    - `←` circle left | `Cash` center
///    - 2x2 Quick Cash Bills grid + Custom amount input + live green Change due
///    - Solid `#000000` full-pill `Tender` button
/// 3. Split Payment Sub-View:
///    - Quick equal split (`2`, `3`, `4`) or custom split entries + remaining due
class SquareTenderScreen extends StatefulWidget {
  const SquareTenderScreen({
    super.key,
    required this.items,
    this.initialCustomerName,
    this.initialDiscountAmount = 0,
    this.initialDiscountLabel,
    this.initialTaxExempt = false,
  });

  final List<ProductItem> items;
  final String? initialCustomerName;
  final double initialDiscountAmount;
  final String? initialDiscountLabel;
  final bool initialTaxExempt;

  @override
  State<SquareTenderScreen> createState() => _SquareTenderScreenState();
}

class _SquareTenderScreenState extends State<SquareTenderScreen> {
  late final PaymentViewModel _vm;
  final TextEditingController _customCashCtrl = TextEditingController();
  final TextEditingController _splitAmountCtrl = TextEditingController();

  _TenderStage _stage = _TenderStage.selectType;
  String _splitMethod = 'Cash';

  @override
  void initState() {
    super.initState();
    _vm = PaymentViewModel(
      store: context.read<PosLocalStore>(),
      initialItems: widget.items,
    );
    if (widget.initialCustomerName != null &&
        widget.initialCustomerName!.trim().isNotEmpty) {
      _vm.setCustomer(widget.initialCustomerName!.trim());
    }
    if (widget.initialDiscountAmount > 0) {
      _vm.setDiscount(
        widget.initialDiscountAmount,
        widget.initialDiscountLabel,
      );
    }
    if (widget.initialTaxExempt) {
      _vm.setTaxExempt(true);
    }
  }

  @override
  void dispose() {
    _customCashCtrl.dispose();
    _splitAmountCtrl.dispose();
    _vm.dispose();
    super.dispose();
  }

  List<double> _quickCashAmounts(double total) {
    if (total <= 0) return const [];
    final out = <double>{total};
    for (final step in const [
      1000.0,
      2000.0,
      5000.0,
      10000.0,
      20000.0,
      50000.0,
      100000.0,
    ]) {
      final rounded = ((total / step).ceil()) * step;
      if (rounded > total) out.add(rounded);
      if (out.length >= 4) break;
    }
    return out.toList()..sort();
  }

  Future<void> _selectCustomer() async {
    final chosen = await Navigator.of(context).push<String>(
      MaterialPageRoute<String>(
        builder: (_) => const SquareCustomersScreen(isSelectionMode: true),
      ),
    );
    if (chosen != null && chosen.trim().isNotEmpty && mounted) {
      setState(() => _vm.setCustomer(chosen.trim()));
    }
  }

  Future<void> _openDiscount() async {
    final res = await SquareDiscountSheet.show(
      context,
      subtotal: _vm.subtotal,
      currentAmount: _vm.discountAmount,
    );
    if (res != null && mounted) {
      setState(() => _vm.setDiscount(
            res['amount'] as double,
            res['label'] as String?,
          ));
    }
  }

  Future<void> _recordCreditSale() async {
    if (_vm.savingSale || _vm.saleCompleted || !_vm.hasItems) return;
    String? customer = _vm.selectedCustomer;
    if (customer == null) {
      final chosen = await Navigator.of(context).push<String>(
        MaterialPageRoute<String>(
          builder: (_) => const SquareCustomersScreen(isSelectionMode: true),
        ),
      );
      if (chosen == null || chosen.trim().isEmpty || !mounted) return;
      customer = chosen.trim();
      setState(() => _vm.setCustomer(customer));
    }
    final store = context.read<PosLocalStore>();
    final decision = await SquareCreditChargeSheet.show(
      context,
      customerName: customer,
      total: _vm.grandTotal,
      currentBalance: store.customerByName(customer)?.debitBalance ?? 0,
    );
    if (decision == null || !mounted) return;
    final paidNow = decision.paidNow.clamp(0.0, _vm.grandTotal).toDouble();
    final remaining = ((_vm.grandTotal - paidNow) * 100).round() / 100;
    if (paidNow <= 0.005) {
      await _completeTender(method: 'Credit', customerNameOverride: customer);
    } else if (remaining <= 0.005) {
      await _completeTender(
        method: decision.paymentMethod,
        cashTendered: decision.paymentMethod == 'Cash' ? paidNow : 0,
        customerNameOverride: customer,
      );
    } else {
      final splitMethod =
          'Split: ${decision.paymentMethod} (${formatCurrency(paidNow)}) + Credit (${formatCurrency(remaining)})';
      await _completeTender(
        method: splitMethod,
        cashTendered: decision.paymentMethod == 'Cash' ? paidNow : 0,
        customerNameOverride: customer,
      );
    }
  }

  bool _validateStock(bool sw) {
    final store = context.read<PosLocalStore>();
    final inventoryByCode = <String, double>{};
    final inventoryByName = <String, double>{};
    for (final item in store.inventory) {
      final c = item.code.trim();
      if (c.isNotEmpty) {
        inventoryByCode[c] = item.stockCount;
      } else {
        inventoryByName[item.name.trim()] = item.stockCount;
      }
    }
    for (final line in _vm.orderLines) {
      final code = line.product.code?.trim() ?? '';
      // Custom keypad items are not tracked in inventory.
      if (code.startsWith('CUSTOM-')) continue;
      final inInventory = code.isNotEmpty
          ? inventoryByCode.containsKey(code)
          : inventoryByName.containsKey(line.product.name.trim());
      if (!inInventory) continue;
      final available = code.isNotEmpty
          ? (inventoryByCode[code] ?? 0.0)
          : (inventoryByName[line.product.name.trim()] ?? 0.0);
      if (available + 0.0001 < line.quantity) {
        showSqToast(
          context,
          sw
              ? 'Stoo ya ${line.product.name} haitoshi (${formatStockWithUnit(available, line.product.unit)})'
              : 'Only ${formatStockWithUnit(available, line.product.unit)} of ${line.product.name} left',
          isError: true,
        );
        return false;
      }
    }
    return true;
  }

  Future<void> _completeTender({
    required String method,
    double? cashTendered,
    String? customerNameOverride,
  }) async {
    if (_vm.savingSale || _vm.saleCompleted || !_vm.hasItems) return;
    final store = context.read<PosLocalStore>();
    final sw = store.languageCode == 'sw';
    if (!_validateStock(sw)) return;

    final tendered = cashTendered ?? _vm.cashReceived ?? _vm.grandTotal;
    if (method == 'Cash' && tendered + 0.001 < _vm.grandTotal) {
      showSqToast(
        context,
        sw
            ? 'Fedha iliyopokelewa ni ndogo kuliko jumla'
            : 'Cash tendered must be at least ${formatMoney(_vm.grandTotal, store.profile.currency)}',
        isError: true,
      );
      return;
    }

    HapticFeedback.mediumImpact();
    setState(() => _vm.setSavingSale(true));
    try {
      final profile = store.profile;
      final currentStaffName = store.currentUser?.name.trim() ?? '';
      final cashier = currentStaffName.isNotEmpty
          ? currentStaffName
          : (profile.ownerName.isEmpty ? 'Cashier' : profile.ownerName);
      final defaultReg = store.storePreferences.defaultRegisterName.trim();
      final register = store.openShift?.register ??
          (defaultReg.isNotEmpty ? defaultReg : 'Register 1');
      final completed = await store.completeCashSale(
        items: _vm.orderLines,
        cashTendered: method == 'Cash' ? tendered : (cashTendered ?? 0),
        cashierName: cashier,
        registerName: register,
        customerName: customerNameOverride ?? _vm.selectedCustomer,
        discountAmount: _vm.appliedDiscount > 0 ? _vm.appliedDiscount : null,
        discountLabel: _vm.discountAmount > 0 ? _vm.discountLabel : null,
        paymentMethod: method,
        taxExempt: _vm.taxExempt,
      );
      _vm.markSaleCompleted();
      unawaited(
        AppNotificationService.instance
            .showSaleNotification(
              receiptNo: completed.receiptNo,
              totalAmount: completed.total,
              currency: profile.currency.isNotEmpty ? profile.currency : 'TSh',
            )
            .catchError((Object _) {}),
      );
      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) => SquareReceiptScreen(order: completed),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      showSqToast(context, e.toString(), isError: true);
      setState(() => _vm.setSavingSale(false));
    }
  }

  @override
  Widget build(BuildContext context) {
    SqThemeScope.watch(context);
    final store = context.watch<PosLocalStore>();
    final sw = store.languageCode == 'sw';
    final currency = store.profile.currency;
    final canDiscount = store.hasPermission('Discounts');

    return PopScope(
      canPop: !_vm.savingSale,
      child: Scaffold(
        backgroundColor: SqColors.canvas,
        body: Stack(
          children: [
            AnimatedSwitcher(
              duration: SqMotion.medium,
              switchInCurve: SqMotion.curve,
              switchOutCurve: Curves.easeInCubic,
              child: KeyedSubtree(
                key: ValueKey<_TenderStage>(_stage),
                child: _stage == _TenderStage.selectType
                    ? _buildSelectType(sw, currency, canDiscount)
                    : _stage == _TenderStage.cash
                        ? _buildCashTender(sw, currency)
                        : _buildSplitTender(sw, currency),
              ),
            ),
            if (_vm.savingSale)
              Container(
                color: Colors.black.withValues(alpha: SqColors.isDark ? 0.6 : 0.3),
                alignment: Alignment.center,
                padding: const EdgeInsets.symmetric(horizontal: SqSpace.xxxl),
                child: SqCardSkeleton(
                  compact: true,
                  label: sw ? 'Inakamilisha malipo…' : 'Processing payment…',
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildSelectType(bool sw, String? currency, bool canDiscount) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Exact Square 2026 Tender Header: × circle left | underlined "Split payment" right
        SqModalHeader(
          title: '',
          showDivider: false,
          actionLabel: sw ? 'Gawanya malipo' : 'Split payment',
          actionUnderline: true,
          onAction: () {
            _splitAmountCtrl.text = _vm.remainingDue.toStringAsFixed(0);
            setState(() => _stage = _TenderStage.split);
          },
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.only(bottom: 24),
            children: [
              // Left-aligned huge bold Square total
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: SqAnimatedAmount(
                        text: formatMoney(_vm.grandTotal, currency),
                        style: SqText.displayAmount,
                      ),
                    ),
                    if (_vm.taxSettings.enabled &&
                        (_vm.taxAdded > 0.005 || _vm.taxExempt)) ...[
                      const SizedBox(height: 4),
                      Text(
                        _vm.taxExempt
                            ? (sw
                                ? 'Msamaha wa kodi umewashwa'
                                : 'Tax exempt applied')
                            : '${sw ? 'Inajumuisha' : 'Includes'} ${_vm.taxSettings.taxLabel} ${formatMoney(_vm.taxAdded, currency)}',
                        style: SqText.rowSubtitle,
                      ),
                    ],
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        SqFilterChip(
                          label: _vm.selectedCustomer ??
                              (sw ? '+ Mteja' : '+ Add customer'),
                          selected: _vm.selectedCustomer != null,
                          onTap: _selectCustomer,
                        ),
                        if (canDiscount)
                          SqFilterChip(
                            label: _vm.appliedDiscount > 0
                                ? '− ${formatMoney(_vm.appliedDiscount, currency)}'
                                : (sw ? '+ Punguzo' : '+ Discount'),
                            selected: _vm.appliedDiscount > 0,
                            onTap: _openDiscount,
                          ),
                        if (_vm.taxSettings.enabled)
                          SqFilterChip(
                            label: sw ? 'Bila kodi' : 'Tax exempt',
                            selected: _vm.taxExempt,
                            onTap: () => setState(
                              () => _vm.setTaxExempt(!_vm.taxExempt),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),

              // Signature Square quick-tender card (ref: 04_tender_cash_split.png)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 18),
                child: Container(
                  padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
                  decoration: BoxDecoration(
                    color: SqColors.surfaceSubtle,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: SqColors.border, width: 1),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SqPrimaryPillButton(
                        label: sw
                            ? 'Lipa taslimu kamili · ${formatMoney(_vm.grandTotal, currency)}'
                            : 'Pay exact cash · ${formatMoney(_vm.grandTotal, currency)}',
                        onPressed: () => _completeTender(
                          method: 'Cash',
                          cashTendered: _vm.grandTotal,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            SqIcons.cash,
                            size: 14,
                            color: SqColors.inkMuted,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            sw
                                ? 'Taslimu kamili · Bila chenji'
                                : 'Exact cash · Instant checkout',
                            style: SqText.caption.copyWith(
                              fontWeight: FontWeight.w500,
                              color: SqColors.inkMuted,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),

              Divider(height: 1, thickness: 1, color: SqColors.hairline),

              // Authentic flat Square monochrome tender rows (ref: 04_tender_cash_split.png)
              SqRow(
                minHeight: 58,
                title: sw ? 'Taslimu' : 'Cash',
                showChevron: true,
                onTap: () {
                  _vm.setPaymentMethod('Cash');
                  _vm.setCashReceived(_vm.grandTotal);
                  _customCashCtrl.clear();
                  setState(() => _stage = _TenderStage.cash);
                },
              ),
              SqRow(
                minHeight: 58,
                title: sw ? 'Malipo ya Simu' : 'Mobile Money',
                showChevron: true,
                onTap: () => _completeTender(method: 'Mobile Money'),
              ),
              SqRow(
                minHeight: 58,
                title: sw ? 'Kadi' : 'Card',
                showChevron: true,
                onTap: () => _completeTender(method: 'Card'),
              ),
              SqRow(
                minHeight: 58,
                title: sw ? 'Mkopo wa mteja' : 'Customer Credit',
                showDivider: false,
                showChevron: true,
                onTap: _recordCreditSale,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildCashTender(bool sw, String? currency) {
    final quick = _quickCashAmounts(_vm.grandTotal);
    final currentCash = _vm.cashReceived ?? _vm.grandTotal;
    final change =
        (currentCash - _vm.grandTotal).clamp(0.0, double.infinity).toDouble();

    return Column(
      children: [
        SqModalHeader(
          title: sw ? 'Taslimu' : 'Cash',
          useBack: true,
          onClose: () => setState(() => _stage = _TenderStage.selectType),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
            children: [
              Text(
                (sw ? 'JUMLA YA KULIPA' : 'AMOUNT DUE'),
                style: SqText.sectionLabel,
              ),
              const SizedBox(height: 6),
              Text(
                formatMoney(_vm.grandTotal, currency),
                style: SqText.displayAmount,
              ),
              const SizedBox(height: 22),
              Text(
                (sw ? 'CHAGUA FEDHA ILIYOPOKEWA' : 'QUICK CASH TENDER'),
                style: SqText.sectionLabel,
              ),
              const SizedBox(height: 10),
              GridView.count(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisCount: 2,
                mainAxisSpacing: 10,
                crossAxisSpacing: 10,
                childAspectRatio: 3.0,
                children: [
                  for (final amt in quick)
                    SqPressScale(
                      scale: 0.96,
                      child: Material(
                        color: (currentCash - amt).abs() < 0.01 &&
                                _customCashCtrl.text.isEmpty
                            ? SqColors.primary
                            : SqColors.pillFill,
                        shape: const StadiumBorder(),
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          onTap: () {
                            HapticFeedback.selectionClick();
                            _customCashCtrl.clear();
                            setState(() => _vm.setCashReceived(amt));
                          },
                          child: Center(
                            child: Text(
                              formatMoney(amt, currency),
                              style: SqText.button.copyWith(
                                fontSize: 14.5,
                                color: (currentCash - amt).abs() < 0.01 &&
                                        _customCashCtrl.text.isEmpty
                                    ? SqColors.onPrimary
                                    : SqColors.ink,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 20),
              Text(
                (sw ? 'KIASI KINGINE' : 'CUSTOM CASH AMOUNT'),
                style: SqText.sectionLabel,
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _customCashCtrl,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                style: SqText.rowAmount.copyWith(fontSize: 16),
                decoration: InputDecoration(
                  hintText: formatMoney(_vm.grandTotal, currency),
                ),
                onChanged: (raw) {
                  final parsed =
                      double.tryParse(raw.trim().replaceAll(',', ''));
                  setState(() => _vm.setCashReceived(parsed ?? _vm.grandTotal));
                },
              ),
              if (change > 0.005) ...[
                const SizedBox(height: 16),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
                  decoration: BoxDecoration(
                    color: SqColors.positiveBg,
                    borderRadius: BorderRadius.circular(SqRadius.md),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        sw ? 'Chenji' : 'Change due',
                        style: SqText.rowTitle.copyWith(
                          color: SqColors.positiveFg,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        formatMoney(change, currency),
                        style: SqText.rowAmount.copyWith(
                          color: SqColors.positiveFg,
                          fontSize: 16,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
        Container(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
          decoration: BoxDecoration(
            color: SqColors.canvas,
            border: Border(top: BorderSide(color: SqColors.divider)),
          ),
          child: SafeArea(
            top: false,
            child: SqPrimaryPillButton(
              label: sw
                  ? 'Kamilisha · ${formatMoney(currentCash, currency)}'
                  : 'Tender ${formatMoney(currentCash, currency)}',
              onPressed: currentCash + 0.001 >= _vm.grandTotal
                  ? () => _completeTender(
                        method: 'Cash',
                        cashTendered: currentCash,
                      )
                  : null,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSplitTender(bool sw, String? currency) {
    final remaining = _vm.remainingDue;
    return Column(
      children: [
        SqModalHeader(
          title: sw ? 'Gawanya malipo' : 'Split payment',
          useBack: true,
          onClose: () => setState(() => _stage = _TenderStage.selectType),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
            children: [
              Text(
                (sw ? 'SALIO LILILOBAKI' : 'REMAINING BALANCE'),
                style: SqText.sectionLabel,
              ),
              const SizedBox(height: 6),
              Text(
                formatMoney(remaining, currency),
                style: SqText.displayAmount,
              ),
              if (remaining > 0.01) ...[
                const SizedBox(height: 14),
                Text(
                  sw ? 'GAWANYA SAWA' : 'QUICK EQUAL SPLIT',
                  style: SqText.sectionLabel,
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final ways in const [2, 3, 4])
                      SqFilterChip(
                        label: '÷$ways (${formatMoney(remaining / ways, currency)})',
                        selected: false,
                        onTap: () {
                          final share =
                              ((remaining / ways) * 100).round() / 100;
                          setState(() {
                            _splitAmountCtrl.text = share.toStringAsFixed(0);
                          });
                        },
                      ),
                  ],
                ),
              ],
              const SizedBox(height: 16),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final m in const [
                    'Cash',
                    'Mobile Money',
                    'Card',
                    'Credit',
                  ])
                    SqFilterChip(
                      label: switch (m) {
                        'Cash' => sw ? 'Taslimu' : 'Cash',
                        'Mobile Money' => sw ? 'Simu' : 'Mobile Money',
                        'Card' => sw ? 'Kadi' : 'Card',
                        _ => sw ? 'Mkopo' : 'Credit',
                      },
                      selected: _splitMethod == m,
                      onTap: () => setState(() => _splitMethod = m),
                    ),
                ],
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _splitAmountCtrl,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      style: SqText.rowAmount,
                      decoration: InputDecoration(
                        hintText: remaining.toStringAsFixed(0),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  SqSecondaryPillButton(
                    height: 46,
                    label: sw ? 'Ongeza' : 'Add',
                    onPressed: remaining <= 0
                        ? null
                        : () async {
                            final amt = double.tryParse(_splitAmountCtrl.text
                                    .trim()
                                    .replaceAll(',', '')) ??
                                0;
                            if (amt <= 0) return;
                            if (_splitMethod == 'Credit' &&
                                _vm.selectedCustomer == null) {
                              await _selectCustomer();
                              if (_vm.selectedCustomer == null || !mounted) {
                                return;
                              }
                            }
                            final clamped =
                                amt > remaining ? remaining : amt;
                            setState(() {
                              _vm.addSplitPayment(
                                SplitPaymentEntry(
                                  method: _splitMethod,
                                  amount: clamped,
                                ),
                              );
                              _splitAmountCtrl.text =
                                  _vm.remainingDue.toStringAsFixed(0);
                            });
                          },
                  ),
                ],
              ),
              if (_vm.splitPayments.isNotEmpty) ...[
                const SizedBox(height: 20),
                Text(
                  (sw ? 'MALIPO YALIYOONGEZWA' : 'ADDED PAYMENTS'),
                  style: SqText.sectionLabel,
                ),
                const SizedBox(height: 8),
                for (var i = 0; i < _vm.splitPayments.length; i++)
                  SqRow(
                    title: _vm.splitPayments[i].method,
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          formatMoney(_vm.splitPayments[i].amount, currency),
                          style: SqText.rowAmount,
                        ),
                        const SizedBox(width: 8),
                        SqCircleButton(
                          size: 30,
                          iconSize: 15,
                          icon: SqIcons.close,
                          onTap: () => setState(() {
                            _vm.removeSplitPaymentAt(i);
                            _splitAmountCtrl.text =
                                _vm.remainingDue.toStringAsFixed(0);
                          }),
                        ),
                      ],
                    ),
                  ),
              ],
            ],
          ),
        ),
        Container(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
          decoration: BoxDecoration(
            color: SqColors.canvas,
            border: Border(top: BorderSide(color: SqColors.divider)),
          ),
          child: SafeArea(
            top: false,
            child: SqPrimaryPillButton(
              label: sw ? 'Kamilisha malipo' : 'Complete split payment',
              onPressed: (remaining * 100).round() == 0 && _vm.splitPayments.isNotEmpty
                  ? () {
                      final summary = _vm.splitPayments
                          .map((p) =>
                              '${p.method} (${p.amount.toStringAsFixed(2)})')
                          .join(' + ');
                      final cashChunk = _vm.splitPayments
                          .where((p) => p.method.toLowerCase() == 'cash')
                          .fold<double>(0, (s, p) => s + p.amount);
                      _completeTender(
                        method: 'Split: $summary',
                        cashTendered: cashChunk,
                      );
                    }
                  : null,
            ),
          ),
        ),
      ],
    );
  }
}
