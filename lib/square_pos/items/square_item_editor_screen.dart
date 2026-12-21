import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';

import '../../service/pos_local_store.dart';
import '../../ui/models/product_item.dart';
import '../../ui/products/inventory_product_item.dart';
import '../../ui/widgets/app_image.dart';
import '../../utils/currency_formatter.dart';
import '../../utils/quantity_formatter.dart';
import '../core/square_core.dart';
import 'square_item_advanced_screen.dart';
import 'square_manage_stock_sheet.dart';

/// Clean, ultra-simple Create / Edit Item screen tailored for everyday small
/// dukas while delegating complex configuration (barcode, measured/by-amount
/// selling modes, bulk pack calculator, expiry alerts, online visibility) to
/// the dedicated supporting screen (`SquareItemAdvancedScreen`).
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
  late final TextEditingController _sellCtrl;
  late final TextEditingController _costCtrl;
  late final TextEditingController _stockCtrl;

  String _code = '';
  String _category = 'General';
  String _unit = 'Pcs';
  ProductSellingMode _sellingMode = ProductSellingMode.unit;
  bool _allowFractional = false;
  bool _trackStock = true;
  bool _stockManuallyEdited = false;
  bool _listedOnline = true;
  bool _trackExpiry = false;
  DateTime? _expiryDate;
  int _expiryAlertDays = 30;
  double _expectedSales = 0;
  String _amountPresetsText = '';
  String? _imagePath;
  List<String> _categories = const ['General'];

  bool get _isEdit => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    final store = context.read<PosLocalStore>();
    final sw = store.languageCode == 'sw';
    final preset = store.businessPreset;

    _nameCtrl = TextEditingController(text: e?.name ?? '');
    _code = e?.code ?? widget.nextCode;
    _unit = (e?.unit.trim().isNotEmpty ?? false)
        ? e!.unit.trim()
        : preset.preferredUnits.first;
    _allowFractional = e?.allowFractional ?? false;
    _sellingMode = e?.effectiveSellingMode ?? ProductSellingMode.unit;
    _trackStock = e?.trackStock ?? preset.defaultTrackStock;
    _listedOnline = e?.isListedOnline ?? true;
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
    _expectedSales = e != null && e.isAmountOnly
        ? (e.sellingPrice > 0
            ? e.sellingPrice
            : (e.purchasePrice > 0 && (e.effectiveCostRatio ?? 0) > 0
                ? e.purchasePrice / e.effectiveCostRatio!
                : 0.0))
        : 0.0;
    final initPresets = (e?.amountPresets.isNotEmpty ?? false)
        ? e!.amountPresets
        : kDefaultAmountPresets;
    _amountPresetsText =
        initPresets.map((v) => v.toStringAsFixed(0)).join(', ');
    _stockManuallyEdited = e != null;
    _imagePath = e?.imagePath;

    final found = <String>{
      'General',
      ...preset.categories(sw),
      ...store.inventory
          .map((i) => i.category.trim())
          .where((c) => c.isNotEmpty),
      if (e != null && e.category.trim().isNotEmpty) e.category.trim(),
    }.toList();
    _categories = found;
    _category = (e != null && e.category.trim().isNotEmpty)
        ? e.category.trim()
        : found.first;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _sellCtrl.dispose();
    _costCtrl.dispose();
    _stockCtrl.dispose();
    super.dispose();
  }

  List<double> _parseAmountPresets() {
    final values = <double>[];
    for (final token in _amountPresetsText.split(RegExp(r'[\s,;]+'))) {
      final n = double.tryParse(token.trim());
      if (n != null && n > 0 && !values.contains(n)) {
        values.add(n);
      }
    }
    return values.isEmpty ? kDefaultAmountPresets : values;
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
                leading:
                    Icon(SqIcons.delete, size: 20, color: SqColors.negativeFg),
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

  static const List<String> _quickUnits = <String>[
    'Pcs',
    'Kg',
    'g',
    'L',
    'mL',
    'm',
    'Box',
    'Pack',
  ];

  Future<void> _pickUnit(bool sw) async {
    final preset = context.read<PosLocalStore>().businessPreset;
    final units = <String>{
      ...preset.preferredUnits,
      ..._quickUnits,
      if (_unit.trim().isNotEmpty) _unit.trim(),
    }.toList();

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
                  for (var i = 0; i < units.length; i++)
                    SqRow(
                      title: units[i],
                      showDivider: i < units.length - 1,
                      trailing: _unit == units[i]
                          ? Icon(SqIcons.check, size: 20, color: SqColors.ink)
                          : null,
                      onTap: () {
                        final u = units[i];
                        final isWhole =
                            u == 'Pcs' || u == 'Box' || u == 'Pack';
                        setState(() {
                          _unit = u;
                          _allowFractional = !isWhole;
                          _sellingMode = isWhole
                              ? ProductSellingMode.unit
                              : ProductSellingMode.measured;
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

  Future<void> _pickCategory(bool sw) async {
    final picked = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: SqColors.surface,
      builder: (sheetCtx) => SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SqModalHeader(
              title: sw ? 'Chagua kundi' : 'Category',
              actionLabel: sw ? '+ Jipya' : '+ New',
              onAction: () => Navigator.of(sheetCtx).pop('__new__'),
            ),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                children: [
                  for (var i = 0; i < _categories.length; i++)
                    SqRow(
                      title: _categories[i],
                      trailing: _category == _categories[i]
                          ? Icon(SqIcons.check, size: 20, color: SqColors.ink)
                          : null,
                      showDivider: i < _categories.length - 1,
                      onTap: () => Navigator.of(sheetCtx).pop(_categories[i]),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (picked == null || !mounted) return;
    if (picked == '__new__') {
      await _addCategory(sw);
      return;
    }
    setState(() => _category = picked);
  }

  Future<void> _addCategory(bool sw) async {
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

  Future<void> _openMoreOptions() async {
    final currentCost =
        double.tryParse(_costCtrl.text.trim().replaceAll(',', '')) ?? 0;
    final res = await Navigator.of(context).push<ItemAdvancedOptions>(
      MaterialPageRoute<ItemAdvancedOptions>(
        builder: (_) => SquareItemAdvancedScreen(
          initial: ItemAdvancedOptions(
            code: _code,
            category: _category,
            categories: _categories,
            sellingMode: _sellingMode,
            unit: _unit,
            allowFractional: _allowFractional,
            trackStock: _trackStock,
            listedOnline: _listedOnline,
            trackExpiry: _trackExpiry,
            expiryDate: _expiryDate,
            expiryAlertDays: _expiryAlertDays,
            purchasePrice: currentCost,
            expectedSales: _expectedSales,
            amountPresetsText: _amountPresetsText,
          ),
          isEdit: _isEdit,
          stockManuallyEdited: _stockManuallyEdited,
        ),
      ),
    );
    if (res == null || !mounted) return;
    setState(() {
      _code = res.code.isEmpty ? widget.nextCode : res.code;
      _category = res.category;
      _categories = res.categories;
      _sellingMode = res.sellingMode;
      _unit = res.unit;
      _allowFractional = res.allowFractional;
      _trackStock = res.trackStock;
      _listedOnline = res.listedOnline;
      _trackExpiry = res.trackExpiry;
      _expiryDate = res.expiryDate;
      _expiryAlertDays = res.expiryAlertDays;
      _expectedSales = res.expectedSales;
      _amountPresetsText = res.amountPresetsText;
      if (_sellingMode == ProductSellingMode.amount ||
          res.purchasePrice != currentCost) {
        _costCtrl.text =
            res.purchasePrice > 0 ? res.purchasePrice.toStringAsFixed(0) : '';
      }
      if (res.suggestedStockCount != null && res.suggestedStockCount! > 0) {
        _stockCtrl.text = formatQuantity(res.suggestedStockCount!);
      } else if (_sellingMode == ProductSellingMode.amount &&
          !_isEdit &&
          !_stockManuallyEdited &&
          res.expectedSales > 0) {
        _stockCtrl.text = res.expectedSales.toStringAsFixed(0);
      }
    });
  }

  String _moreOptionsSummary(bool sw) {
    final parts = <String>[];
    if (_code.trim().isNotEmpty && _code.trim() != widget.nextCode) {
      parts.add(_code.trim());
    }
    if (!_trackStock) {
      parts.add(sw ? 'Bila hesabu ya stoo' : 'No stock tracking');
    }
    if (_trackExpiry && _expiryDate != null) {
      parts.add('Exp ${DateFormat('MMM y').format(_expiryDate!)}');
    }
    if (parts.isEmpty) {
      return sw
          ? 'Barcode, hesabu ya stoo na tarehe ya kuisha'
          : 'Barcode, pack cost, stock & expiry';
    }
    return parts.join(' · ');
  }

  String _namePlaceholder(String presetId, bool sw) {
    switch (presetId) {
      case 'restaurant':
        return sw ? 'mf. Pilau Kuku' : 'e.g. Chicken Biryani';
      case 'pharmacy':
        return sw ? 'mf. Paracetamol 500mg' : 'e.g. Paracetamol 500mg';
      case 'salon':
        return sw ? 'mf. Kunyoa na Ndevu' : 'e.g. Haircut & Beard';
      case 'fashion':
        return sw ? 'mf. T-Shirt ya Pamba' : 'e.g. Cotton T-Shirt';
      case 'electronics':
        return sw ? 'mf. Chaja ya Type-C' : 'e.g. USB-C Fast Charger';
      case 'wholesale':
        return sw ? 'mf. Mafuta ya Korie 20L' : 'e.g. Cooking Oil 20L';
      default:
        return sw ? 'mf. Coca-Cola 500ml' : 'e.g. Coca-Cola 500ml';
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

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    final store = context.read<PosLocalStore>();
    final threshold = store.storePreferences.lowStockThreshold;
    final isAmountMode = _sellingMode == ProductSellingMode.amount;

    final rawCost =
        double.tryParse(_costCtrl.text.trim().replaceAll(',', '')) ?? 0;
    final rawSell =
        double.tryParse(_sellCtrl.text.trim().replaceAll(',', '')) ?? 0;
    final rawStock =
        double.tryParse(_stockCtrl.text.trim().replaceAll(',', '')) ?? 0;

    final double sell;
    final double cost;
    final double stock;
    final double? costRatio;
    final bool effectiveTrackStock;

    if (isAmountMode) {
      cost = rawCost.clamp(0.0, 1e12).toDouble();
      sell = _expectedSales.clamp(0.0, 1e12).toDouble();
      effectiveTrackStock = _trackStock && (rawStock > 0 || sell > 0);
      stock = effectiveTrackStock
          ? (rawStock > 0 ? rawStock : sell).clamp(0.0, 1e12).toDouble()
          : 0.0;
      costRatio = (cost > 0 && sell > 0) ? (cost / sell).clamp(0.01, 5.0) : null;
    } else {
      sell = rawSell.clamp(0.0, 1e12).toDouble();
      cost = rawCost.clamp(0.0, 1e12).toDouble();
      effectiveTrackStock = _trackStock;
      stock = effectiveTrackStock
          ? roundQuantity(rawStock.clamp(0.0, 1e12).toDouble())
          : 0.0;
      costRatio = null;
    }

    final InventoryStockState state;
    if (!effectiveTrackStock) {
      state = InventoryStockState.inStock;
    } else if (isAmountMode) {
      final lowCut = sell > 0 ? sell * 0.2 : 0;
      state = stock <= 0
          ? InventoryStockState.outOfStock
          : (lowCut > 0 && stock <= lowCut
              ? InventoryStockState.lowStock
              : InventoryStockState.inStock);
    } else {
      state = stock <= 0
          ? InventoryStockState.outOfStock
          : stock <= threshold
              ? InventoryStockState.lowStock
              : InventoryStockState.inStock;
    }

    final code = _code.trim().isEmpty ? widget.nextCode : _code.trim();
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
      'marketplace_listed': _listedOnline,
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

  @override
  Widget build(BuildContext context) {
    SqThemeScope.watch(context);
    final store = context.watch<PosLocalStore>();
    final sw = store.languageCode == 'sw';
    final currency = store.profile.currency;
    final preset = store.businessPreset;
    final isAmountMode = _sellingMode == ProductSellingMode.amount;
    final showInlineExpiry =
        preset.suggestExpiryTracking || (_trackExpiry && _expiryDate != null);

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
                padding: const EdgeInsets.only(bottom: 24),
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 18, 16, 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // 1. Photo + Item name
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
                                          context,
                                          _imagePath!,
                                        ),
                                        width: 56,
                                        height: 56,
                                        fit: BoxFit.cover,
                                        errorBuilder: (_, __, ___) =>
                                            SqMonogram(
                                          name: _nameCtrl.text.isEmpty
                                              ? 'It'
                                              : _nameCtrl.text,
                                          size: 56,
                                        ),
                                      )
                                    : Container(
                                        width: 56,
                                        height: 56,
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
                                autofocus: !_isEdit,
                                textCapitalization: TextCapitalization.words,
                                textInputAction: TextInputAction.next,
                                decoration: InputDecoration(
                                  labelText:
                                      sw ? 'Jina la bidhaa *' : 'Item name *',
                                  hintText: _namePlaceholder(preset.id, sw),
                                ),
                                validator: (v) {
                                  final trimmed = (v ?? '').trim();
                                  if (trimmed.isEmpty) {
                                    return sw ? 'Weka jina' : 'Name is required';
                                  }
                                  final dup = context
                                      .read<PosLocalStore>()
                                      .findProductByName(
                                        trimmed,
                                        excludeCode: widget.existing?.code,
                                      );
                                  if (dup != null) {
                                    return sw
                                        ? 'Bidhaa "${dup.name}" tayari ipo'
                                        : '"${dup.name}" already exists';
                                  }
                                  return null;
                                },
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),

                        // 2. Selling price & Stock on hand (side-by-side)
                        if (isAmountMode)
                          Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: SqColors.surfaceSubtle,
                              borderRadius: BorderRadius.circular(SqRadius.md),
                              border: Border.all(color: SqColors.border),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        sw
                                            ? 'Inauzwa kwa kiasi cha pesa'
                                            : 'Sold by cash amount',
                                        style: SqText.rowTitle.copyWith(
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        _expectedSales > 0
                                            ? '${sw ? 'Makadirio' : 'Est. batch'}: ${formatMoney(_expectedSales, currency)}'
                                            : (sw
                                                ? 'Weka bei wakati wa kuuza'
                                                : 'Enter amount at Checkout'),
                                        style: SqText.caption,
                                      ),
                                    ],
                                  ),
                                ),
                                TextButton(
                                  onPressed: _openMoreOptions,
                                  child: Text(sw ? 'Badili' : 'Edit'),
                                ),
                              ],
                            ),
                          )
                        else
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                flex: 3,
                                child: TextFormField(
                                  controller: _sellCtrl,
                                  keyboardType:
                                      const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                                  textInputAction: TextInputAction.next,
                                  style: SqText.rowAmount,
                                  decoration: InputDecoration(
                                    labelText: _sellingMode ==
                                            ProductSellingMode.measured
                                        ? (sw
                                            ? 'Bei kwa 1 $_unit *'
                                            : 'Price per $_unit *')
                                        : (sw
                                            ? 'Bei ya kuuza *'
                                            : 'Selling price *'),
                                    prefixText: '$currency ',
                                  ),
                                  validator: (v) {
                                    final n = double.tryParse(
                                      (v ?? '').trim().replaceAll(',', ''),
                                    );
                                    if (n == null || n < 0) {
                                      return sw
                                          ? 'Weka bei'
                                          : 'Enter valid price';
                                    }
                                    return null;
                                  },
                                ),
                              ),
                              if (_trackStock) ...[
                                const SizedBox(width: 12),
                                Expanded(
                                  flex: 2,
                                  child: TextFormField(
                                    controller: _stockCtrl,
                                    onChanged: (_) =>
                                        _stockManuallyEdited = true,
                                    keyboardType: _allowFractional
                                        ? const TextInputType.numberWithOptions(
                                            decimal: true,
                                          )
                                        : TextInputType.number,
                                    textInputAction: TextInputAction.next,
                                    style: SqText.rowAmount,
                                    decoration: InputDecoration(
                                      labelText:
                                          sw ? 'Idadi stoo' : 'Stock on hand',
                                      suffixText: _unit,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),

                        if (!isAmountMode && _isEdit && _trackStock) ...[
                          const SizedBox(height: 8),
                          Align(
                            alignment: Alignment.centerRight,
                            child: TextButton.icon(
                              onPressed: () async {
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
                              icon: const Icon(Icons.tune_rounded, size: 16),
                              label: Text(
                                sw ? 'Rekebisha stoo' : 'Adjust stock',
                              ),
                            ),
                          ),
                        ],

                        if (!isAmountMode) ...[
                          const SizedBox(height: 14),
                          // 3. Optional Buying Cost + whisper-quiet profit caption
                          TextFormField(
                            controller: _costCtrl,
                            keyboardType:
                                const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            textInputAction: TextInputAction.done,
                            style: SqText.rowAmount,
                            decoration: InputDecoration(
                              labelText: sw
                                  ? 'Bei ya kununua (hiari)'
                                  : 'Buying cost (optional)',
                              prefixText: '$currency ',
                            ),
                          ),
                          ListenableBuilder(
                            listenable: Listenable.merge([_sellCtrl, _costCtrl]),
                            builder: (context, _) {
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
                              final margin = (profit / sell) * 100;
                              return Padding(
                                padding: const EdgeInsets.only(top: 6),
                                child: Text(
                                  '${sw ? 'Faida' : 'Margin'}: ${formatMoney(profit, currency)} (${margin.toStringAsFixed(0)}%)',
                                  style: SqText.caption.copyWith(
                                    color: profit >= 0
                                        ? SqColors.positiveFg
                                        : SqColors.negativeFg,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              );
                            },
                          ),
                        ],
                      ],
                    ),
                  ),

                  Divider(height: 1, thickness: 1, color: SqColors.hairline),

                  // 4. Clean 1-tap Unit & Category selectors
                  if (!isAmountMode)
                    SqRow(
                      leading: Icon(
                        Icons.straighten_outlined,
                        size: 20,
                        color: SqColors.ink,
                      ),
                      title: sw ? 'Kipimo' : 'Unit',
                      trailing: Text(_unit, style: SqText.rowSubtitle),
                      showChevron: true,
                      onTap: () => _pickUnit(sw),
                    ),
                  SqRow(
                    leading: Icon(
                      Icons.folder_outlined,
                      size: 20,
                      color: SqColors.ink,
                    ),
                    title: sw ? 'Kundi' : 'Category',
                    trailing: Text(_category, style: SqText.rowSubtitle),
                    showChevron: true,
                    onTap: () => _pickCategory(sw),
                  ),

                  // Optional adaptive Expiry row (only for Pharmacy or when enabled)
                  if (showInlineExpiry)
                    SqRow(
                      leading: Icon(
                        Icons.event_outlined,
                        size: 20,
                        color: SqColors.ink,
                      ),
                      title: sw ? 'Tarehe ya kuisha muda' : 'Expiry date',
                      trailing: Text(
                        _expiryDate == null
                            ? (sw ? 'Hiari' : 'Optional')
                            : DateFormat('MMM d, y').format(_expiryDate!),
                        style: SqText.rowSubtitle,
                      ),
                      showChevron: true,
                      onTap: () => _pickExpiryDate(sw),
                    ),

                  // 5. Dedicated Supporting Screen for complex options
                  SqRow(
                    minHeight: 64,
                    leading: Icon(
                      Icons.tune_rounded,
                      size: 20,
                      color: SqColors.ink,
                    ),
                    title: sw ? 'Chaguo zaidi' : 'More options',
                    subtitle: _moreOptionsSummary(sw),
                    showChevron: true,
                    showDivider: false,
                    onTap: _openMoreOptions,
                  ),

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

          // Thumb-friendly primary Save button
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
                  label: _isEdit
                      ? (sw ? 'Hifadhi mabadiliko' : 'Save changes')
                      : (sw ? 'Hifadhi bidhaa' : 'Save item'),
                  onPressed: _save,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
