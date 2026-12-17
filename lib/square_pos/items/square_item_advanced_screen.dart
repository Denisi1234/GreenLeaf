import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../service/barcode_scan_service.dart';
import '../../service/pos_local_store.dart';
import '../../ui/models/product_item.dart';
import '../../utils/currency_formatter.dart';
import '../../utils/quantity_formatter.dart';
import '../core/square_core.dart';

/// Carries optional/advanced product configuration between the minimal main
/// `SquareItemEditorScreen` and its dedicated supporting screen
/// `SquareItemAdvancedScreen`.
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
    required this.pinFavorite,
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
  final bool pinFavorite;
  final bool trackExpiry;
  final DateTime? expiryDate;
  final int expiryAlertDays;
  final double purchasePrice;
  final double expectedSales;
  final String amountPresetsText;
  final double? suggestedStockCount;
}

/// Dedicated supporting screen for complex item configuration:
/// - SKU / Barcode scan & Categories
/// - Selling mode (Per item / Measured Kg-L-m / By amount TSh) + Bulk Pack cost calculator
/// - Stock tracking & Expiry date alerts
/// - Online Store (Aza Market) visibility & Checkout Favorites pin
///
/// Keeping these on a dedicated supporting screen leaves the main Create Item
/// page clean, calm, and effortless for everyday small dukas.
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
  late final TextEditingController _amountPresetsCtrl;
  final TextEditingController _bulkBuyCostCtrl = TextEditingController();
  final TextEditingController _bulkBuyQtyCtrl = TextEditingController();

  late String _category;
  late List<String> _categories;
  late List<String> _units;
  late ProductSellingMode _sellingMode;
  late String _unit;
  late bool _allowFractional;
  late bool _trackStock;
  late bool _listedOnline;
  late bool _pinFavorite;
  late bool _trackExpiry;
  DateTime? _expiryDate;
  late int _expiryAlertDays;
  bool _showBulkCalculator = false;
  double? _calculatedUnitCost;
  double? _suggestedStockCount;

  @override
  void initState() {
    super.initState();
    final init = widget.initial;
    final store = context.read<PosLocalStore>();
    final preset = store.businessPreset;

    _codeCtrl = TextEditingController(text: init.code);
    _batchCostCtrl = TextEditingController(
      text: init.purchasePrice > 0 ? init.purchasePrice.toStringAsFixed(0) : '',
    );
    _expectedSalesCtrl = TextEditingController(
      text: init.expectedSales > 0 ? init.expectedSales.toStringAsFixed(0) : '',
    );
    _amountPresetsCtrl = TextEditingController(text: init.amountPresetsText);

    _category = init.category;
    _categories = List<String>.from(init.categories);
    _sellingMode = init.sellingMode;
    _unit = init.unit;
    _allowFractional = init.allowFractional;
    _trackStock = init.trackStock;
    _listedOnline = init.listedOnline;
    _pinFavorite = init.pinFavorite;
    _trackExpiry = init.trackExpiry;
    _expiryDate = init.expiryDate;
    _expiryAlertDays = init.expiryAlertDays;
    _suggestedStockCount = init.suggestedStockCount;

    _units = <String>{
      ...preset.preferredUnits,
      'Pcs',
      'Kg',
      'g',
      'L',
      'mL',
      'm',
      'Box',
      'Pack',
      if (_unit.trim().isNotEmpty) _unit.trim(),
    }.toList();
  }

  @override
  void dispose() {
    _codeCtrl.dispose();
    _batchCostCtrl.dispose();
    _expectedSalesCtrl.dispose();
    _amountPresetsCtrl.dispose();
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

  Future<void> _addCategory() async {
    final sw = context.read<PosLocalStore>().languageCode == 'sw';
    final ctrl = TextEditingController();
    final created = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: SqColors.surface,
      builder: (ctx) => SqSheetScope(
        disposables: [ctrl],
        builder: (ctx) => Padding(
          padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SqModalHeader(
                  title: sw ? 'Kundi jipya' : 'New category',
                  actionLabel: sw ? 'Ongeza' : 'Add',
                  onAction: () => Navigator.of(ctx).pop(ctrl.text.trim()),
                ),
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: TextField(
                    controller: ctrl,
                    autofocus: true,
                    decoration: InputDecoration(
                      hintText: sw ? 'Mfano: Vinywaji' : 'e.g., Beverages',
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (created != null && created.isNotEmpty && mounted) {
      setState(() {
        if (!_categories.contains(created)) {
          _categories = [..._categories, created];
        }
        _category = created;
      });
    }
  }

  Future<void> _pickUnit(bool sw) async {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: SqColors.surface,
      builder: (sheetCtx) => SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SqModalHeader(title: sw ? 'Kipimo' : 'Unit'),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                children: [
                  for (var i = 0; i < _units.length; i++)
                    SqRow(
                      title: _units[i],
                      showDivider: i < _units.length - 1,
                      trailing: _unit == _units[i]
                          ? Icon(SqIcons.check, size: 20, color: SqColors.ink)
                          : null,
                      onTap: () {
                        final u = _units[i];
                        setState(() {
                          _unit = u;
                          if (u != 'Pcs' && u != 'Box' && u != 'Pack') {
                            _allowFractional = true;
                            if (_sellingMode == ProductSellingMode.unit) {
                              _sellingMode = ProductSellingMode.measured;
                            }
                          }
                        });
                        Navigator.of(sheetCtx).pop();
                      },
                    ),
                ],
              ),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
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
    final sw = context.read<PosLocalStore>().languageCode == 'sw';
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
    final currency = context.read<PosLocalStore>().profile.currency;
    showSqToast(
      context,
      alsoSetStock
          ? (sw
              ? 'Bei ya kununua ${formatMoney(unitCost, currency)} · Stoo ${formatQuantity(packUnits)} $_unit'
              : 'Unit cost ${formatMoney(unitCost, currency)} · Stock ${formatQuantity(packUnits)} $_unit')
          : (sw
              ? 'Bei ya kununua imewekwa ${formatMoney(unitCost, currency)}'
              : 'Unit cost set to ${formatMoney(unitCost, currency)}'),
    );
  }

  void _done() {
    final parsedBatchCost = double.tryParse(
          _batchCostCtrl.text.trim().replaceAll(',', ''),
        ) ??
        0;
    final parsedExpected = double.tryParse(
          _expectedSalesCtrl.text.trim().replaceAll(',', ''),
        ) ??
        0;
    final nextCost = _sellingMode == ProductSellingMode.amount
        ? parsedBatchCost
        : (_calculatedUnitCost ?? widget.initial.purchasePrice);

    // Sync bulk pack units to stock when creating a new item if user typed them
    double? nextSuggestedStock = _suggestedStockCount;
    if (nextSuggestedStock == null &&
        !widget.isEdit &&
        !widget.stockManuallyEdited &&
        _sellingMode != ProductSellingMode.amount) {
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
        category: _category,
        categories: _categories,
        sellingMode: _sellingMode,
        unit: _unit,
        allowFractional: _allowFractional,
        trackStock: _trackStock,
        listedOnline: _listedOnline,
        pinFavorite: _pinFavorite,
        trackExpiry: _trackExpiry,
        expiryDate: _trackExpiry ? _expiryDate : null,
        expiryAlertDays: _expiryAlertDays,
        purchasePrice: nextCost,
        expectedSales: parsedExpected,
        amountPresetsText: _amountPresetsCtrl.text.trim(),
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

    return Scaffold(
      backgroundColor: SqColors.canvas,
      body: Column(
        children: [
          SqModalHeader(
            title: sw ? 'Chaguo zaidi za bidhaa' : 'Item options',
            useBack: true,
            actionLabel: sw ? 'Tayari' : 'Done',
            onAction: _done,
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.only(bottom: 32),
              children: [
                // 1. Barcode & Category
                SqSectionHeader(
                  title: sw ? 'BARCODE NA KUNDI' : 'BARCODE & CATEGORY',
                  subtleBackground: true,
                ),
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      TextField(
                        controller: _codeCtrl,
                        decoration: InputDecoration(
                          labelText: sw ? 'SKU / Barcode' : 'SKU / Barcode',
                          suffixIcon: IconButton(
                            icon: Icon(SqIcons.barcode,
                                size: 19, color: SqColors.ink),
                            onPressed: _scanCode,
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: DropdownButtonFormField<String>(
                              initialValue: _categories.contains(_category)
                                  ? _category
                                  : _categories.first,
                              items: [
                                for (final c in _categories)
                                  DropdownMenuItem(value: c, child: Text(c)),
                              ],
                              onChanged: (v) {
                                if (v != null) setState(() => _category = v);
                              },
                              decoration: InputDecoration(
                                labelText: sw ? 'Kundi' : 'Category',
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          SqTileButton(
                            size: 46,
                            icon: SqIcons.add,
                            tooltip: sw ? 'Kundi jipya' : 'Add category',
                            onTap: _addCategory,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                // 2. Selling Mode, Units & Bulk Pack Helper
                SqSectionHeader(
                  title: sw ? 'NAMNA YA KUUZA NA VIPIMO' : 'SELLING MODE & UNITS',
                  subtleBackground: true,
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SqSegmentedControl<ProductSellingMode>(
                        value: _sellingMode,
                        options: [
                          (
                            value: ProductSellingMode.unit,
                            label: sw ? 'Kawaida' : 'Per item',
                          ),
                          (
                            value: ProductSellingMode.measured,
                            label: sw ? 'Kipimo' : 'Measured',
                          ),
                          (
                            value: ProductSellingMode.amount,
                            label: sw ? 'Kwa pesa' : 'By amount',
                          ),
                        ],
                        onChanged: (mode) {
                          setState(() {
                            _sellingMode = mode;
                            if (mode == ProductSellingMode.unit) {
                              _allowFractional = false;
                              if (_unit == 'TSh') _unit = 'Pcs';
                            } else if (mode == ProductSellingMode.measured) {
                              _allowFractional = true;
                              if (_unit == 'Pcs' || _unit == 'TSh') {
                                _unit = 'Kg';
                              }
                            } else {
                              _allowFractional = false;
                            }
                          });
                        },
                      ),
                      if (_sellingMode == ProductSellingMode.amount) ...[
                        const SizedBox(height: 12),
                        Text(
                          sw
                              ? 'Inafaa kwa pipi, mafuta ya ndoo, karanga au bidhaa za kupima kwa pesa.'
                              : 'Best for loose sweets, scoop cooking oil, or bulk items sold by cash amount.',
                          style: SqText.caption,
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: _batchCostCtrl,
                                keyboardType:
                                    const TextInputType.numberWithOptions(
                                        decimal: true),
                                decoration: InputDecoration(
                                  labelText: sw
                                      ? 'Gharama ya mzigo'
                                      : 'Batch cost',
                                  prefixText: '$currency ',
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: TextField(
                                controller: _expectedSalesCtrl,
                                keyboardType:
                                    const TextInputType.numberWithOptions(
                                        decimal: true),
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
                        const SizedBox(height: 12),
                        TextField(
                          controller: _amountPresetsCtrl,
                          decoration: InputDecoration(
                            labelText: sw
                                ? 'Vitufe vya haraka ($currency)'
                                : 'Quick amount buttons ($currency)',
                            hintText: '50, 100, 200, 300, 500, 1000',
                          ),
                        ),
                      ] else ...[
                        const SizedBox(height: 12),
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
                                      ? 'Kokotoa bei ya kununua kipande 1 kutoka pakiti/ndoo/gunia:'
                                      : 'Calculate single-unit cost from a bulk pack/bag:',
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
                                          suffixText: _unit,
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
                    ],
                  ),
                ),
                if (_sellingMode != ProductSellingMode.amount) ...[
                  SqRow(
                    title: sw ? 'Kipimo' : 'Unit',
                    trailing: Text(_unit, style: SqText.rowSubtitle),
                    showChevron: true,
                    onTap: () => _pickUnit(sw),
                  ),
                  SqSwitchRow(
                    title: sw
                        ? 'Ruhusu vipimo vya desimali'
                        : 'Allow fractional quantities',
                    value: _allowFractional,
                    showDivider: false,
                    onChanged: (v) => setState(() => _allowFractional = v),
                  ),
                ],

                // 3. Stock Tracking & Expiry
                SqSectionHeader(
                  title: sw ? 'STOO NA MUDA WA MATUMIZI' : 'STOCK & EXPIRY',
                  subtleBackground: true,
                ),
                SqSwitchRow(
                  title: sw ? 'Fuatilia idadi ya stoo' : 'Track stock count',
                  subtitle: sw
                      ? 'Zima kwa huduma au vyakula vinavyopikwa kwa oda'
                      : 'Turn off for services or made-to-order items',
                  value: _trackStock,
                  onChanged: (v) => setState(() => _trackStock = v),
                ),
                SqSwitchRow(
                  title: sw
                      ? 'Fuatilia tarehe ya kuisha muda'
                      : 'Track expiry date',
                  subtitle: sw
                      ? 'Pata tahadhari kabla bidhaa haijaharibika'
                      : 'Get alerted before stock expires',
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
                if (_trackExpiry) ...[
                  SqRow(
                    title: sw ? 'Tarehe ya kuisha muda' : 'Expiry date',
                    trailingText: _expiryDate == null
                        ? (sw ? 'Chagua' : 'Pick date')
                        : DateFormat('MMM d, y').format(_expiryDate!),
                    showChevron: true,
                    onTap: () => _pickExpiryDate(sw),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (final days in const [30, 90, 180, 365])
                              SqFilterChip(
                                label: days == 365
                                    ? (sw ? '+Mwaka 1' : '+1 yr')
                                    : (sw
                                        ? '+${days ~/ 30} miezi'
                                        : '+${days ~/ 30} mo'),
                                selected: false,
                                onTap: () {
                                  final base = DateTime.now();
                                  setState(() {
                                    _expiryDate = DateTime(
                                      base.year,
                                      base.month,
                                      base.day + days,
                                    );
                                  });
                                },
                              ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Text(
                          sw ? 'TAHADHARI KABLA YA' : 'ALERT BEFORE EXPIRY',
                          style: SqText.sectionLabel,
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (final d in const [7, 14, 30, 60])
                              SqFilterChip(
                                label: sw ? 'Siku $d' : '$d days',
                                selected: _expiryAlertDays == d,
                                onTap: () =>
                                    setState(() => _expiryAlertDays = d),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],

                // 4. Online Store & Shortcuts
                SqSectionHeader(
                  title: sw ? 'MTANDAONI NA NJIA YA MKATO' : 'ONLINE & SHORTCUTS',
                  subtleBackground: true,
                ),
                SqSwitchRow(
                  title: sw
                      ? 'Onyesha kwenye Aza Market'
                      : 'Show on Aza Market (Online Store)',
                  subtitle: sw
                      ? 'Wateja wa karibu wataona bei na upatikanaji wa bidhaa hii'
                      : 'Nearby customers can view price and order this item online',
                  value: _listedOnline,
                  onChanged: (v) => setState(() => _listedOnline = v),
                ),
                SqSwitchRow(
                  title: sw
                      ? 'Weka kwenye Vipendwa vya Mauzo'
                      : 'Pin to Checkout Favorites',
                  value: _pinFavorite,
                  showDivider: false,
                  onChanged: (v) => setState(() => _pinFavorite = v),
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
                  label: sw ? 'Tumia chaguo hizi' : 'Apply options',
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
