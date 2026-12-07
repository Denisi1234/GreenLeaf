import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../service/pos_local_store.dart';
import '../../ui/models/product_item.dart';
import '../../utils/currency_formatter.dart';
import '../../utils/quantity_formatter.dart';
import '../core/square_core.dart';

/// Brand-new 100% Square POS Mobile Fractional Measurement Sale sheet
/// (sell by weight/volume/length or by target currency amount).
class SquareMeasurementSheet extends StatefulWidget {
  const SquareMeasurementSheet({
    super.key,
    required this.product,
    required this.availableStock,
    this.initialQuantity,
    this.initialCustomPrice,
  });

  final ProductItem product;
  final double availableStock;
  final double? initialQuantity;
  final double? initialCustomPrice;

  static Future<({double quantity, double? customPrice})?> show(
    BuildContext context, {
    required ProductItem product,
    required double availableStock,
    double? initialQuantity,
    double? initialCustomPrice,
  }) {
    return showModalBottomSheet<({double quantity, double? customPrice})>(
      context: context,
      isScrollControlled: true,
      backgroundColor: SqColors.surface,
      builder: (_) => SquareMeasurementSheet(
        product: product,
        availableStock: availableStock,
        initialQuantity: initialQuantity,
        initialCustomPrice: initialCustomPrice,
      ),
    );
  }

  @override
  State<SquareMeasurementSheet> createState() => _SquareMeasurementSheetState();
}

class _SquareMeasurementSheetState extends State<SquareMeasurementSheet> {
  static const List<double> _amountPresets = [500, 1000, 2000, 5000, 10000];

  late final TextEditingController _qtyCtrl;
  late final TextEditingController _amountCtrl;
  bool _byAmount = false;

  @override
  void initState() {
    super.initState();
    final defaultQty = widget.initialQuantity ??
        stepForUnit(widget.product.unit, true)
            .clamp(0.001, widget.availableStock);
    final initQty = roundQuantity(defaultQty);
    _qtyCtrl = TextEditingController(
      text: initQty > 0 ? formatQuantity(initQty) : '',
    );
    final initTotal =
        initQty * (widget.initialCustomPrice ?? widget.product.priceValue);
    _amountCtrl = TextEditingController(
      text: initTotal > 0 ? initTotal.round().toString() : '',
    );
  }

  @override
  void dispose() {
    _qtyCtrl.dispose();
    _amountCtrl.dispose();
    super.dispose();
  }

  double get _qty {
    if (_byAmount) {
      final amt =
          double.tryParse(_amountCtrl.text.trim().replaceAll(',', '')) ?? 0;
      if (widget.product.priceValue <= 0 || amt <= 0) return 0;
      return roundQuantity(amt / widget.product.priceValue);
    }
    return roundQuantity(
      double.tryParse(_qtyCtrl.text.trim().replaceAll(',', '')) ?? 0,
    );
  }

  double get _lineTotal {
    if (_byAmount) {
      return double.tryParse(_amountCtrl.text.trim().replaceAll(',', '')) ?? 0;
    }
    return _qty * widget.product.priceValue;
  }

  double? get _customUnitPrice {
    if (!_byAmount || _qty <= 0) return null;
    final amt = _lineTotal;
    if (amt <= 0) return null;
    final std = _qty * widget.product.priceValue;
    if ((std - amt).abs() < 0.5) return null;
    return amt / _qty;
  }

  void _confirm() {
    final qty = _qty;
    if (qty <= 0 || qty > widget.availableStock + 0.0001) return;
    Navigator.of(context).pop((quantity: qty, customPrice: _customUnitPrice));
  }

  @override
  Widget build(BuildContext context) {
    SqThemeScope.watch(context);
    final store = context.watch<PosLocalStore>();
    final sw = store.languageCode == 'sw';
    final currency = store.profile.currency;
    final unit = widget.product.unit;
    final qty = _qty;
    final exceeds = qty > widget.availableStock + 0.0001;
    final canConfirm = qty > 0 && !exceeds;

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SqModalHeader(
                title: widget.product.name,
                subtitle:
                    '${formatMoney(widget.product.priceValue, currency)} / $unit · ${sw ? 'Zilizopo' : 'In stock'}: ${formatStockWithUnit(widget.availableStock, unit)}',
              ),
              Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SqSegmentedControl<bool>(
                      value: _byAmount,
                      options: [
                        (
                          value: false,
                          label: sw ? 'Kwa kipimo ($unit)' : 'Quantity ($unit)',
                        ),
                        (
                          value: true,
                          label: sw ? 'Kwa pesa ($currency)' : 'Amount ($currency)',
                        ),
                      ],
                      onChanged: (v) => setState(() => _byAmount = v),
                    ),
                    const SizedBox(height: 14),
                    if (!_byAmount) ...[
                      TextField(
                        controller: _qtyCtrl,
                        autofocus: true,
                        keyboardType: const TextInputType.numberWithOptions(
                            decimal: true),
                        style: SqText.pageTitle,
                        onChanged: (_) => setState(() {}),
                        decoration: InputDecoration(
                          labelText: sw ? 'Kipimo ($unit)' : 'Quantity ($unit)',
                          suffixText: unit,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [0.25, 0.5, 1.0, 2.0, 5.0]
                            .where((q) => q <= widget.availableStock + 0.0001)
                            .map(
                              (q) => SqFilterChip(
                                label: '${formatQuantity(q)} $unit',
                                selected: (_qty - q).abs() < 0.001,
                                onTap: () {
                                  _qtyCtrl.text = formatQuantity(q);
                                  setState(() {});
                                },
                              ),
                            )
                            .toList(),
                      ),
                    ] else ...[
                      TextField(
                        controller: _amountCtrl,
                        autofocus: true,
                        keyboardType: const TextInputType.numberWithOptions(
                            decimal: true),
                        style: SqText.pageTitle,
                        onChanged: (_) => setState(() {}),
                        decoration: InputDecoration(
                          labelText:
                              sw ? 'Kiasi cha pesa ($currency)' : 'Amount ($currency)',
                          prefixText: '$currency ',
                        ),
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: _amountPresets
                            .map(
                              (amt) => SqFilterChip(
                                label: formatCurrency(amt),
                                selected: (_lineTotal - amt).abs() < 0.5,
                                onTap: () {
                                  _amountCtrl.text = amt.toStringAsFixed(0);
                                  setState(() {});
                                },
                              ),
                            )
                            .toList(),
                      ),
                    ],
                    const SizedBox(height: 16),
                    Divider(height: 1, thickness: 1, color: SqColors.hairline),
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      child: Row(
                        children: [
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${formatQuantity(qty)} $unit',
                                style: SqText.rowTitle,
                              ),
                              if (exceeds)
                                Text(
                                  sw
                                      ? 'Inazidi stoo iliyopo'
                                      : 'Exceeds available stock',
                                  style: SqText.caption
                                      .copyWith(color: SqColors.negativeFg),
                                ),
                            ],
                          ),
                          const Spacer(),
                          Text(
                            formatMoney(_lineTotal, currency),
                            style: SqText.pageTitle,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    SqPrimaryPillButton(
                      label: sw ? 'Ongeza kwenye mauzo' : 'Add to sale',
                      onPressed: canConfirm ? _confirm : null,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
