import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../service/pos_local_store.dart';
import '../../utils/currency_formatter.dart';
import '../core/square_core.dart';

/// Brand-new 100% Square POS Mobile Sale Discount sheet.
/// Returns `{'amount': double, 'label': String?}` or null if cancelled.
class SquareDiscountSheet extends StatefulWidget {
  const SquareDiscountSheet({
    super.key,
    required this.subtotal,
    required this.currentAmount,
  });

  final double subtotal;
  final double currentAmount;

  static Future<Map<String, dynamic>?> show(
    BuildContext context, {
    required double subtotal,
    required double currentAmount,
  }) {
    return showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      isScrollControlled: true,
      backgroundColor: SqColors.surface,
      builder: (_) => SquareDiscountSheet(
        subtotal: subtotal,
        currentAmount: currentAmount,
      ),
    );
  }

  @override
  State<SquareDiscountSheet> createState() => _SquareDiscountSheetState();
}

class _SquareDiscountSheetState extends State<SquareDiscountSheet> {
  late final TextEditingController _ctrl;
  bool _isPercent = false;
  double _input = 0;

  @override
  void initState() {
    super.initState();
    _ctrl = TextEditingController(
      text: widget.currentAmount > 0
          ? widget.currentAmount.round().toString()
          : '',
    );
    _input = widget.currentAmount;
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  double get _discountAmount {
    final pct = _input.clamp(0.0, 100.0);
    return (_isPercent ? widget.subtotal * pct / 100 : _input)
        .clamp(0.0, widget.subtotal);
  }

  void _apply() {
    final amount = _discountAmount;
    final label = amount <= 0
        ? null
        : (_isPercent ? '${_input.clamp(0, 100).toStringAsFixed(0)}% off' : null);
    Navigator.of(context).pop<Map<String, dynamic>>({
      'amount': amount,
      'label': label,
    });
  }

  @override
  Widget build(BuildContext context) {
    SqThemeScope.watch(context);
    final store = context.watch<PosLocalStore>();
    final sw = store.languageCode == 'sw';
    final currency = store.profile.currency;
    final afterTotal = (widget.subtotal - _discountAmount).clamp(0.0, double.infinity);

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
                title: sw ? 'Punguzo la mauzo' : 'Add discount',
              ),
              Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SqSegmentedControl<bool>(
                      value: _isPercent,
                      options: [
                        (
                          value: false,
                          label: sw ? 'Kiasi ($currency)' : 'Amount ($currency)',
                        ),
                        (
                          value: true,
                          label: sw ? 'Asilimia (%)' : 'Percentage (%)',
                        ),
                      ],
                      onChanged: (v) => setState(() => _isPercent = v),
                    ),
                    const SizedBox(height: 14),
                    TextField(
                      controller: _ctrl,
                      autofocus: true,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      style: SqText.pageTitle,
                      onChanged: (v) {
                        final parsed =
                            double.tryParse(v.replaceAll(',', '').trim()) ?? 0;
                        setState(() => _input = parsed < 0 ? 0 : parsed);
                      },
                      decoration: InputDecoration(
                        labelText: _isPercent
                            ? (sw ? 'Asilimia ya punguzo' : 'Discount %')
                            : (sw ? 'Kiasi cha punguzo' : 'Discount amount'),
                        prefixText: _isPercent ? null : '$currency ',
                        suffixText: _isPercent ? '%' : null,
                      ),
                    ),
                    if (_isPercent) ...[
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [5, 10, 15, 20, 25]
                            .map(
                              (p) => SqFilterChip(
                                label: '$p%',
                                selected: _input == p.toDouble(),
                                onTap: () {
                                  _ctrl.text = '$p';
                                  setState(() => _input = p.toDouble());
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
                      child: Column(
                        children: [
                          Row(
                            children: [
                              Text(sw ? 'Punguzo' : 'Discount',
                                  style: SqText.rowSubtitle),
                              const Spacer(),
                              Text(
                                '−${formatMoney(_discountAmount, currency)}',
                                style: SqText.rowAmount,
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              Text(sw ? 'Jumla mpya' : 'New total',
                                  style: SqText.rowTitle),
                              const Spacer(),
                              Text(
                                formatMoney(afterTotal, currency),
                                style: SqText.rowAmount,
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        if (widget.currentAmount > 0) ...[
                          Expanded(
                            child: SqSecondaryPillButton(
                              label: sw ? 'Ondoa' : 'Remove',
                              destructive: true,
                              onPressed: () => Navigator.of(context)
                                  .pop<Map<String, dynamic>>(
                                      {'amount': 0.0, 'label': null}),
                            ),
                          ),
                          const SizedBox(width: 10),
                        ],
                        Expanded(
                          flex: 2,
                          child: SqPrimaryPillButton(
                            label: sw ? 'Weka punguzo' : 'Apply discount',
                            onPressed: _apply,
                          ),
                        ),
                      ],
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

/// Brand-new 100% Square POS Mobile Credit Sale Confirmation sheet.
class SquareCreditChargeSheet extends StatelessWidget {
  const SquareCreditChargeSheet({
    super.key,
    required this.customerName,
    required this.total,
    required this.currentBalance,
  });

  final String customerName;
  final double total;
  final double currentBalance;

  static Future<bool?> show(
    BuildContext context, {
    required String customerName,
    required double total,
    required double currentBalance,
  }) {
    return showModalBottomSheet<bool>(
      context: context,
      backgroundColor: SqColors.surface,
      builder: (_) => SquareCreditChargeSheet(
        customerName: customerName,
        total: total,
        currentBalance: currentBalance,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    SqThemeScope.watch(context);
    final store = context.watch<PosLocalStore>();
    final sw = store.languageCode == 'sw';
    final currency = store.profile.currency;
    final newBalance = currentBalance + total;

    return SafeArea(
      top: false,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SqModalHeader(
            title: sw ? 'Rekodi mauzo ya mkopo' : 'Charge to customer credit',
            subtitle: customerName,
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Column(
                  children: [
                    _CreditLine(
                      label: sw ? 'Jumla ya mauzo' : 'Sale total',
                      value: formatMoney(total, currency),
                    ),
                    const SizedBox(height: 8),
                    _CreditLine(
                      label: sw ? 'Deni la sasa' : 'Current balance',
                      value: formatMoney(currentBalance, currency),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      child: Divider(
                          height: 1, thickness: 1, color: SqColors.divider),
                    ),
                    _CreditLine(
                      label: sw ? 'Deni baada ya mauzo' : 'Balance after sale',
                      value: formatMoney(newBalance, currency),
                      bold: true,
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                SqPrimaryPillButton(
                  label: sw ? 'Thibitisha mkopo' : 'Confirm credit sale',
                  onPressed: () => Navigator.of(context).pop(true),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CreditLine extends StatelessWidget {
  const _CreditLine({
    required this.label,
    required this.value,
    this.bold = false,
  });

  final String label;
  final String value;
  final bool bold;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Text(label, style: bold ? SqText.rowTitle : SqText.rowSubtitle),
        const Spacer(),
        Text(
          value,
          style: bold
              ? SqText.rowAmount.copyWith(color: SqColors.negativeFg)
              : SqText.rowAmount,
        ),
      ],
    );
  }
}
