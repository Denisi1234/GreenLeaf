import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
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
  late final TextEditingController _packNameCtrl;
  late final TextEditingController _packSizeCtrl;

  String _category = 'General';
  String _unit = 'Pcs';
  bool _allowFractional = false;
  bool _taxExempt = false;
  bool _pinFavorite = false;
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
    _sellCtrl = TextEditingController(
      text: e != null ? e.sellingPrice.toStringAsFixed(0) : '',
    );
    _costCtrl = TextEditingController(
      text: e != null ? e.purchasePrice.toStringAsFixed(0) : '',
    );
    _stockCtrl = TextEditingController(
      text: e != null ? formatQuantity(e.stockCount) : '1',
    );
    _packNameCtrl = TextEditingController(text: e?.packName ?? '');
    _packSizeCtrl = TextEditingController(
      text: e?.packSize != null && e!.packSize! > 0
          ? formatQuantity(e.packSize!)
          : '',
    );
    _unit = (e?.unit.trim().isNotEmpty ?? false) ? e!.unit.trim() : 'Pcs';
    _allowFractional = e?.allowFractional ?? false;
    _taxExempt = e?.categoryData['taxExempt'] == true;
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
    _packNameCtrl.dispose();
    _packSizeCtrl.dispose();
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

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    final store = context.read<PosLocalStore>();
    final sell =
        double.tryParse(_sellCtrl.text.trim().replaceAll(',', '')) ?? 0;
    final cost =
        double.tryParse(_costCtrl.text.trim().replaceAll(',', '')) ?? 0;
    final stock = roundQuantity(
      (double.tryParse(_stockCtrl.text.trim().replaceAll(',', '')) ?? 0)
          .clamp(0, 1e12),
    );
    final threshold = store.storePreferences.lowStockThreshold;
    final state = stock <= 0
        ? InventoryStockState.outOfStock
        : stock <= threshold
            ? InventoryStockState.lowStock
            : InventoryStockState.inStock;
    final code = _codeCtrl.text.trim().isEmpty
        ? widget.nextCode
        : _codeCtrl.text.trim();
    final rawPackSize = double.tryParse(
      _packSizeCtrl.text.trim().replaceAll(',', ''),
    );
    final hasPack = rawPackSize != null && rawPackSize > 1;
    final packName = hasPack
        ? (_packNameCtrl.text.trim().isNotEmpty
            ? _packNameCtrl.text.trim()
            : 'Pack')
        : null;
    final savedCode = widget.existing?.code ?? code;

    final nextCategoryData = <String, dynamic>{
      ...?widget.existing?.categoryData,
      'barcode': code,
      'taxExempt': _taxExempt,
    };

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
      unit: _unit,
      allowFractional: _allowFractional,
      packName: packName,
      packSize: hasPack ? roundQuantity(rawPackSize) : null,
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
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(sw ? 'Futa bidhaa?' : 'Delete item?'),
        content: Text(
          sw
              ? 'Una uhakika unataka kufuta "${e.name}"?'
              : 'Remove "${e.name}" from your items library?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(sw ? 'Ghairi' : 'Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(
              sw ? 'Futa' : 'Delete',
              style: TextStyle(color: SqColors.negativeFg),
            ),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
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
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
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
                                  labelText: sw ? 'Bei ya kuuza *' : 'Price *',
                                  prefixText: '$currency ',
                                ),
                                validator: (v) {
                                  final n = double.tryParse(
                                      (v ?? '').trim().replaceAll(',', ''));
                                  if (n == null || n < 0) {
                                    return sw ? 'Weka bei' : 'Enter valid price';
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
                                  labelText:
                                      sw ? 'Bei ya kununua' : 'Unit cost',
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
                      ],
                    ),
                  ),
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
                  SqSwitchRow(
                    title: sw ? 'Bidhaa haina kodi' : 'Tax-exempt item',
                    subtitle: sw
                        ? 'Usiongeze VAT kwenye bidhaa hii'
                        : 'Exclude from automatic tax',
                    value: _taxExempt,
                    onChanged: (v) => setState(() => _taxExempt = v),
                  ),
                  SqSwitchRow(
                    title: sw
                        ? 'Weka kwenye Vipendwa'
                        : 'Pin to Checkout Favorites',
                    value: _pinFavorite,
                    showDivider: false,
                    onChanged: (v) => setState(() => _pinFavorite = v),
                  ),

                  // Section 2B: Bulk Pack / Wholesale Selling
                  SqSectionHeader(
                    title: sw
                        ? 'KIFURUSHI / KATONI (HIARI)'
                        : 'BULK PACK / CARTON (OPTIONAL)',
                    subtleBackground: true,
                    trailingWidget: (_packNameCtrl.text.isNotEmpty ||
                            _packSizeCtrl.text.isNotEmpty)
                        ? GestureDetector(
                            onTap: () => setState(() {
                              _packNameCtrl.clear();
                              _packSizeCtrl.clear();
                            }),
                            child: Text(
                              sw ? 'Ondoa' : 'Clear',
                              style: SqText.caption.copyWith(
                                color: SqColors.negativeFg,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          )
                        : null,
                  ),
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      children: [
                        Expanded(
                          flex: 3,
                          child: TextFormField(
                            controller: _packNameCtrl,
                            onChanged: (_) => setState(() {}),
                            decoration: InputDecoration(
                              labelText: sw ? 'Jina la pakiti' : 'Pack name',
                              hintText: sw ? 'mf. Katoni' : 'e.g. Carton',
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          flex: 2,
                          child: TextFormField(
                            controller: _packSizeCtrl,
                            onChanged: (_) => setState(() {}),
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            style: SqText.rowAmount,
                            decoration: InputDecoration(
                              labelText: sw ? 'Idadi ndani' : 'Units / pack',
                              hintText: '12',
                              suffixText: _unit,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  // Section 3: Inventory / Stock
                  SqSectionHeader(
                    title: sw ? 'STOO' : 'INVENTORY',
                    subtleBackground: true,
                  ),
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: _stockCtrl,
                            keyboardType: _allowFractional
                                ? const TextInputType.numberWithOptions(
                                    decimal: true)
                                : TextInputType.number,
                            style: SqText.rowAmount,
                            decoration: InputDecoration(
                              labelText:
                                  sw ? 'Idadi stoo' : 'Stock on hand',
                              suffixText: _unit,
                            ),
                          ),
                        ),
                        if (_isEdit) ...[
                          const SizedBox(width: 10),
                          SqSecondaryPillButton(
                            height: 46,
                            label: sw ? 'Rekebisha' : 'Adjust stock',
                            onPressed: () async {
                              final next = await SquareManageStockSheet.show(
                                context,
                                product: widget.existing!,
                              );
                              if (next != null && mounted) {
                                setState(() =>
                                    _stockCtrl.text = formatQuantity(next));
                              }
                            },
                          ),
                        ],
                      ],
                    ),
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
        ],
      ),
    );
  }
}
