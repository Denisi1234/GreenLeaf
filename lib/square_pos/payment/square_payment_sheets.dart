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

/// Result from [SquareCreditChargeSheet]: optional upfront payment plus
/// remaining credit balance charged to the customer.
class SquareCreditChargeDecision {
  const SquareCreditChargeDecision({
    required this.paidNow,
    required this.paymentMethod,
  });

  final double paidNow;
  final String paymentMethod;
}

/// Brand-new 100% Square POS Mobile Credit Sale Confirmation sheet.
/// Supports full credit (0 paid upfront), half (50% paid now + 50% credit),
/// or any custom partial payment upfront with the remainder on credit.
class SquareCreditChargeSheet extends StatefulWidget {
  const SquareCreditChargeSheet({
    super.key,
    required this.customerName,
    required this.total,
    required this.currentBalance,
  });

  final String customerName;
  final double total;
  final double currentBalance;

  static Future<SquareCreditChargeDecision?> show(
    BuildContext context, {
    required String customerName,
    required double total,
    required double currentBalance,
  }) {
    return showModalBottomSheet<SquareCreditChargeDecision>(
      context: context,
      isScrollControlled: true,
      backgroundColor: SqColors.surface,
      builder: (_) => SquareCreditChargeSheet(
        customerName: customerName,
        total: total,
        currentBalance: currentBalance,
      ),
    );
  }

  @override
  State<SquareCreditChargeSheet> createState() =>
      _SquareCreditChargeSheetState();
}

class _SquareCreditChargeSheetState extends State<SquareCreditChargeSheet> {
  final TextEditingController _paidCtrl = TextEditingController();
  int _mode = 0; // 0 = full credit, 1 = half (50%), 2 = custom
  String _method = 'Cash';
  double _customPaid = 0;

  @override
  void dispose() {
    _paidCtrl.dispose();
    super.dispose();
  }

  double get _halfAmount => ((widget.total / 2) * 100).round() / 100;

  double get _paidNow {
    final raw = switch (_mode) {
      1 => _halfAmount,
      2 => _customPaid,
      _ => 0.0,
    };
    return raw.clamp(0.0, widget.total).toDouble();
  }

  void _selectMode(int next) {
    setState(() {
      _mode = next;
      if (next == 1) {
        _paidCtrl.text = _halfAmount.toStringAsFixed(0);
      } else if (next == 2) {
        if (_paidCtrl.text.trim().isEmpty) {
          _customPaid = _halfAmount;
          _paidCtrl.text = _halfAmount.toStringAsFixed(0);
        }
      } else {
        _customPaid = 0;
        _paidCtrl.clear();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    SqThemeScope.watch(context);
    final store = context.watch<PosLocalStore>();
    final sw = store.languageCode == 'sw';
    final currency = store.profile.currency;
    final paidNow = _paidNow;
    final creditPortion =
        ((widget.total - paidNow).clamp(0.0, widget.total) * 100).round() / 100;
    final newBalance = widget.currentBalance + creditPortion;

    final String confirmLabel;
    if (paidNow <= 0.005) {
      confirmLabel = sw ? 'Thibitisha mkopo' : 'Confirm credit sale';
    } else if (creditPortion <= 0.005) {
      confirmLabel =
          '${sw ? 'Lipa' : 'Pay'} ${formatMoney(paidNow, currency)}';
    } else {
      confirmLabel = sw
          ? 'Lipa ${formatMoney(paidNow, currency)} · Mkopo ${formatMoney(creditPortion, currency)}'
          : 'Pay ${formatMoney(paidNow, currency)} · Credit ${formatMoney(creditPortion, currency)}';
    }

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.88,
        ),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SqModalHeader(
                title:
                    sw ? 'Rekodi mauzo ya mkopo' : 'Charge to customer credit',
                subtitle: widget.customerName,
              ),
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        sw ? 'MALIPO YA AWALI (HIARI)' : 'PAID NOW (OPTIONAL)',
                        style: SqText.sectionLabel,
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          SqFilterChip(
                            label: sw ? 'Mkopo wote (0)' : 'Full credit',
                            selected: _mode == 0,
                            onTap: () => _selectMode(0),
                          ),
                          SqFilterChip(
                            label: sw
                                ? 'Nusu (50%) · ${formatMoney(_halfAmount, currency)}'
                                : 'Half (50%) · ${formatMoney(_halfAmount, currency)}',
                            selected: _mode == 1,
                            onTap: () => _selectMode(1),
                          ),
                          SqFilterChip(
                            label: sw ? 'Kiasi kingine' : 'Custom',
                            selected: _mode == 2,
                            onTap: () => _selectMode(2),
                          ),
                        ],
                      ),
                      if (_mode == 2) ...[
                        const SizedBox(height: 12),
                        TextField(
                          controller: _paidCtrl,
                          autofocus: true,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          style: SqText.rowAmount,
                          decoration: InputDecoration(
                            labelText:
                                sw ? 'Kiasi kinacholipwa sasa' : 'Paid now',
                            prefixText:
                                currency.isNotEmpty ? '$currency ' : null,
                          ),
                          onChanged: (raw) {
                            final parsed =
                                double.tryParse(raw.trim().replaceAll(',', '')) ??
                                    0;
                            setState(() => _customPaid = parsed < 0 ? 0 : parsed);
                          },
                        ),
                      ],
                      if (paidNow > 0.005) ...[
                        const SizedBox(height: 12),
                        Text(
                          sw ? 'NJIA YA MALIPO YA SASA' : 'PAYMENT METHOD',
                          style: SqText.sectionLabel,
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (final m in const [
                              'Cash',
                              'Mobile Money',
                              'Card',
                            ])
                              SqFilterChip(
                                label: switch (m) {
                                  'Cash' => sw ? 'Taslimu' : 'Cash',
                                  'Mobile Money' =>
                                    sw ? 'Simu' : 'Mobile Money',
                                  _ => sw ? 'Kadi' : 'Card',
                                },
                                selected: _method == m,
                                onTap: () => setState(() => _method = m),
                              ),
                          ],
                        ),
                      ],
                      const SizedBox(height: 16),
                      _CreditLine(
                        label: sw ? 'Jumla ya mauzo' : 'Sale total',
                        value: formatMoney(widget.total, currency),
                      ),
                      if (paidNow > 0.005) ...[
                        const SizedBox(height: 8),
                        _CreditLine(
                          label: sw
                              ? 'Imelipwa sasa ($_method)'
                              : 'Paid now ($_method)',
                          value: '−${formatMoney(paidNow, currency)}',
                          valueColor: SqColors.positiveFg,
                        ),
                      ],
                      const SizedBox(height: 8),
                      _CreditLine(
                        label: sw ? 'Salio linaongezeka (Mkopo)' : 'Credit charged',
                        value: formatMoney(creditPortion, currency),
                      ),
                      const SizedBox(height: 8),
                      _CreditLine(
                        label: sw ? 'Deni la zamani' : 'Current balance',
                        value: formatMoney(widget.currentBalance, currency),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        child: Divider(
                          height: 1,
                          thickness: 1,
                          color: SqColors.divider,
                        ),
                      ),
                      _CreditLine(
                        label: sw ? 'Deni baada ya mauzo' : 'Balance after sale',
                        value: formatMoney(newBalance, currency),
                        bold: true,
                      ),
                      const SizedBox(height: 20),
                      SqPrimaryPillButton(
                        label: confirmLabel,
                        onPressed: () => Navigator.of(context).pop(
                          SquareCreditChargeDecision(
                            paidNow: paidNow,
                            paymentMethod: _method,
                          ),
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
  }
}

class _CreditLine extends StatelessWidget {
  const _CreditLine({
    required this.label,
    required this.value,
    this.bold = false,
    this.valueColor,
  });

  final String label;
  final String value;
  final bool bold;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Text(label, style: bold ? SqText.rowTitle : SqText.rowSubtitle),
        const Spacer(),
        Text(
          value,
          style: (bold
                  ? SqText.rowAmount.copyWith(color: SqColors.negativeFg)
                  : SqText.rowAmount)
              .copyWith(color: valueColor),
        ),
      ],
    );
  }
}
