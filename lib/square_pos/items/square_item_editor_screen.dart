import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';

import '../../service/barcode_scan_service.dart';
import '../../service/pos_local_store.dart';
import '../../ui/models/product_item.dart';
import '../../ui/products/inventory_product_item.dart';
import '../../ui/widgets/app_image.dart';
import '../../utils/currency_formatter.dart';
import '../../utils/quantity_formatter.dart';
import '../core/square_core.dart';
import 'square_manage_stock_sheet.dart';

/// Exact Square POS Mobile "Create item / Edit item" full-screen modal:
/// - Sticky SqModalHeader: `×` circle | `Create item` / `Edit item` | solid `#000000` pill `Save`
/// - Clean white form groups separated by 8px #F7F7F7 gutters
/// - Live 52x52 monogram/photo tile preview, barcode scan, units, stock & delete
class SquareItemEditorScreen extends StatefulWidget {
  const SquareItemEditorScreen({
    super.key,
    required this.nextCode,
    this.existing,
  });

  final String nextCode;
  final InventoryProductItem? existing;

  @override
  State<SquareItemEditorScreen> createState() => _SquareItemEditorScreenState();
}

class _SquareItemEditorScreenState extends State<SquareItemEditorScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameCtrl;
  late final TextEditingController _codeCtrl;
  late final TextEditingController _sellCtrl;
  late final TextEditingController _costCtrl;
  late final TextEditingController _stockCtrl;
  late final TextEditingController _bulkBuyCostCtrl;
  late final TextEditingController _bulkBuyQtyCtrl;
  late final TextEditingController _expectedSalesCtrl;
  late final TextEditingController _amountPresetsCtrl;

  String _category = 'General';
  String _unit = 'Pcs';
  ProductSellingMode _sellingMode = ProductSellingMode.unit;
  bool _allowFractional = false;
  bool _trackStock = true;
  bool _showBulkCalculator = false;
  bool _stockManuallyEdited = false;
  bool _pinFavorite = false;
  bool _trackExpiry = false;
  DateTime? _expiryDate;
  int _expiryAlertDays = 30;
  String? _imagePath;
  List<String> _categories = const ['General'];

  static const _units = <String>[
    'Pcs',
    'Kg',
    'g',
    'L',
    'mL',
    'm',
    'Box',
    'Pack',
  ];

  bool get _isEdit => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _nameCtrl = TextEditingController(text: e?.name ?? '');
    _codeCtrl = TextEditingController(text: e?.code ?? widget.nextCode);
    _unit = (e?.unit.trim().isNotEmpty ?? false) ? e!.unit.trim() : 'Pcs';
    _allowFractional = e?.allowFractional ?? false;
    _sellingMode = e?.effectiveSellingMode ?? ProductSellingMode.unit;
    _trackStock = e?.trackStock ?? true;
    _expiryDate = e?.effectiveExpiryDate;
    _trackExpiry = _expiryDate != null;
    _expiryAlertDays = e?.effectiveExpiryAlertDays ?? 30;

    _sellCtrl = TextEditingController(
      text: e != null && !e.isAmountOnly && e.sellingPrice > 0
          ? e.sellingPrice.toStringAsFixed(0)
          : '',
    );
    _costCtrl = TextEditingController(
      text: e != null && e.purchasePrice > 0
          ? e.purchasePrice.toStringAsFixed(0)
          : '',
    );
    _stockCtrl = TextEditingController(
      text: e != null ? formatQuantity(e.stockCount) : '1',
    );
    _bulkBuyCostCtrl = TextEditingController();
    _bulkBuyQtyCtrl = TextEditingController();
    final initExpectedSales = e != null && e.isAmountOnly
        ? (e.sellingPrice > 0
            ? e.sellingPrice
            : (e.purchasePrice > 0 && (e.effectiveCostRatio ?? 0) > 0
                ? e.purchasePrice / e.effectiveCostRatio!
                : 0.0))
        : 0.0;
    _expectedSalesCtrl = TextEditingController(
      text: initExpectedSales > 0 ? initExpectedSales.toStringAsFixed(0) : '',
    );
    final initPresets =
        (e?.amountPresets.isNotEmpty ?? false) ? e!.amountPresets : kDefaultAmountPresets;
    _amountPresetsCtrl = TextEditingController(
      text: initPresets.map((v) => v.toStringAsFixed(0)).join(', '),
    );
    _stockManuallyEdited = e != null;
    _imagePath = e?.imagePath;

    final store = context.read<PosLocalStore>();
    _pinFavorite = e != null && store.isFavoriteProduct(e.code);
    final found = <String>{
      'General',
      ...store.inventory.map((i) => i.category.trim()).where((c) => c.isNotEmpty),
      if (e != null && e.category.trim().isNotEmpty) e.category.trim(),
    }.toList()
      ..sort();
    _categories = found;
    _category = (e != null && e.category.trim().isNotEmpty)
        ? e.category.trim()
        : found.first;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _codeCtrl.dispose();
    _sellCtrl.dispose();
    _costCtrl.dispose();
    _stockCtrl.dispose();
    _bulkBuyCostCtrl.dispose();
    _bulkBuyQtyCtrl.dispose();
    _expectedSalesCtrl.dispose();
    _amountPresetsCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickPhoto() async {
    final sw = context.read<PosLocalStore>().languageCode == 'sw';
    final hasPhoto = _imagePath != null && _imagePath!.trim().isNotEmpty;
    final choice = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: SqColors.surface,
      builder: (sheetCtx) => SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SqModalHeader(title: sw ? 'Picha ya bidhaa' : 'Item photo'),
            SqRow(
              leading: Icon(Icons.photo_library_outlined,
                  size: 20, color: SqColors.ink),
              title: sw ? 'Chagua kutoka galari' : 'Choose from gallery',
              onTap: () => Navigator.of(sheetCtx).pop('gallery'),
            ),
            SqRow(
              leading: Icon(Icons.camera_alt_outlined,
                  size: 20, color: SqColors.ink),
              title: sw ? 'Piga picha' : 'Take photo',
              onTap: () => Navigator.of(sheetCtx).pop('camera'),
            ),
            if (hasPhoto)
              SqRow(
                leading: Icon(SqIcons.delete,
                    size: 20, color: SqColors.negativeFg),
                title: sw ? 'Ondoa picha' : 'Remove photo',
                titleColor: SqColors.negativeFg,
                showDivider: false,
                onTap: () => Navigator.of(sheetCtx).pop('remove'),
              ),
          ],
        ),
      ),
    );
    if (choice == null || !mounted) return;
    if (choice == 'remove') {
      setState(() => _imagePath = null);
      return;
    }
    final picked = await ImagePicker().pickImage(
      source: choice == 'camera' ? ImageSource.camera : ImageSource.gallery,
      maxWidth: 900,
      imageQuality: 85,
    );
    if (picked == null || !mounted) return;
    try {
      final dir = await getApplicationDocumentsDirectory();
      final folder = Directory(p.join(dir.path, 'product_images'));
      if (!await folder.exists()) await folder.create(recursive: true);
      final dest = p.join(
        folder.path,
        'item_${DateTime.now().millisecondsSinceEpoch}${p.extension(picked.path)}',
      );
      await File(picked.path).copy(dest);
      if (mounted) setState(() => _imagePath = dest);
    } catch (_) {
      if (mounted) setState(() => _imagePath = picked.path);
    }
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
          _categories = [..._categories, created]..sort();
        }
        _category = created;
      });
    }
  }

  List<double> _parseAmountPresets() {
    final parsed = _amountPresetsCtrl.text
        .split(',')
        .map((s) => double.tryParse(s.trim().replaceAll(',', '')) ?? 0)
        .where((v) => v > 0)
        .toList();
    return parsed.isEmpty ? kDefaultAmountPresets : parsed;
  }

  void _applyBulkCostToUnit({required bool alsoSetStock}) {
    final totalCost =
        double.tryParse(_bulkBuyCostCtrl.text.trim().replaceAll(',', '')) ?? 0;
    final packUnits =
        double.tryParse(_bulkBuyQtyCtrl.text.trim().replaceAll(',', '')) ?? 0;
    if (packUnits <= 0) return;
    setState(() {
      if (totalCost > 0) {
        final perUnit = totalCost / packUnits;
        _costCtrl.text = perUnit >= 10
            ? perUnit.toStringAsFixed(0)
            : perUnit.toStringAsFixed(2);
      }
      if (alsoSetStock) {
        _stockCtrl.text = formatQuantity(packUnits);
        _stockManuallyEdited = true;
      }
    });
  }

  Future<void> _pickExpiryDate(bool sw) async {
    final now = DateTime.now();
    final initial = _expiryDate ?? now.add(const Duration(days: 90));
    final picked = await showDatePicker(
      context: context,
      initialDate: initial.isBefore(DateTime(2020)) ? now : initial,
      firstDate: DateTime(2020),
      lastDate: DateTime(now.year + 15),
    );
    if (picked != null && mounted) {
      setState(() {
        _trackExpiry = true;
        _expiryDate = DateTime(picked.year, picked.month, picked.day);
      });
    }
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    final store = context.read<PosLocalStore>();
    final isAmountMode = _sellingMode == ProductSellingMode.amount;
    final cost =
        double.tryParse(_costCtrl.text.trim().replaceAll(',', '')) ?? 0;
    final expectedSales =
        double.tryParse(_expectedSalesCtrl.text.trim().replaceAll(',', '')) ??
            0;
    final sell = isAmountMode
        ? (expectedSales > 0 ? expectedSales : 0.0)
        : (double.tryParse(_sellCtrl.text.trim().replaceAll(',', '')) ?? 0);

    final costRatio = isAmountMode && cost > 0 && expectedSales > 0
        ? cost / expectedSales
        : null;

    final effectiveTrackStock = isAmountMode ? _trackStock : true;
    var stock = roundQuantity(
      (double.tryParse(_stockCtrl.text.trim().replaceAll(',', '')) ?? 0)
          .clamp(0, 1e12),
    );
    if (isAmountMode && !effectiveTrackStock) {
      stock = 0;
    }

    final threshold = store.storePreferences.lowStockThreshold;
    final InventoryStockState state;
    if (isAmountMode) {
      if (!effectiveTrackStock) {
        state = InventoryStockState.inStock;
      } else if (stock <= 0) {
        state = InventoryStockState.outOfStock;
      } else if (stock <= (cost > 0 ? (cost * 0.15).clamp(200, 5000) : 500)) {
        state = InventoryStockState.lowStock;
      } else {
        state = InventoryStockState.inStock;
      }
    } else {
      state = stock <= 0
          ? InventoryStockState.outOfStock
          : stock <= threshold
              ? InventoryStockState.lowStock
              : InventoryStockState.inStock;
    }

    final code = _codeCtrl.text.trim().isEmpty
        ? widget.nextCode
        : _codeCtrl.text.trim();
    final savedCode = widget.existing?.code ?? code;

    final nextUnit = isAmountMode ? 'TSh' : _unit;
    final nextAllowFractional = isAmountMode
        ? false
        : (_sellingMode == ProductSellingMode.measured || _allowFractional);
    final nextExpiry = _trackExpiry ? _expiryDate : null;

    final nextCategoryData = <String, dynamic>{
      ...?widget.existing?.categoryData,
      'barcode': code,
      'selling_mode': _sellingMode.wireValue,
      'track_stock': effectiveTrackStock,
    };
    nextCategoryData.remove('taxExempt');
    if (nextExpiry != null) {
      nextCategoryData['expiry_date'] = formatExpiryDateIso(nextExpiry);
      nextCategoryData['expiry_alert_days'] = _expiryAlertDays;
    } else {
      nextCategoryData.remove('expiry_date');
      nextCategoryData.remove('expiry_alert_days');
    }

    final item = InventoryProductItem(
      code: savedCode,
      name: _nameCtrl.text.trim(),
      category: _category,
      purchasePrice: cost,
      sellingPrice: sell,
      stockCount: stock,
      stockState: state,
      artType: widget.existing?.artType ?? ProductArtType.coke,
      imagePath: _imagePath,
      unit: nextUnit,
      allowFractional: nextAllowFractional,
      packName: isAmountMode ? null : widget.existing?.packName,
      packSize: isAmountMode ? null : widget.existing?.packSize,
      sellingMode: _sellingMode,
      packPrice: isAmountMode ? null : widget.existing?.packPrice,
      costRatio: costRatio,
      trackStock: effectiveTrackStock,
      amountPresets: isAmountMode ? _parseAmountPresets() : const <double>[],
      portions: _sellingMode == ProductSellingMode.measured
          ? (widget.existing?.portions ?? const <ProductPortion>[])
          : const <ProductPortion>[],
      expiryDate: nextExpiry,
      expiryAlertDays: _expiryAlertDays,
      categoryData: nextCategoryData,
    );
    final wasFav = store.isFavoriteProduct(savedCode);
    if (_pinFavorite != wasFav) {
      store.toggleFavoriteProduct(savedCode);
    }
    Navigator.of(context).pop(item);
  }

  Future<void> _delete() async {
    final e = widget.existing;
    if (e == null) return;
    final sw = context.read<PosLocalStore>().languageCode == 'sw';
    final ok = await showSqConfirmSheet(
      context,
      title: sw ? 'Futa bidhaa?' : 'Delete item?',
      message: sw
          ? 'Una uhakika unataka kufuta "${e.name}"?'
          : 'Remove "${e.name}" from your items library?',
      cancelLabel: sw ? 'Ghairi' : 'Cancel',
      confirmLabel: sw ? 'Futa' : 'Delete',
    );
    if (!ok || !mounted) return;
    await context.read<PosLocalStore>().removeProduct(e.code);
    if (!mounted) return;
    showSqToast(
      context,
      sw ? '${e.name} imefutwa' : 'Deleted ${e.name}',
    );
    Navigator.of(context).pop();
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
            title: _isEdit
                ? (sw ? 'Hariri bidhaa' : 'Edit item')
                : (sw ? 'Ongeza bidhaa' : 'Create item'),
            actionLabel: sw ? 'Hifadhi' : 'Save',
            onAction: _save,
          ),
          Expanded(
            child: Form(
              key: _formKey,
              child: ListView(
                padding: const EdgeInsets.only(bottom: 32),
                children: [
                  // Section 1: Details
                  SqSectionHeader(
                    title: sw ? 'TAARIFA' : 'DETAILS',
                    subtleBackground: true,
                  ),
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            GestureDetector(
                              onTap: _pickPhoto,
                              child: ClipRRect(
                                borderRadius:
                                    BorderRadius.circular(SqRadius.md),
                                child: _imagePath != null &&
                                        _imagePath!.trim().isNotEmpty
                                    ? Image(
                                        image: appImageProvider(
                                            context, _imagePath!),
                                        width: 54,
                                        height: 54,
                                        fit: BoxFit.cover,
                                        errorBuilder: (_, __, ___) => SqMonogram(
                                          name: _nameCtrl.text.isEmpty
                                              ? 'It'
                                              : _nameCtrl.text,
                                          size: 54,
                                        ),
                                      )
                                    : Container(
                                        width: 54,
                                        height: 54,
                                        color: SqColors.controlFill,
                                        alignment: Alignment.center,
                                        child: Icon(
                                          Icons.add_a_photo_outlined,
                                          size: 22,
                                          color: SqColors.inkMuted,
                                        ),
                                      ),
                              ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: TextFormField(
                                controller: _nameCtrl,
                                onChanged: (_) => setState(() {}),
                                textInputAction: TextInputAction.next,
                                decoration: InputDecoration(
                                  hintText:
                                      sw ? 'Jina la bidhaa *' : 'Item name *',
                                ),
                                validator: (v) => (v ?? '').trim().isEmpty
                                    ? (sw ? 'Weka jina' : 'Name is required')
                                    : null,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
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
                        const SizedBox(height: 14),
                        TextFormField(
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
                      ],
                    ),
                  ),

                  // Section 2: Pricing & Units
                  SqSectionHeader(
                    title: sw ? 'BEI NA VIPIMO' : 'PRICING & UNITS',
                    subtleBackground: true,
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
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
                                final exp = double.tryParse(
                                      _expectedSalesCtrl.text
                                          .trim()
                                          .replaceAll(',', ''),
                                    ) ??
                                    0;
                                if (!_isEdit && !_stockManuallyEdited) {
                                  _stockCtrl.text = exp > 0
                                      ? exp.toStringAsFixed(0)
                                      : '0';
                                }
                                _trackStock = exp > 0;
                              }
                            });
                          },
                        ),
                        const SizedBox(height: 14),
                        if (_sellingMode == ProductSellingMode.amount) ...[
                          Text(
                            sw
                                ? 'Inafaa kwa pipi, mafuta ya ndoo, karanga au vitu visivyohesabika mojamoja.'
                                : 'Best for loose sweets, scoop cooking oil, or uncounted bulk items.',
                            style: SqText.caption,
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(
                                child: TextFormField(
                                  controller: _costCtrl,
                                  onChanged: (_) => setState(() {}),
                                  keyboardType:
                                      const TextInputType.numberWithOptions(
                                          decimal: true),
                                  style: SqText.rowAmount,
                                  decoration: InputDecoration(
                                    labelText: sw
                                        ? 'Gharama ya mzigo (ndoo/kopo)'
                                        : 'Batch cost (bucket/jar)',
                                    prefixText: '$currency ',
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: TextFormField(
                                  controller: _expectedSalesCtrl,
                                  onChanged: (v) {
                                    final exp = double.tryParse(
                                          v.trim().replaceAll(',', ''),
                                        ) ??
                                        0;
                                    setState(() {
                                      if (!_isEdit && !_stockManuallyEdited) {
                                        _stockCtrl.text = exp > 0
                                            ? exp.toStringAsFixed(0)
                                            : '0';
                                        _trackStock = exp > 0;
                                      }
                                    });
                                  },
                                  keyboardType:
                                      const TextInputType.numberWithOptions(
                                          decimal: true),
                                  style: SqText.rowAmount,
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
                          Builder(
                            builder: (_) {
                              final batchCost = double.tryParse(
                                    _costCtrl.text.trim().replaceAll(',', ''),
                                  ) ??
                                  0;
                              final expected = double.tryParse(
                                    _expectedSalesCtrl.text
                                        .trim()
                                        .replaceAll(',', ''),
                                  ) ??
                                  0;
                              return Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  if (batchCost > 0) ...[
                                    const SizedBox(height: 10),
                                    Wrap(
                                      spacing: 8,
                                      runSpacing: 8,
                                      children: [
                                        for (final pct in const [15, 20, 25, 30])
                                          SqFilterChip(
                                            label: '+$pct% ${sw ? 'faida' : 'margin'}',
                                            selected: expected > 0 &&
                                                ((expected - batchCost) /
                                                                expected *
                                                                100 -
                                                            pct)
                                                        .abs() <
                                                    1.0,
                                            onTap: () {
                                              final target =
                                                  (batchCost / (1 - pct / 100))
                                                      .roundToDouble();
                                              setState(() {
                                                _expectedSalesCtrl.text =
                                                    target.toStringAsFixed(0);
                                                if (!_isEdit &&
                                                    !_stockManuallyEdited) {
                                                  _stockCtrl.text =
                                                      target.toStringAsFixed(0);
                                                  _trackStock = true;
                                                }
                                              });
                                            },
                                          ),
                                        SqFilterChip(
                                          label: sw ? 'Sijui bado' : 'Not sure',
                                          selected: expected <= 0,
                                          onTap: () => setState(() {
                                            _expectedSalesCtrl.clear();
                                            if (!_isEdit &&
                                                !_stockManuallyEdited) {
                                              _stockCtrl.text = '0';
                                              _trackStock = false;
                                            }
                                          }),
                                        ),
                                      ],
                                    ),
                                  ],
                                  if (batchCost > 0 && expected > 0) ...[
                                    const SizedBox(height: 8),
                                    Builder(
                                      builder: (_) {
                                        final ratio = (batchCost / expected) * 100;
                                        final profit = expected - batchCost;
                                        final marginPct =
                                            ((profit / expected) * 100)
                                                .clamp(-999.0, 100.0);
                                        return Text(
                                          sw
                                              ? 'Mtaji: ${ratio.toStringAsFixed(0)}% · Faida: ${formatMoney(profit, currency)} (${marginPct.toStringAsFixed(0)}%)'
                                              : 'Cost ratio: ${ratio.toStringAsFixed(0)}% · Est. profit: ${formatMoney(profit, currency)} (${marginPct.toStringAsFixed(0)}%)',
                                          style: SqText.caption.copyWith(
                                            color: profit >= 0
                                                ? SqColors.inkMuted
                                                : SqColors.negativeFg,
                                          ),
                                        );
                                      },
                                    ),
                                  ],
                                ],
                              );
                            },
                          ),
                          const SizedBox(height: 14),
                          TextFormField(
                            controller: _amountPresetsCtrl,
                            decoration: InputDecoration(
                              labelText: sw
                                  ? 'Vitufe vya haraka ($currency)'
                                  : 'Quick amount buttons ($currency)',
                              hintText: '50, 100, 200, 300, 500, 1000',
                            ),
                          ),
                        ] else ...[
                          Row(
                            children: [
                              Expanded(
                                child: TextFormField(
                                  controller: _sellCtrl,
                                  onChanged: (_) => setState(() {}),
                                  keyboardType:
                                      const TextInputType.numberWithOptions(
                                          decimal: true),
                                  style: SqText.rowAmount,
                                  decoration: InputDecoration(
                                    labelText: _sellingMode ==
                                            ProductSellingMode.measured
                                        ? (sw
                                            ? 'Bei kwa 1 $_unit *'
                                            : 'Price per $_unit *')
                                        : (sw ? 'Bei ya kuuza *' : 'Price *'),
                                    prefixText: '$currency ',
                                  ),
                                  validator: (v) {
                                    if (_sellingMode ==
                                        ProductSellingMode.amount) {
                                      return null;
                                    }
                                    final n = double.tryParse(
                                        (v ?? '').trim().replaceAll(',', ''));
                                    if (n == null || n < 0) {
                                      return sw
                                          ? 'Weka bei'
                                          : 'Enter valid price';
                                    }
                                    return null;
                                  },
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: TextFormField(
                                  controller: _costCtrl,
                                  onChanged: (_) => setState(() {}),
                                  keyboardType:
                                      const TextInputType.numberWithOptions(
                                          decimal: true),
                                  style: SqText.rowAmount,
                                  decoration: InputDecoration(
                                    labelText: sw
                                        ? 'Bei ya kununua'
                                        : 'Unit cost',
                                    prefixText: '$currency ',
                                  ),
                                ),
                              ),
                            ],
                          ),
                          Builder(
                            builder: (_) {
                              final sell = double.tryParse(
                                    _sellCtrl.text.trim().replaceAll(',', ''),
                                  ) ??
                                  0;
                              final cost = double.tryParse(
                                    _costCtrl.text.trim().replaceAll(',', ''),
                                  ) ??
                                  0;
                              if (sell <= 0 || cost <= 0) {
                                return const SizedBox.shrink();
                              }
                              final profit = sell - cost;
                              final margin =
                                  sell > 0 ? (profit / sell) * 100 : 0.0;
                              return Padding(
                                padding: const EdgeInsets.only(top: 8),
                                child: Text(
                                  '${sw ? 'Faida' : 'Margin'}: ${formatMoney(profit, currency)} (${margin.toStringAsFixed(0)}%)',
                                  style: SqText.caption.copyWith(
                                    color: profit >= 0
                                        ? SqColors.inkMuted
                                        : SqColors.negativeFg,
                                  ),
                                ),
                              );
                            },
                          ),
                          const SizedBox(height: 10),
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
                                color: SqColors.surface,
                                borderRadius:
                                    BorderRadius.circular(SqRadius.md),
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
                                          onChanged: (_) => setState(() {}),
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
                                            final packUnits = double.tryParse(
                                                  v.trim().replaceAll(',', ''),
                                                ) ??
                                                0;
                                            setState(() {
                                              if (!_isEdit &&
                                                  !_stockManuallyEdited &&
                                                  packUnits > 0) {
                                                _stockCtrl.text =
                                                    formatQuantity(packUnits);
                                              }
                                            });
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
                                          onPressed: () => _applyBulkCostToUnit(
                                            alsoSetStock: false,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: SqPrimaryPillButton(
                                          height: 38,
                                          label: sw
                                              ? 'Weka bei + stoo'
                                              : 'Set cost + stock',
                                          onPressed: () => _applyBulkCostToUnit(
                                            alsoSetStock: true,
                                          ),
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
                      onChanged: (v) => setState(() => _allowFractional = v),
                    ),
                  ],
                  SqSwitchRow(
                    title: sw
                        ? 'Weka kwenye Vipendwa'
                        : 'Pin to Checkout Favorites',
                    value: _pinFavorite,
                    showDivider: false,
                    onChanged: (v) => setState(() => _pinFavorite = v),
                  ),

                  // Section 3: Inventory / Stock
                  SqSectionHeader(
                    title: sw ? 'STOO' : 'INVENTORY',
                    subtleBackground: true,
                  ),
                  if (_sellingMode == ProductSellingMode.amount)
                    SqSwitchRow(
                      title: sw
                          ? 'Fuatilia salio la mauzo ya mzigo'
                          : 'Track remaining batch sales pool',
                      subtitle: sw
                          ? 'Haiuzuii kuuza; inakukumbusha ndoo/kopo linapoisha'
                          : 'Never blocks sales; alerts when batch estimate runs low',
                      value: _trackStock,
                      showDivider: _trackStock,
                      onChanged: (v) => setState(() => _trackStock = v),
                    ),
                  if (_sellingMode != ProductSellingMode.amount || _trackStock)
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: Row(
                        children: [
                          Expanded(
                            child: TextFormField(
                              controller: _stockCtrl,
                              onChanged: (_) => _stockManuallyEdited = true,
                              keyboardType: (_allowFractional ||
                                      _sellingMode == ProductSellingMode.amount)
                                  ? const TextInputType.numberWithOptions(
                                      decimal: true)
                                  : TextInputType.number,
                              style: SqText.rowAmount,
                              decoration: InputDecoration(
                                labelText: _sellingMode ==
                                        ProductSellingMode.amount
                                    ? (sw
                                        ? 'Thamani ya mauzo iliyobaki'
                                        : 'Remaining sales pool')
                                    : (sw ? 'Idadi stoo' : 'Stock on hand'),
                                prefixText:
                                    _sellingMode == ProductSellingMode.amount
                                        ? '$currency '
                                        : null,
                                suffixText:
                                    _sellingMode == ProductSellingMode.amount
                                        ? null
                                        : _unit,
                              ),
                            ),
                          ),
                          if (_isEdit) ...[
                            const SizedBox(width: 10),
                            SqSecondaryPillButton(
                              height: 46,
                              label: _sellingMode == ProductSellingMode.amount
                                  ? (sw ? 'Imeisha' : 'Empty')
                                  : (sw ? 'Rekebisha' : 'Adjust stock'),
                              onPressed: () async {
                                if (_sellingMode == ProductSellingMode.amount) {
                                  setState(() {
                                    _stockCtrl.text = '0';
                                    _stockManuallyEdited = true;
                                  });
                                  return;
                                }
                                final next = await SquareManageStockSheet.show(
                                  context,
                                  product: widget.existing!,
                                );
                                if (next != null && mounted) {
                                  setState(() {
                                    _stockCtrl.text = formatQuantity(next);
                                    _stockManuallyEdited = true;
                                  });
                                }
                              },
                            ),
                          ],
                        ],
                      ),
                    ),

                  // Section 4: Expiry Date Tracking (Optional)
                  SqSectionHeader(
                    title: sw
                        ? 'MUDA WA MATUMIZI (HIARI)'
                        : 'EXPIRY TRACKING (OPTIONAL)',
                    subtleBackground: true,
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
                      padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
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

                  if (_isEdit) ...[
                    const SizedBox(height: 20),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: SqSecondaryPillButton(
                        label: sw ? 'Futa bidhaa' : 'Delete item',
                        destructive: true,
                        onPressed: _delete,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
