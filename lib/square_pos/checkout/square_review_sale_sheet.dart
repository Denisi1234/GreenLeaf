import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../service/pos_local_store.dart';
import '../../ui/models/product_item.dart';
import '../../ui/widgets/app_image.dart';
import '../../utils/currency_formatter.dart';
import '../../utils/quantity_formatter.dart';
import '../core/square_core.dart';
import '../customers/square_customers_screen.dart';
import '../payment/square_payment_sheets.dart';
import 'square_saved_baskets_sheet.dart';

/// Exact 2025–2026 Square POS Mobile "Current sale / Review sale" full-screen sheet:
/// - SqModalHeader: `×` | `Current sale (N)` | `•••` (Save basket, Clear sale)
/// - Add customer & Apply discount rows matching Square POS Mobile cart (`03_review_sale_cart.png`)
/// - Edge-to-edge hairline line items with inline `-` / `+` quantity steppers & tap-to-edit
/// - Clean tabular Subtotal / Discount / Total summary
/// - Pinned dual pill bar: [Save basket] (#EFEFEF) + [Charge TSh XX,XXX] (#000000)
class SquareReviewSaleSheet extends StatelessWidget {
  const SquareReviewSaleSheet({
    super.key,
    required this.onCharge,
    this.embedded = false,
    this.pendingAmount = 0,
    this.selectedCustomer,
    this.discountAmount = 0,
    this.discountLabel,
    this.taxExempt = false,
    this.onCustomerChanged,
    this.onDiscountChanged,
    this.onTaxExemptChanged,
  });

  final VoidCallback onCharge;
  final bool embedded;
  final double pendingAmount;
  final String? selectedCustomer;
  final double discountAmount;
  final String? discountLabel;
  final bool taxExempt;
  final ValueChanged<String?>? onCustomerChanged;
  final void Function(double amount, String? label)? onDiscountChanged;
  final ValueChanged<bool>? onTaxExemptChanged;

  static Future<void> show(
    BuildContext context, {
    required VoidCallback onCharge,
    String? selectedCustomer,
    double discountAmount = 0,
    String? discountLabel,
    bool taxExempt = false,
    ValueChanged<String?>? onCustomerChanged,
    void Function(double amount, String? label)? onDiscountChanged,
    ValueChanged<bool>? onTaxExemptChanged,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: SqColors.surface,
      builder: (sheetCtx) => SizedBox(
        height: MediaQuery.sizeOf(sheetCtx).height * 0.90,
        child: _ReviewSaleModalWrapper(
          onCharge: onCharge,
          initialCustomer: selectedCustomer,
          initialDiscountAmount: discountAmount,
          initialDiscountLabel: discountLabel,
          initialTaxExempt: taxExempt,
          onCustomerChanged: onCustomerChanged,
          onDiscountChanged: onDiscountChanged,
          onTaxExemptChanged: onTaxExemptChanged,
        ),
      ),
    );
  }

  String _productKey(ProductItem p) => p.code?.isNotEmpty == true
      ? p.code!
      : '${p.name}|${p.size}|${p.price}|${p.type.name}';

  @override
  Widget build(BuildContext context) {
    SqThemeScope.watch(context);
    final store = context.watch<PosLocalStore>();
    final sw = store.languageCode == 'sw';
    final currency = store.profile.currency;

    final grouped = <String, OrderLineItem>{};
    for (final item in store.cartItems) {
      final key =
          '${_productKey(item)}|${item.customPrice?.toStringAsFixed(4) ?? ''}';
      if (grouped.containsKey(key)) {
        grouped[key]!.quantity = roundQuantity(
          grouped[key]!.quantity + item.quantity,
        );
      } else {
        grouped[key] = OrderLineItem(
          product: item,
          quantity: item.quantity,
          customPrice: item.customPrice,
        );
      }
    }
    final lines = grouped.values.toList();

    final title = sw
        ? 'Mauzo ya sasa (${store.cartCount})'
        : 'Current sale (${store.cartCount})';
    final actions = PopupMenuButton<String>(
      padding: EdgeInsets.zero,
      icon: Container(
        width: 38,
        height: 38,
        decoration: BoxDecoration(
          color: SqColors.controlFill,
          shape: BoxShape.circle,
        ),
        child: Icon(SqIcons.overflow, size: 18, color: SqColors.ink),
      ),
      onSelected: (val) async {
        if (val == 'save') {
          final held = await SquareSaveTicketSheet.show(
            context,
            initialCustomerName: selectedCustomer,
          );
          if (held != null && context.mounted) {
            onCustomerChanged?.call(null);
            onDiscountChanged?.call(0, null);
            onTaxExemptChanged?.call(false);
            if (!embedded) Navigator.of(context).pop();
            final label = held.customerName?.trim().isNotEmpty == true
                ? held.customerName!.trim()
                : held.id;
            showSqToast(
              context,
              sw ? 'Tiketi imehifadhiwa ($label)' : 'Saved ticket ($label)',
            );
          }
        } else if (val == 'clear') {
          await store.clearCart();
          onCustomerChanged?.call(null);
          onDiscountChanged?.call(0, null);
          onTaxExemptChanged?.call(false);
          if (context.mounted && !embedded) Navigator.of(context).pop();
        }
      },
      itemBuilder: (_) => [
        if (lines.isNotEmpty)
          PopupMenuItem(
            value: 'clear',
            child: Text(
              sw ? 'Futa mauzo' : 'Clear items',
              style: TextStyle(color: SqColors.negativeFg),
            ),
          ),
      ],
    );

    final canDiscount = store.hasPermission('Discounts');
    final grossSubtotal = store.cartTotal + pendingAmount;
    final effectiveDiscount = canDiscount
        ? discountAmount.clamp(0.0, grossSubtotal).toDouble()
        : 0.0;
    final netAfterDiscount = (grossSubtotal - effectiveDiscount)
        .clamp(0.0, double.infinity)
        .toDouble();
    final exemptCodes = <String>{
      for (final inv in store.inventory)
        if (inv.categoryData['taxExempt'] == true) inv.code,
    };
    final taxableSub = lines.fold<double>(0.0, (sum, l) {
          final code = l.product.code ?? '';
          if (code.isNotEmpty && exemptCodes.contains(code)) return sum;
          return sum + l.totalPrice;
        }) +
        pendingAmount;
    final taxableNet = (taxExempt || grossSubtotal <= 0)
        ? 0.0
        : netAfterDiscount * (taxableSub / grossSubtotal);
    final taxAdded =
        taxExempt ? 0.0 : store.taxSettings.taxFromNet(taxableNet);
    final netDue = ((netAfterDiscount + taxAdded) * 100).round() / 100;
    final hasCustomer = selectedCustomer?.trim().isNotEmpty == true;

    return SafeArea(
      top: false,
      child: Column(
        children: [
          if (embedded)
            SqTopBar(title: title, actions: [if (lines.isNotEmpty) actions])
          else
            SqModalHeader(title: title, trailing: actions),
          Expanded(
            child: lines.isEmpty && pendingAmount <= 0
                ? Center(
                    child: Text(
                      sw ? 'Kapu liko tupu' : 'Your cart is empty',
                      style: SqText.rowSubtitle.copyWith(fontSize: 15),
                    ),
                  )
                : ListView(
                    padding: const EdgeInsets.only(bottom: 16),
                    children: [
                      // Authentic Square Customer card at top of Current Sale (ref: 03_review_sale_cart.png)
                      if (onCustomerChanged != null)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                          child: Material(
                            color: SqColors.controlFill,
                            borderRadius: BorderRadius.circular(SqRadius.md),
                            clipBehavior: Clip.antiAlias,
                            child: InkWell(
                              onTap: () async {
                                final picked =
                                    await Navigator.of(context).push<String>(
                                  MaterialPageRoute<String>(
                                    builder: (_) => const SquareCustomersScreen(
                                      isSelectionMode: true,
                                    ),
                                  ),
                                );
                                if (picked != null &&
                                    picked.trim().isNotEmpty) {
                                  onCustomerChanged!(picked.trim());
                                }
                              },
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 10,
                                ),
                                child: Row(
                                  children: [
                                    if (hasCustomer)
                                      SqAvatar(
                                        name: selectedCustomer!,
                                        size: 36,
                                      )
                                    else
                                      Container(
                                        width: 36,
                                        height: 36,
                                        decoration: BoxDecoration(
                                          color: SqColors.canvas,
                                          shape: BoxShape.circle,
                                        ),
                                        alignment: Alignment.center,
                                        child: Icon(
                                          SqIcons.credit,
                                          size: 18,
                                          color: SqColors.accentBlue,
                                        ),
                                      ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Text(
                                        hasCustomer
                                            ? selectedCustomer!
                                            : (sw
                                                ? 'Ongeza mteja'
                                                : 'Add a customer'),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: SqText.rowTitle.copyWith(
                                          fontWeight: FontWeight.w600,
                                          color: hasCustomer
                                              ? SqColors.ink
                                              : SqColors.accentBlue,
                                        ),
                                      ),
                                    ),
                                    if (hasCustomer)
                                      IconButton(
                                        padding: EdgeInsets.zero,
                                        constraints: const BoxConstraints(
                                          minWidth: 32,
                                          minHeight: 32,
                                        ),
                                        onPressed: () =>
                                            onCustomerChanged!(null),
                                        icon: Icon(
                                          SqIcons.close,
                                          size: 17,
                                          color: SqColors.inkMuted,
                                        ),
                                      )
                                    else
                                      Icon(
                                        SqIcons.chevronRight,
                                        size: 18,
                                        color: SqColors.chevron,
                                      ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      for (final line in lines)
                        _CartItemStepperRow(
                          line: line,
                          currency: currency,
                          onTapRow: () => _openLineEditor(context, line),
                          onAdjustQty: (delta) {
                            final unit = line.product.unit.trim().isEmpty
                                ? 'Pcs'
                                : line.product.unit.trim();
                            final step =
                                stepForUnit(unit, line.product.allowFractional);
                            final next = roundQuantity(
                              line.quantity + (delta * step),
                            );
                            if (next <= 0) {
                              store.setCartItemQuantity(
                                line.product,
                                0,
                                matchCustomPrice: line.customPrice,
                              );
                              return;
                            }
                            final maxAvailable = roundQuantity(
                              (store.availableStockForProduct(line.product) -
                                      (store.cartQuantityForProduct(
                                            line.product,
                                          ) -
                                          line.quantity))
                                  .clamp(0.0, 1e12)
                                  .toDouble(),
                            );
                            final isCustom =
                                line.product.code?.startsWith('CUSTOM-') ==
                                        true ||
                                    line.product.isAmountOnly ||
                                    !line.product.trackStock ||
                                    maxAvailable <= 0;
                            if (!isCustom && next > maxAvailable + 0.0001) {
                              showSqToast(
                                context,
                                sw
                                    ? 'Imefika kiwango cha stoo'
                                    : 'Maximum stock reached',
                                isError: true,
                              );
                              return;
                            }
                            HapticFeedback.selectionClick();
                            store.setCartItemQuantity(
                              line.product,
                              next,
                              customPrice: line.customPrice,
                              matchCustomPrice: line.customPrice,
                            );
                          },
                        ),
                      if (pendingAmount > 0)
                        SqRow(
                          leading: const Icon(Icons.dialpad_outlined),
                          title: sw
                              ? 'Kiasi kwenye kikokotoo'
                              : 'Keypad amount',
                          trailing: Text(
                            formatMoney(pendingAmount, currency),
                            style: SqText.rowAmount,
                          ),
                        ),
                      if (onDiscountChanged != null && canDiscount)
                        SqRow(
                          minHeight: 50,
                          leading: Icon(
                            SqIcons.discount,
                            size: 18,
                            color: SqColors.ink,
                          ),
                          title: effectiveDiscount > 0
                              ? (discountLabel?.trim().isNotEmpty == true
                                  ? discountLabel!.trim()
                                  : (sw ? 'Punguzo' : 'Discount'))
                              : (sw ? 'Weka punguzo' : 'Apply discount'),
                          titleColor: effectiveDiscount > 0
                              ? SqColors.ink
                              : SqColors.accentBlue,
                          trailingText: effectiveDiscount > 0
                              ? '−${formatMoney(effectiveDiscount, currency)}'
                              : null,
                          showChevron: effectiveDiscount <= 0,
                          onTap: () async {
                            final res = await SquareDiscountSheet.show(
                              context,
                              subtotal: grossSubtotal,
                              currentAmount: effectiveDiscount,
                            );
                            if (res != null) {
                              onDiscountChanged!(
                                (res['amount'] as num).toDouble(),
                                res['label'] as String?,
                              );
                            }
                          },
                        ),
                      if (onTaxExemptChanged != null &&
                          store.taxSettings.enabled)
                        SqSwitchRow(
                          title: sw ? 'Msamaha wa kodi' : 'Tax exempt sale',
                          subtitle: taxExempt
                              ? (sw
                                  ? 'Kodi imeondolewa kwa mauzo haya'
                                  : 'Tax waived for this sale')
                              : '${store.taxSettings.taxLabel} ${store.taxSettings.ratePercent.toStringAsFixed(1)}%',
                          value: taxExempt,
                          onChanged: onTaxExemptChanged!,
                        ),
                    ],
                  ),
          ),
          if (lines.isNotEmpty || pendingAmount > 0) ...[
            Divider(height: 1, thickness: 1, color: SqColors.divider),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (effectiveDiscount > 0 || taxAdded > 0.005) ...[
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          sw ? 'Jumla ndogo' : 'Subtotal',
                          style: SqText.rowSubtitle,
                        ),
                        Text(
                          formatMoney(grossSubtotal, currency),
                          style: SqText.rowSubtitle,
                        ),
                      ],
                    ),
                    if (effectiveDiscount > 0) ...[
                      const SizedBox(height: 4),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            sw ? 'Punguzo' : 'Discount',
                            style: SqText.rowSubtitle,
                          ),
                          Text(
                            '−${formatMoney(effectiveDiscount, currency)}',
                            style: SqText.rowSubtitle.copyWith(
                              color: SqColors.ink,
                            ),
                          ),
                        ],
                      ),
                    ],
                    if (taxAdded > 0.005) ...[
                      const SizedBox(height: 4),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            '${store.taxSettings.taxLabel} (${store.taxSettings.ratePercent.toStringAsFixed(0)}%)',
                            style: SqText.rowSubtitle,
                          ),
                          Text(
                            formatMoney(taxAdded, currency),
                            style: SqText.rowSubtitle,
                          ),
                        ],
                      ),
                    ],
                    const SizedBox(height: 6),
                  ],
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(sw ? 'Jumla' : 'Total', style: SqText.modalTitle),
                      Text(
                        formatMoney(netDue, currency),
                        style: SqText.kpiValue.copyWith(fontSize: 18),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            if (!embedded)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
                child: Row(
                  children: [
                    SqSecondaryPillButton(
                      label: sw ? 'Hifadhi' : 'Save basket',
                      onPressed: () async {
                        final held = await SquareSaveTicketSheet.show(
                          context,
                          initialCustomerName: selectedCustomer,
                        );
                        if (held != null && context.mounted) {
                          onCustomerChanged?.call(null);
                          onDiscountChanged?.call(0, null);
                          onTaxExemptChanged?.call(false);
                          Navigator.of(context).pop();
                          final label =
                              held.customerName?.trim().isNotEmpty == true
                                  ? held.customerName!.trim()
                                  : held.id;
                          showSqToast(
                            context,
                            sw
                                ? 'Tiketi imehifadhiwa ($label)'
                                : 'Saved ticket ($label)',
                          );
                        }
                      },
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: SqPrimaryPillButton(
                        label:
                            '${sw ? 'Lipa' : 'Charge'} ${formatMoney(netDue, currency)}',
                        onPressed: () {
                          Navigator.of(context).pop();
                          onCharge();
                        },
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ],
      ),
    );
  }

  Future<void> _openLineEditor(BuildContext context, OrderLineItem line) async {
    final store = context.read<PosLocalStore>();
    final sw = store.languageCode == 'sw';
    final canDiscount = store.hasPermission('Discounts');
    final unit = line.product.unit.trim().isEmpty
        ? 'Pcs'
        : line.product.unit.trim();
    final step = stepForUnit(unit, line.product.allowFractional);
    final maxAvailable = roundQuantity(
      (store.availableStockForProduct(line.product) -
              (store.cartQuantityForProduct(line.product) - line.quantity))
          .clamp(0.0, 1e12)
          .toDouble(),
    );
    final isCustomItem =
        line.product.code?.startsWith('CUSTOM-') == true ||
            line.product.isAmountOnly ||
            !line.product.trackStock ||
            maxAvailable <= 0;
    final hasPack =
        line.product.packSize != null && line.product.packSize! > 1;
    final packSize = line.product.packSize ?? 1;
    final packLabel = line.product.packName?.trim().isNotEmpty == true
        ? line.product.packName!.trim()
        : (sw ? 'Pakiti' : 'Pack');

    double qty = line.quantity;
    double lineDiscPct = 0;
    final baseUnitPrice = line.product.priceValue > 0
        ? line.product.priceValue
        : line.unitPrice;
    final qtyCtrl = TextEditingController(text: formatQuantity(qty));
    final priceCtrl = TextEditingController(
      text: line.unitPrice.toStringAsFixed(0),
    );

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: SqColors.surface,
      builder: (sheetCtx) => SqSheetScope(
        disposables: [qtyCtrl, priceCtrl],
        builder: (sheetCtx) => StatefulBuilder(
        builder: (sheetCtx, setSheet) {
          final bottomInset = MediaQuery.viewInsetsOf(sheetCtx).bottom;
          final parsedPrice =
              double.tryParse(priceCtrl.text.trim().replaceAll(',', '')) ??
                  line.unitPrice;
          final canIncrement =
              isCustomItem ||
                  roundQuantity(qty + step) <= maxAvailable + 0.0001;
          final canAddPack = hasPack &&
              (isCustomItem ||
                  roundQuantity(qty + packSize) <= maxAvailable + 0.0001);

          void setQty(double next) {
            final clamped = isCustomItem
                ? next.clamp(step, 999999.0).toDouble()
                : next.clamp(step, maxAvailable > 0 ? maxAvailable : next).toDouble();
            qty = roundQuantity(clamped);
            qtyCtrl.text = formatQuantity(qty);
          }

          return Padding(
            padding: EdgeInsets.only(bottom: bottomInset),
            child: ConstrainedBox(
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
                      title: line.product.name,
                      actionLabel: sw ? 'Hifadhi' : 'Save',
                      onAction: () {
                        final typedQty = double.tryParse(
                              qtyCtrl.text.trim().replaceAll(',', ''),
                            ) ??
                            qty;
                        final finalQty = roundQuantity(
                          isCustomItem
                              ? typedQty.clamp(step, 999999.0).toDouble()
                              : typedQty
                                  .clamp(
                                    step,
                                    maxAvailable > 0 ? maxAvailable : typedQty,
                                  )
                                  .toDouble(),
                        );
                        final newPrice = canDiscount
                            ? (parsedPrice > 0 ? parsedPrice : null)
                            : line.customPrice;
                        store.setCartItemQuantity(
                          line.product,
                          finalQty,
                          customPrice: newPrice,
                          matchCustomPrice: line.customPrice,
                        );
                        Navigator.of(sheetCtx).pop();
                      },
                    ),
                    Flexible(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.fromLTRB(16, 18, 16, 18),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              (sw ? 'IDADI' : 'QUANTITY'),
                              style: SqText.sectionLabel,
                            ),
                            const SizedBox(height: 12),
                            Row(
                              children: [
                                SqCircleButton(
                                  size: 46,
                                  iconSize: 20,
                                  icon: SqIcons.remove,
                                  onTap: qty > step
                                      ? () {
                                          HapticFeedback.selectionClick();
                                          setSheet(() => setQty(qty - step));
                                        }
                                      : null,
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: TextField(
                                    controller: qtyCtrl,
                                    textAlign: TextAlign.center,
                                    keyboardType:
                                        const TextInputType.numberWithOptions(
                                      decimal: true,
                                    ),
                                    style:
                                        SqText.kpiValue.copyWith(fontSize: 22),
                                    decoration: InputDecoration(
                                      suffixText: unit,
                                      contentPadding:
                                          const EdgeInsets.symmetric(
                                        horizontal: 12,
                                        vertical: 10,
                                      ),
                                    ),
                                    onChanged: (v) {
                                      final parsed = double.tryParse(
                                        v.trim().replaceAll(',', ''),
                                      );
                                      if (parsed != null && parsed > 0) {
                                        setSheet(
                                            () => qty = roundQuantity(parsed));
                                      }
                                    },
                                  ),
                                ),
                                const SizedBox(width: 12),
                                SqCircleButton(
                                  size: 46,
                                  iconSize: 20,
                                  icon: SqIcons.add,
                                  onTap: canIncrement
                                      ? () {
                                          HapticFeedback.selectionClick();
                                          setSheet(() => setQty(qty + step));
                                        }
                                      : null,
                                ),
                              ],
                            ),
                            if (hasPack) ...[
                              const SizedBox(height: 12),
                              SqOutlinedActionButton(
                                height: 40,
                                label:
                                    '+1 $packLabel (${formatQuantity(packSize)} $unit)',
                                onPressed: canAddPack
                                    ? () {
                                        HapticFeedback.selectionClick();
                                        setSheet(() => setQty(qty + packSize));
                                      }
                                    : null,
                              ),
                            ],
                            if (canDiscount) ...[
                              const SizedBox(height: 18),
                              Text(
                                (sw ? 'PUNGUZO LA BIDHAA' : 'LINE DISCOUNT'),
                                style: SqText.sectionLabel,
                              ),
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: [
                                  for (final pct in const [0, 5, 10, 15, 20])
                                    SqFilterChip(
                                      label: pct == 0
                                          ? (sw ? 'Hakuna' : 'None')
                                          : '$pct%',
                                      selected: lineDiscPct == pct.toDouble(),
                                      onTap: () {
                                        setSheet(() {
                                          lineDiscPct = pct.toDouble();
                                          final discounted = baseUnitPrice *
                                              (1 - (lineDiscPct / 100.0));
                                          priceCtrl.text =
                                              discounted.toStringAsFixed(0);
                                        });
                                      },
                                    ),
                                ],
                              ),
                              const SizedBox(height: 18),
                              Text(
                                (sw ? 'BEI KWA KIPIMO' : 'UNIT PRICE'),
                                style: SqText.sectionLabel,
                              ),
                              const SizedBox(height: 8),
                              TextField(
                                controller: priceCtrl,
                                keyboardType:
                                    const TextInputType.numberWithOptions(
                                  decimal: true,
                                ),
                                style: SqText.rowAmount.copyWith(fontSize: 16),
                                decoration: InputDecoration(
                                  prefixText: '${store.profile.currency} ',
                                ),
                                onChanged: (_) =>
                                    setSheet(() => lineDiscPct = -1),
                              ),
                            ],
                            const SizedBox(height: 20),
                            SqSecondaryPillButton(
                              label: sw ? 'Ondoa bidhaa' : 'Remove item',
                              destructive: true,
                              onPressed: () {
                                store.setCartItemQuantity(
                                  line.product,
                                  0,
                                  matchCustomPrice: line.customPrice,
                                );
                                Navigator.of(sheetCtx).pop();
                              },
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
  }
}

class _ReviewSaleModalWrapper extends StatefulWidget {
  const _ReviewSaleModalWrapper({
    required this.onCharge,
    this.initialCustomer,
    this.initialDiscountAmount = 0,
    this.initialDiscountLabel,
    this.initialTaxExempt = false,
    this.onCustomerChanged,
    this.onDiscountChanged,
    this.onTaxExemptChanged,
  });

  final VoidCallback onCharge;
  final String? initialCustomer;
  final double initialDiscountAmount;
  final String? initialDiscountLabel;
  final bool initialTaxExempt;
  final ValueChanged<String?>? onCustomerChanged;
  final void Function(double amount, String? label)? onDiscountChanged;
  final ValueChanged<bool>? onTaxExemptChanged;

  @override
  State<_ReviewSaleModalWrapper> createState() =>
      _ReviewSaleModalWrapperState();
}

class _ReviewSaleModalWrapperState extends State<_ReviewSaleModalWrapper> {
  late String? _customer = widget.initialCustomer;
  late double _discount = widget.initialDiscountAmount;
  late String? _discountLabel = widget.initialDiscountLabel;
  late bool _taxExempt = widget.initialTaxExempt;

  @override
  Widget build(BuildContext context) {
    return SquareReviewSaleSheet(
      onCharge: widget.onCharge,
      selectedCustomer: _customer,
      discountAmount: _discount,
      discountLabel: _discountLabel,
      taxExempt: _taxExempt,
      onCustomerChanged: (c) {
        setState(() => _customer = c);
        widget.onCustomerChanged?.call(c);
      },
      onDiscountChanged: (amt, lbl) {
        setState(() {
          _discount = amt;
          _discountLabel = lbl;
        });
        widget.onDiscountChanged?.call(amt, lbl);
      },
      onTaxExemptChanged: (v) {
        setState(() => _taxExempt = v);
        widget.onTaxExemptChanged?.call(v);
      },
    );
  }
}

class _CartItemStepperRow extends StatelessWidget {
  const _CartItemStepperRow({
    required this.line,
    required this.currency,
    required this.onTapRow,
    required this.onAdjustQty,
  });

  final OrderLineItem line;
  final String currency;
  final VoidCallback onTapRow;
  final ValueChanged<int> onAdjustQty;

  @override
  Widget build(BuildContext context) {
    final unit =
        line.product.unit.trim().isEmpty ? 'Pcs' : line.product.unit.trim();
    final qtyText = line.product.isAmountOnly
        ? formatQuantity(line.quantity)
        : formatQtyForReceipt(line.quantity, unit);
    final hasImg = line.product.imagePath?.trim().isNotEmpty == true;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: SqColors.hairline)),
      ),
      child: Row(
        children: [
          Expanded(
            child: InkWell(
              onTap: onTapRow,
              child: Row(
                children: [
                  if (hasImg)
                    ClipRRect(
                      borderRadius: BorderRadius.circular(SqRadius.sm),
                      child: Image(
                        image: appImageProvider(context, line.product.imagePath!),
                        width: 34,
                        height: 34,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => SqMonogram(
                          name: line.product.name,
                          size: 36,
                          colored: true,
                        ),
                      ),
                    )
                  else
                    SqMonogram(
                      name: line.product.name,
                      size: 36,
                      colored: true,
                    ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          line.product.name,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: SqText.rowTitle,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '$qtyText × ${formatMoney(line.unitPrice, currency)}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: SqText.rowSubtitle,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 8),
          SqCircleButton(
            size: 28,
            iconSize: 15,
            icon: SqIcons.remove,
            onTap: () => onAdjustQty(-1),
          ),
          const SizedBox(width: 6),
          SqCircleButton(
            size: 28,
            iconSize: 15,
            icon: SqIcons.add,
            onTap: () => onAdjustQty(1),
          ),
          const SizedBox(width: 10),
          Text(
            formatMoney(line.totalPrice, currency),
            style: SqText.rowAmount,
          ),
        ],
      ),
    );
  }
}
