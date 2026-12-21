import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../service/barcode_scan_service.dart';
import '../../service/pos_local_store.dart';
import '../../ui/models/product_item.dart';
import '../../utils/currency_formatter.dart';
import '../../utils/quantity_formatter.dart';
import '../core/square_core.dart';

/// Carries optional product configuration between the minimal main
/// `SquareItemEditorScreen` and `SquareItemAdvancedScreen`.
class ItemAdvancedOptions {
  const ItemAdvancedOptions({
    required this.code,
    required this.category,
    required this.categories,
    required this.sellingMode,
    required this.unit,
    required this.allowFractional,
    required this.trackStock,
    required this.listedOnline,
    required this.trackExpiry,
    required this.expiryDate,
    required this.expiryAlertDays,
    required this.purchasePrice,
    required this.expectedSales,
    required this.amountPresetsText,
    this.suggestedStockCount,
  });

  final String code;
  final String category;
  final List<String> categories;
  final ProductSellingMode sellingMode;
  final String unit;
  final bool allowFractional;
  final bool trackStock;
  final bool listedOnline;
  final bool trackExpiry;
  final DateTime? expiryDate;
  final int expiryAlertDays;
  final double purchasePrice;
  final double expectedSales;
  final String amountPresetsText;
  final double? suggestedStockCount;
}

/// Clean, duka-friendly optional settings for a product:
/// - Barcode (with scanner)
/// - Bought in bulk pack? (optional unit cost + stock helper)
/// - Track stock count & optional Expiry date
class SquareItemAdvancedScreen extends StatefulWidget {
  const SquareItemAdvancedScreen({
    super.key,
    required this.initial,
    required this.isEdit,
    required this.stockManuallyEdited,
  });

  final ItemAdvancedOptions initial;
  final bool isEdit;
  final bool stockManuallyEdited;

  @override
  State<SquareItemAdvancedScreen> createState() =>
      _SquareItemAdvancedScreenState();
}

class _SquareItemAdvancedScreenState extends State<SquareItemAdvancedScreen> {
  late final TextEditingController _codeCtrl;
  late final TextEditingController _batchCostCtrl;
  late final TextEditingController _expectedSalesCtrl;
  final TextEditingController _bulkBuyCostCtrl = TextEditingController();
  final TextEditingController _bulkBuyQtyCtrl = TextEditingController();

  late bool _trackStock;
  late bool _trackExpiry;
  DateTime? _expiryDate;
  bool _showBulkCalculator = false;
  double? _calculatedUnitCost;
  double? _suggestedStockCount;

  @override
  void initState() {
    super.initState();
    final init = widget.initial;
    _codeCtrl = TextEditingController(text: init.code);
    _batchCostCtrl = TextEditingController(
      text: init.purchasePrice > 0 ? init.purchasePrice.toStringAsFixed(0) : '',
    );
    _expectedSalesCtrl = TextEditingController(
      text: init.expectedSales > 0 ? init.expectedSales.toStringAsFixed(0) : '',
    );
    _trackStock = init.trackStock;
    _trackExpiry = init.trackExpiry;
    _expiryDate = init.expiryDate;
    _suggestedStockCount = init.suggestedStockCount;
  }

  @override
  void dispose() {
    _codeCtrl.dispose();
    _batchCostCtrl.dispose();
    _expectedSalesCtrl.dispose();
    _bulkBuyCostCtrl.dispose();
    _bulkBuyQtyCtrl.dispose();
    super.dispose();
  }

  Future<void> _scanCode() async {
    final code = await BarcodeScanService.instance.scan(context);
    if (code != null && mounted) {
      setState(() => _codeCtrl.text = code);
    }
  }

  Future<void> _pickExpiryDate(bool sw) async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _expiryDate ?? now.add(const Duration(days: 90)),
      firstDate: DateTime(now.year - 1, 1, 1),
      lastDate: DateTime(now.year + 10, 12, 31),
      helpText: sw ? 'Chagua tarehe ya kuisha muda' : 'Select expiry date',
    );
    if (picked != null && mounted) {
      setState(() {
        _expiryDate = DateTime(picked.year, picked.month, picked.day);
        _trackExpiry = true;
      });
    }
  }

  void _applyBulkCost({required bool alsoSetStock}) {
    final store = context.read<PosLocalStore>();
    final sw = store.languageCode == 'sw';
    final currency = store.profile.currency;
    final bulkCost = double.tryParse(
          _bulkBuyCostCtrl.text.trim().replaceAll(',', ''),
        ) ??
        0;
    final packUnits = double.tryParse(
          _bulkBuyQtyCtrl.text.trim().replaceAll(',', ''),
        ) ??
        0;
    if (bulkCost <= 0 || packUnits <= 0) {
      showSqToast(
        context,
        sw ? 'Weka bei ya jumla na idadi ndani' : 'Enter bulk cost and units',
        isError: true,
      );
      return;
    }
    final unitCost = bulkCost / packUnits;
    setState(() {
      _calculatedUnitCost = unitCost;
      if (alsoSetStock) {
        _suggestedStockCount = packUnits;
      }
    });
    showSqToast(
      context,
      alsoSetStock
          ? (sw
              ? 'Bei ya kununua ${formatMoney(unitCost, currency)} · Stoo ${formatQuantity(packUnits)} ${widget.initial.unit}'
              : 'Unit cost ${formatMoney(unitCost, currency)} · Stock ${formatQuantity(packUnits)} ${widget.initial.unit}')
          : (sw
              ? 'Bei ya kununua imewekwa ${formatMoney(unitCost, currency)}'
              : 'Unit cost set to ${formatMoney(unitCost, currency)}'),
    );
  }

  void _done() {
    final init = widget.initial;
    final isAmount = init.sellingMode == ProductSellingMode.amount;
    final parsedBatchCost = double.tryParse(
          _batchCostCtrl.text.trim().replaceAll(',', ''),
        ) ??
        0;
    final parsedExpected = double.tryParse(
          _expectedSalesCtrl.text.trim().replaceAll(',', ''),
        ) ??
        0;
    final nextCost = isAmount
        ? parsedBatchCost
        : (_calculatedUnitCost ?? init.purchasePrice);

    double? nextSuggestedStock = _suggestedStockCount;
    if (nextSuggestedStock == null &&
        !widget.isEdit &&
        !widget.stockManuallyEdited &&
        !isAmount) {
      final packUnits = double.tryParse(
            _bulkBuyQtyCtrl.text.trim().replaceAll(',', ''),
          ) ??
          0;
      if (packUnits > 0) {
        nextSuggestedStock = packUnits;
      }
    }

    Navigator.of(context).pop(
      ItemAdvancedOptions(
        code: _codeCtrl.text.trim(),
        category: init.category,
        categories: init.categories,
        sellingMode: init.sellingMode,
        unit: init.unit,
        allowFractional: init.allowFractional,
        trackStock: _trackStock,
        listedOnline: init.listedOnline,
        trackExpiry: _trackExpiry,
        expiryDate: _trackExpiry ? _expiryDate : null,
        expiryAlertDays: init.expiryAlertDays,
        purchasePrice: nextCost,
        expectedSales: parsedExpected,
        amountPresetsText: init.amountPresetsText,
        suggestedStockCount: nextSuggestedStock,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    SqThemeScope.watch(context);
    final store = context.watch<PosLocalStore>();
    final sw = store.languageCode == 'sw';
    final currency = store.profile.currency;
    final isAmount = widget.initial.sellingMode == ProductSellingMode.amount;

    return Scaffold(
      backgroundColor: SqColors.canvas,
      body: Column(
        children: [
          SqModalHeader(
            title: sw ? 'Chaguo zaidi' : 'More options',
            useBack: true,
            actionLabel: sw ? 'Tayari' : 'Done',
            onAction: _done,
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.only(bottom: 32),
              children: [
                // 1. Optional Barcode scan
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
                  child: TextField(
                    controller: _codeCtrl,
                    decoration: InputDecoration(
                      labelText:
                          sw ? 'Barcode (hiari)' : 'Barcode (optional)',
                      suffixIcon: IconButton(
                        tooltip: sw ? 'Skani barcode' : 'Scan barcode',
                        icon:
                            Icon(SqIcons.barcode, size: 19, color: SqColors.ink),
                        onPressed: _scanCode,
                      ),
                    ),
                  ),
                ),

                if (isAmount)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                    child: Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _batchCostCtrl,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            decoration: InputDecoration(
                              labelText:
                                  sw ? 'Gharama ya mzigo' : 'Batch cost',
                              prefixText: '$currency ',
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextField(
                            controller: _expectedSalesCtrl,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            decoration: InputDecoration(
                              labelText: sw
                                  ? 'Makadirio ya mauzo'
                                  : 'Expected sales',
                              prefixText: '$currency ',
                            ),
                          ),
                        ),
                      ],
                    ),
                  )
                else ...[
                  // 2. Optional Bulk Pack Cost Calculator (collapsed by default)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Align(
                          alignment: Alignment.centerLeft,
                          child: SqFilterChip(
                            label: sw
                                ? 'Umenunua kwa pakiti / jumla?'
                                : 'Bought in bulk pack?',
                            selected: _showBulkCalculator,
                            onTap: () => setState(
                              () => _showBulkCalculator = !_showBulkCalculator,
                            ),
                          ),
                        ),
                        if (_showBulkCalculator) ...[
                          const SizedBox(height: 10),
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: SqColors.surfaceSubtle,
                              borderRadius: BorderRadius.circular(SqRadius.md),
                              border: Border.all(color: SqColors.border),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Text(
                                  sw
                                      ? 'Kokotoa bei ya kununua kipande 1 kutoka pakiti au katoni:'
                                      : 'Calculate single-unit cost from a bulk pack:',
                                  style: SqText.caption,
                                ),
                                const SizedBox(height: 10),
                                Row(
                                  children: [
                                    Expanded(
                                      child: TextField(
                                        controller: _bulkBuyCostCtrl,
                                        keyboardType: const TextInputType
                                            .numberWithOptions(decimal: true),
                                        decoration: InputDecoration(
                                          labelText: sw
                                              ? 'Bei ya jumla'
                                              : 'Bulk cost',
                                          prefixText: '$currency ',
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: TextField(
                                        controller: _bulkBuyQtyCtrl,
                                        onChanged: (v) {
                                          final units = double.tryParse(
                                                v.trim().replaceAll(',', ''),
                                              ) ??
                                              0;
                                          if (!widget.isEdit &&
                                              !widget.stockManuallyEdited &&
                                              units > 0) {
                                            _suggestedStockCount = units;
                                          }
                                        },
                                        keyboardType: const TextInputType
                                            .numberWithOptions(decimal: true),
                                        decoration: InputDecoration(
                                          labelText: sw
                                              ? 'Idadi ndani'
                                              : 'Units inside',
                                          suffixText: widget.initial.unit,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 10),
                                Row(
                                  children: [
                                    Expanded(
                                      child: SqSecondaryPillButton(
                                        height: 38,
                                        label: sw
                                            ? 'Weka bei tu'
                                            : 'Set unit cost',
                                        onPressed: () =>
                                            _applyBulkCost(alsoSetStock: false),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: SqPrimaryPillButton(
                                        height: 38,
                                        label: sw
                                            ? 'Weka bei + stoo'
                                            : 'Set cost + stock',
                                        onPressed: () =>
                                            _applyBulkCost(alsoSetStock: true),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],

                Divider(height: 1, thickness: 1, color: SqColors.hairline),

                // 3. Stock & Expiry (simple 2-toggle layout)
                SqSwitchRow(
                  title: sw ? 'Fuatilia idadi ya stoo' : 'Track stock count',
                  subtitle: sw
                      ? 'Zima kwa huduma au bidhaa zisizopimwa stoo'
                      : 'Turn off for services or unlimited items',
                  value: _trackStock,
                  onChanged: (v) => setState(() => _trackStock = v),
                ),
                SqSwitchRow(
                  title: sw
                      ? 'Ina tarehe ya kuisha muda?'
                      : 'Track expiry date',
                  value: _trackExpiry,
                  showDivider: _trackExpiry,
                  onChanged: (v) {
                    setState(() {
                      _trackExpiry = v;
                      if (v && _expiryDate == null) {
                        _expiryDate =
                            DateTime.now().add(const Duration(days: 90));
                      }
                    });
                  },
                ),
                if (_trackExpiry)
                  SqRow(
                    title: sw ? 'Tarehe ya kuisha muda' : 'Expiry date',
                    trailingText: _expiryDate == null
                        ? (sw ? 'Chagua' : 'Pick date')
                        : DateFormat('MMM d, y').format(_expiryDate!),
                    showChevron: true,
                    showDivider: false,
                    onTap: () => _pickExpiryDate(sw),
                  ),
              ],
            ),
          ),
          Container(
            decoration: BoxDecoration(
              color: SqColors.canvas,
              border: Border(top: BorderSide(color: SqColors.divider)),
            ),
            child: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
                child: SqPrimaryPillButton(
                  label: sw ? 'Hifadhi chaguo' : 'Apply options',
                  onPressed: _done,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
