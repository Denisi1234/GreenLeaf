import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../service/barcode_scan_service.dart';
import '../../service/pos_local_store.dart';
import '../../ui/models/product_item.dart';
import '../../ui/products/inventory_product_item.dart';
import '../../ui/widgets/app_image.dart';
import '../../utils/currency_formatter.dart';
import '../../utils/quantity_formatter.dart';
import '../core/square_core.dart';
import 'square_item_editor_screen.dart';
import 'square_manage_stock_sheet.dart';

/// Brand-new 100% Square POS Mobile Items Library screen (Tab 3):
/// - SqTopBar: `Items` + solid `#000000` pill `Create item` + `•••` Sort/CSV menu
/// - Full-width `#F2F2F2` SqSearchField with barcode scan
/// - Horizontal SqFilterChip strip: All | Low stock | Out of stock | Category
/// - Edge-to-edge 64px hairline rows with 44x44 photo/monogram + tappable stock count
class SquareItemsScreen extends StatefulWidget {
  const SquareItemsScreen({super.key});

  @override
  State<SquareItemsScreen> createState() => _SquareItemsScreenState();
}

class _SquareItemsScreenState extends State<SquareItemsScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  String _query = '';
  String _stockFilter = 'all';
  String? _category;
  String _sort = 'az';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _openStockCountSheet(PosLocalStore store, bool sw) async {
    final items = List<InventoryProductItem>.from(store.inventory)
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    if (items.isEmpty) {
      showSqToast(
        context,
        sw ? 'Hakuna bidhaa za kuhesabu' : 'No items to count',
      );
      return;
    }
    final counted = <String, double>{};
    final searchCtrl = TextEditingController();
    String q = '';

    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: SqColors.surface,
      builder: (sheetCtx) => SqSheetScope(
        disposables: [searchCtrl],
        builder: (sheetCtx) => StatefulBuilder(
        builder: (sheetCtx, setSheet) {
          final visible = q.trim().isEmpty
              ? items
              : items.where((item) {
                  final needle = q.trim().toLowerCase();
                  final bc = item.categoryData['barcode']
                          ?.toString()
                          .toLowerCase() ??
                      '';
                  return item.name.toLowerCase().contains(needle) ||
                      item.code.toLowerCase().contains(needle) ||
                      bc.contains(needle);
                }).toList();
          final changedCount = counted.entries.where((e) {
            final match = items.firstWhere((i) => i.code == e.key);
            return (e.value - match.stockCount).abs() > 0.0001;
          }).length;

          return Padding(
            padding:
                EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(sheetCtx).bottom),
            child: SizedBox(
              height: MediaQuery.sizeOf(sheetCtx).height * 0.88,
              child: SafeArea(
                top: false,
                child: Column(
                  children: [
                    SqModalHeader(
                      title: sw ? 'Hesabu ya stoo' : 'Stock count',
                      subtitle: changedCount > 0
                          ? (sw
                              ? 'Mabadiliko $changedCount'
                              : '$changedCount adjustment${changedCount == 1 ? '' : 's'}')
                          : null,
                      actionLabel: changedCount > 0
                          ? (sw ? 'Hifadhi' : 'Apply')
                          : null,
                      onAction: changedCount > 0
                          ? () => Navigator.of(sheetCtx).pop(true)
                          : null,
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
                      child: SqSearchField(
                        controller: searchCtrl,
                        hintText: sw
                            ? 'Tafuta au skani bidhaa'
                            : 'Search or scan SKU',
                        onChanged: (v) => setSheet(() => q = v),
                        onClear: () => setSheet(() => q = ''),
                        onScanTap: () async {
                          final code =
                              await BarcodeScanService.instance.scan(sheetCtx);
                          if (code != null) {
                            searchCtrl.text = code;
                            setSheet(() => q = code);
                          }
                        },
                      ),
                    ),
                    Divider(height: 1, thickness: 1, color: SqColors.divider),
                    Expanded(
                      child: ListView.builder(
                        itemCount: visible.length,
                        itemBuilder: (_, index) {
                          final item = visible[index];
                          final current =
                              counted[item.code] ?? item.stockCount;
                          final delta = roundQuantity(current - item.stockCount);
                          final step = stepForUnit(
                            item.unit,
                            item.allowFractional,
                          );
                          return Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 10,
                            ),
                            decoration: BoxDecoration(
                              border: Border(
                                bottom: BorderSide(color: SqColors.hairline),
                              ),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(item.name, style: SqText.rowTitle),
                                      const SizedBox(height: 2),
                                      Text(
                                        '${sw ? 'Mfumo' : 'Expected'}: ${formatStockWithUnit(item.stockCount, item.unit)}'
                                        '${delta.abs() > 0.0001 ? ' (${delta > 0 ? '+' : ''}${formatQuantity(delta)})' : ''}',
                                        style: SqText.rowSubtitle.copyWith(
                                          color: delta.abs() > 0.0001
                                              ? (delta > 0
                                                  ? SqColors.positiveFg
                                                  : SqColors.negativeFg)
                                              : SqColors.inkMuted,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                SqCircleButton(
                                  size: 32,
                                  iconSize: 16,
                                  icon: SqIcons.remove,
                                  onTap: current > 0
                                      ? () => setSheet(() {
                                            counted[item.code] = roundQuantity(
                                              (current - step)
                                                  .clamp(0.0, 1e12)
                                                  .toDouble(),
                                            );
                                          })
                                      : null,
                                ),
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                  ),
                                  child: Text(
                                    formatQuantity(current),
                                    style: SqText.rowAmount,
                                  ),
                                ),
                                SqCircleButton(
                                  size: 32,
                                  iconSize: 16,
                                  icon: SqIcons.add,
                                  onTap: () => setSheet(() {
                                    counted[item.code] =
                                        roundQuantity(current + step);
                                  }),
                                ),
                              ],
                            ),
                          );
                        },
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

    if (saved == true && mounted) {
      final deltas = <String, num>{};
      for (final entry in counted.entries) {
        final match = items.firstWhere((i) => i.code == entry.key);
        final diff = roundQuantity(entry.value - match.stockCount);
        if (diff.abs() > 0.0001) {
          deltas[entry.key] = diff;
        }
      }
      if (deltas.isNotEmpty) {
        await store.applyInventoryAdjustments(deltas);
        if (mounted) {
          showSqToast(
            context,
            sw
                ? 'Stoo ya bidhaa ${deltas.length} imesasishwa'
                : 'Updated stock for ${deltas.length} item${deltas.length == 1 ? '' : 's'}',
          );
        }
      }
    }
  }

  Future<void> _openCategoryManager(PosLocalStore store, bool sw) async {
    final cats = store.inventory
        .map((e) => e.category.trim())
        .where((c) => c.isNotEmpty)
        .toSet()
        .toList()
      ..sort();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: SqColors.surface,
      builder: (sheetCtx) => ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(sheetCtx).height * 0.78,
        ),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SqModalHeader(
                title: sw ? 'Makundi ya bidhaa' : 'Categories',
              ),
              Flexible(
                child: cats.isEmpty
                    ? Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(
                          sw ? 'Hakuna makundi bado' : 'No categories yet',
                          style: SqText.rowSubtitle,
                        ),
                      )
                    : ListView.builder(
                        shrinkWrap: true,
                        itemCount: cats.length,
                        itemBuilder: (_, idx) {
                          final cat = cats[idx];
                          final count = store.inventory
                              .where((i) => i.category.trim() == cat)
                              .length;
                          return SqRow(
                            title: cat,
                            subtitle:
                                '$count ${sw ? 'bidhaa' : (count == 1 ? 'item' : 'items')}',
                            trailingText: sw ? 'Badili jina' : 'Rename',
                            showChevron: true,
                            onTap: () async {
                              final renamed = await showSqTextInputSheet(
                                sheetCtx,
                                title: sw
                                    ? 'Badili jina la kundi'
                                    : 'Rename category',
                                label: sw ? 'Jina jipya' : 'New name',
                                initialValue: cat,
                                saveLabel: sw ? 'Hifadhi' : 'Save',
                                cancelLabel: sw ? 'Ghairi' : 'Cancel',
                              );
                              if (renamed != null &&
                                  renamed.isNotEmpty &&
                                  renamed != cat) {
                                final matching = store.inventory
                                    .where((i) => i.category.trim() == cat)
                                    .toList();
                                for (final item in matching) {
                                  await store.updateProduct(
                                    item.copyWith(category: renamed),
                                  );
                                }
                                if (sheetCtx.mounted) {
                                  Navigator.of(sheetCtx).pop();
                                }
                                if (mounted) {
                                  if (_category == cat) {
                                    setState(() => _category = renamed);
                                  }
                                  showSqToast(
                                    context,
                                    sw
                                        ? 'Kundi limebadilishwa kuwa $renamed'
                                        : 'Renamed to $renamed',
                                  );
                                }
                              }
                            },
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _exportCsv(List<InventoryProductItem> items) async {
    final buf = StringBuffer()
      ..writeln(
          'Code,Name,Category,CostPrice,SalePrice,Quantity,Unit,AllowFractional,PackName,PackSize,PackPrice,SellingMode,ExpiryDate');
    for (final item in items) {
      final exp = item.effectiveExpiryDate != null
          ? formatExpiryDateIso(item.effectiveExpiryDate!)
          : '';
      buf.writeln(
        '"${item.code}","${item.name.replaceAll('"', '""')}","${item.category}",${item.purchasePrice},${item.sellingPrice},${formatQuantity(item.stockCount)},"${item.unit}",${item.allowFractional},"${item.packName ?? ''}",${item.packSize != null ? formatQuantity(item.packSize!) : ''},${item.packPrice ?? ''},"${item.effectiveSellingMode.wireValue}","$exp"',
      );
    }
    final fileName =
        'inventory_export_${DateTime.now().toIso8601String().substring(0, 10)}.csv';
    await SharePlus.instance.share(
      ShareParams(
        files: [
          XFile.fromData(
            Uint8List.fromList(utf8.encode(buf.toString())),
            mimeType: 'text/csv',
          ),
        ],
        fileNameOverrides: [fileName],
      ),
    );
  }

  Future<int> _showImportCsvSheet(PosLocalStore store, bool sw) async {
    final ctrl = TextEditingController();
    final raw = await showModalBottomSheet<String>(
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
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SqModalHeader(
                  title: sw ? 'Ingiza bidhaa (CSV)' : 'Import CSV items',
                  actionLabel: sw ? 'Ingiza' : 'Import',
                  onAction: () => Navigator.of(ctx).pop(ctrl.text),
                ),
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        sw
                            ? 'Muundo: Jina, Kundi, Bei ya kununua, Bei ya kuuza, Stoo'
                            : 'Format: Name, Category, Cost, Price, Stock (one per line)',
                        style: SqText.rowSubtitle,
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: ctrl,
                        maxLines: 6,
                        autofocus: true,
                        decoration: const InputDecoration(
                          hintText: 'Sugar 1kg, Groceries, 2500, 3200, 40',
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (raw == null || raw.trim().isEmpty) return 0;

    var added = 0;
    final threshold = store.storePreferences.lowStockThreshold;
    for (final line in raw.split('\n')) {
      final parts = line.split(',').map((s) => s.trim()).toList();
      if (parts.isEmpty || parts.first.isEmpty) continue;
      final name = parts[0];
      final category =
          parts.length > 1 && parts[1].isNotEmpty ? parts[1] : 'General';
      final cost = parts.length > 2 ? (double.tryParse(parts[2]) ?? 0) : 0.0;
      final price = parts.length > 3 ? (double.tryParse(parts[3]) ?? 0) : 0.0;
      final stock = parts.length > 4 ? (double.tryParse(parts[4]) ?? 0) : 0.0;
      if (price < 0) continue;
      final state = stock <= 0
          ? InventoryStockState.outOfStock
          : stock <= threshold
              ? InventoryStockState.lowStock
              : InventoryStockState.inStock;
      await store.addProduct(
        InventoryProductItem(
          code: store.nextAutoProductCode(),
          name: name,
          category: category,
          purchasePrice: cost,
          sellingPrice: price,
          stockCount: stock,
          stockState: state,
          artType: ProductArtType.coke,
        ),
      );
      added++;
    }
    return added;
  }

  Future<void> _openCreate() async {
    final store = context.read<PosLocalStore>();
    final sw = store.languageCode == 'sw';
    if (!store.hasPermission('Manage Inventory')) {
      showSqToast(
        context,
        sw ? 'Huna ruhusa ya kusimamia stoo' : 'Inventory permission required',
        isError: true,
      );
      return;
    }
    final nextCode = store.nextAutoProductCode();
    final created = await Navigator.of(context).push<InventoryProductItem>(
      MaterialPageRoute<InventoryProductItem>(
        builder: (_) => SquareItemEditorScreen(nextCode: nextCode),
      ),
    );
    if (created == null || !mounted) return;
    try {
      await store.addProduct(created);
      if (mounted) {
        showSqToast(
          context,
          sw ? '${created.name} imeongezwa' : 'Created ${created.name}',
        );
      }
    } catch (e) {
      if (mounted) showSqToast(context, e.toString(), isError: true);
    }
  }

  Future<void> _openEdit(InventoryProductItem item) async {
    final store = context.read<PosLocalStore>();
    final sw = store.languageCode == 'sw';
    if (!store.hasPermission('Manage Inventory')) return;
    final updated = await Navigator.of(context).push<InventoryProductItem>(
      MaterialPageRoute<InventoryProductItem>(
        builder: (_) => SquareItemEditorScreen(
          nextCode: item.code,
          existing: item,
        ),
      ),
    );
    if (updated == null || !mounted) return;
    try {
      await store.updateProduct(updated);
      if (mounted) {
        showSqToast(
          context,
          sw ? '${updated.name} imesasishwa' : 'Updated ${updated.name}',
        );
      }
    } catch (e) {
      if (mounted) showSqToast(context, e.toString(), isError: true);
    }
  }

  Future<void> _adjustStock(InventoryProductItem item) async {
    final store = context.read<PosLocalStore>();
    if (!store.hasPermission('Manage Inventory')) return;
    final res =
        await SquareManageStockSheet.showWithReason(context, product: item);
    if (res == null || !mounted) return;
    final next = res.nextStock;
    final threshold = store.storePreferences.lowStockThreshold;
    final state = next <= 0
        ? InventoryStockState.outOfStock
        : next <= threshold
            ? InventoryStockState.lowStock
            : InventoryStockState.inStock;
    await store.updateProduct(item.copyWith(stockCount: next, stockState: state));
    await store.recordAuditEvent(
      module: AuditModule.inventory,
      action: 'inventory.stock_adjusted',
      severity: (res.reasonId == 'damage' ||
              res.reasonId == 'loss' ||
              res.reasonId == 'theft')
          ? AuditSeverity.warning
          : AuditSeverity.info,
      entityType: 'Product',
      entityId: item.code,
      entityLabel: item.name,
      summary:
          'Adjusted ${item.name} stock (${res.reasonLabel}): ${formatQuantity(item.stockCount)} → ${formatQuantity(next)} ${item.unit}',
      beforeValues: {'Stock': formatStockWithUnit(item.stockCount, item.unit)},
      afterValues: {'Stock': formatStockWithUnit(next, item.unit)},
      metadata: {'Reason': res.reasonLabel, 'ReasonCode': res.reasonId},
    );
    if (mounted) {
      showSqToast(
        context,
        '${item.name}: ${formatStockWithUnit(next, item.unit)} (${res.reasonLabel})',
      );
    }
  }

  Future<void> _scanSearch() async {
    final scanned = await BarcodeScanService.instance.scan(context);
    if (scanned == null || !mounted) return;
    setState(() {
      _searchCtrl.text = scanned;
      _query = scanned;
    });
  }

  @override
  Widget build(BuildContext context) {
    SqThemeScope.watch(context);
    final store = context.watch<PosLocalStore>();
    final sw = store.languageCode == 'sw';
    final currency = store.profile.currency;
    final canManage = store.hasPermission('Manage Inventory');
    final threshold = store.storePreferences.lowStockThreshold;
    final inventory = store.inventory;

    final categories = inventory
        .map((e) => e.category.trim())
        .where((c) => c.isNotEmpty)
        .toSet()
        .toList()
      ..sort();

    final q = _query.trim().toLowerCase();
    final filtered = inventory.where((item) {
      final barcode =
          item.categoryData['barcode']?.toString().trim().toLowerCase() ?? '';
      final matchesQ = q.isEmpty ||
          item.name.toLowerCase().contains(q) ||
          item.code.toLowerCase().contains(q) ||
          barcode.contains(q) ||
          item.category.toLowerCase().contains(q);
      final matchesStock = switch (_stockFilter) {
        'low' => item.trackStock &&
            !item.isAmountOnly &&
            item.stockCount > 0 &&
            item.stockCount <= threshold,
        'out' => item.trackStock && item.stockCount <= 0,
        'hidden_online' => !item.isListedOnline,
        'expiring' => item.isExpiringSoon,
        'expired' => item.isExpired,
        _ => true,
      };
      final matchesCat = _category == null || item.category == _category;
      return matchesQ && matchesStock && matchesCat;
    }).toList();

    filtered.sort((a, b) => switch (_sort) {
          'low' => a.stockCount.compareTo(b.stockCount),
          'high' => b.stockCount.compareTo(a.stockCount),
          'expiry' => (a.effectiveExpiryDate ?? DateTime(9999))
              .compareTo(b.effectiveExpiryDate ?? DateTime(9999)),
          _ => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
        });

    final lowCount = inventory
        .where((i) =>
            i.trackStock &&
            !i.isAmountOnly &&
            i.stockCount > 0 &&
            i.stockCount <= threshold)
        .length;
    final outCount =
        inventory.where((i) => i.trackStock && i.stockCount <= 0).length;
    final hiddenOnlineCount = inventory.where((i) => !i.isListedOnline).length;
    final expiringCount = inventory.where((i) => i.isExpiringSoon).length;
    final expiredCount = inventory.where((i) => i.isExpired).length;

    return Scaffold(
      backgroundColor: SqColors.canvas,
      body: Column(
        children: [
          SqTopBar(
            title: sw ? 'Bidhaa' : 'Items',
            showDivider: false,
            actions: [
              if (canManage)
                FilledButton(
                  onPressed: _openCreate,
                  style: FilledButton.styleFrom(
                    backgroundColor: SqColors.primary,
                    foregroundColor: SqColors.onPrimary,
                    minimumSize: const Size(0, 36),
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    shape: const StadiumBorder(),
                    textStyle: SqText.button.copyWith(fontSize: 13),
                  ),
                  child: Text(sw ? 'Ongeza' : 'Create item'),
                ),
              const SizedBox(width: 8),
              SizedBox(
                width: 36,
                height: 36,
                child: Material(
                  color: SqColors.pillFill,
                  borderRadius: BorderRadius.circular(SqRadius.md),
                  clipBehavior: Clip.antiAlias,
                  child: PopupMenuButton<String>(
                    tooltip: sw ? 'Panga na hatua' : 'Sort & bulk actions',
                    padding: EdgeInsets.zero,
                    icon: Icon(SqIcons.overflow,
                        size: 19, color: SqColors.ink),
                    onSelected: (val) async {
                      if (val == 'az' ||
                          val == 'low' ||
                          val == 'high' ||
                          val == 'expiry') {
                        setState(() => _sort = val);
                      } else if (val == 'count') {
                        await _openStockCountSheet(store, sw);
                      } else if (val == 'categories') {
                        await _openCategoryManager(store, sw);
                      } else if (val == 'export') {
                        await _exportCsv(filtered);
                      } else if (val == 'import') {
                        final count = await _showImportCsvSheet(store, sw);
                        if (count > 0 && context.mounted) {
                          showSqToast(
                            context,
                            sw
                                ? 'Bidhaa $count zimeingizwa'
                                : 'Imported $count items',
                          );
                        }
                      }
                    },
                    itemBuilder: (_) => [
                      CheckedPopupMenuItem(
                        value: 'az',
                        checked: _sort == 'az',
                        child: Text(sw ? 'A–Z' : 'Alphabetical (A–Z)'),
                      ),
                      CheckedPopupMenuItem(
                        value: 'low',
                        checked: _sort == 'low',
                        child: Text(
                            sw ? 'Stoo ndogo kwanza' : 'Lowest stock first'),
                      ),
                      CheckedPopupMenuItem(
                        value: 'high',
                        checked: _sort == 'high',
                        child: Text(
                            sw ? 'Stoo kubwa kwanza' : 'Highest stock first'),
                      ),
                      CheckedPopupMenuItem(
                        value: 'expiry',
                        checked: _sort == 'expiry',
                        child: Text(sw
                            ? 'Karibu kuisha muda kwanza'
                            : 'Earliest expiry first'),
                      ),
                      const PopupMenuDivider(),
                      if (canManage) ...[
                        PopupMenuItem(
                          value: 'count',
                          child: Text(
                              sw ? 'Hesabu ya stoo (Batch)' : 'Batch stock count'),
                        ),
                        PopupMenuItem(
                          value: 'categories',
                          child: Text(
                              sw ? 'Simamia makundi' : 'Manage categories'),
                        ),
                      ],
                      PopupMenuItem(
                        value: 'export',
                        child: Text(sw ? 'Hamisha CSV' : 'Export CSV'),
                      ),
                      if (canManage)
                        PopupMenuItem(
                          value: 'import',
                          child: Text(sw ? 'Ingiza CSV' : 'Import CSV'),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),

          // Search + Square Filter Pills
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
            child: SqSearchField(
              controller: _searchCtrl,
              hintText: sw
                  ? 'Tafuta jina, SKU au barcode'
                  : 'Search name, SKU, or barcode',
              onChanged: (v) => setState(() => _query = v),
              onClear: () => setState(() => _query = ''),
              onScanTap: _scanSearch,
            ),
          ),
          SizedBox(
            height: SqSize.chipBarHeight,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              children: [
                SqFilterChip(
                  label: '${sw ? 'Zote' : 'All'} (${inventory.length})',
                  selected: _stockFilter == 'all' && _category == null,
                  onTap: () => setState(() {
                    _stockFilter = 'all';
                    _category = null;
                  }),
                ),
                const SizedBox(width: 8),
                SqFilterChip(
                  label: '${sw ? 'Chini' : 'Low stock'} ($lowCount)',
                  dotColor: SqColors.warningDot,
                  selected: _stockFilter == 'low',
                  onTap: () => setState(() {
                    _stockFilter = _stockFilter == 'low' ? 'all' : 'low';
                    if (_stockFilter == 'low') _sort = 'low';
                  }),
                ),
                const SizedBox(width: 8),
                SqFilterChip(
                  label: '${sw ? 'Zimeisha' : 'Out of stock'} ($outCount)',
                  dotColor: SqColors.negativeFg,
                  selected: _stockFilter == 'out',
                  onTap: () => setState(() {
                    _stockFilter = _stockFilter == 'out' ? 'all' : 'out';
                  }),
                ),
                if (hiddenOnlineCount > 0 || _stockFilter == 'hidden_online') ...[
                  const SizedBox(width: 8),
                  SqFilterChip(
                    label:
                        '${sw ? 'Zimefichwa mtandaoni' : 'Hidden online'} ($hiddenOnlineCount)',
                    selected: _stockFilter == 'hidden_online',
                    onTap: () => setState(() {
                      _stockFilter = _stockFilter == 'hidden_online'
                          ? 'all'
                          : 'hidden_online';
                    }),
                  ),
                ],
                if (expiringCount > 0 || _stockFilter == 'expiring') ...[
                  const SizedBox(width: 8),
                  SqFilterChip(
                    label:
                        '${sw ? 'Zinakaribia kuisha' : 'Expiring'} ($expiringCount)',
                    dotColor: SqColors.warningDot,
                    selected: _stockFilter == 'expiring',
                    onTap: () => setState(() {
                      _stockFilter =
                          _stockFilter == 'expiring' ? 'all' : 'expiring';
                      if (_stockFilter == 'expiring') _sort = 'expiry';
                    }),
                  ),
                ],
                if (expiredCount > 0 || _stockFilter == 'expired') ...[
                  const SizedBox(width: 8),
                  SqFilterChip(
                    label:
                        '${sw ? 'Zimekwisha muda' : 'Expired'} ($expiredCount)',
                    dotColor: SqColors.negativeFg,
                    selected: _stockFilter == 'expired',
                    onTap: () => setState(() {
                      _stockFilter =
                          _stockFilter == 'expired' ? 'all' : 'expired';
                      if (_stockFilter == 'expired') _sort = 'expiry';
                    }),
                  ),
                ],
                if (categories.isNotEmpty) ...[
                  const SizedBox(width: 8),
                  PopupMenuButton<String>(
                    onSelected: (v) => setState(
                        () => _category = v == '__all__' ? null : v),
                    itemBuilder: (_) => [
                      PopupMenuItem(
                        value: '__all__',
                        child: Text(sw ? 'Makundi yote' : 'All categories'),
                      ),
                      for (final c in categories)
                        PopupMenuItem(value: c, child: Text(c)),
                    ],
                    child: IgnorePointer(
                      child: SqFilterChip(
                        label: _category ?? (sw ? 'Kundi' : 'Category'),
                        trailingIcon: SqIcons.chevronDown,
                        selected: _category != null,
                        onTap: () {},
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          Divider(height: 1, thickness: 1, color: SqColors.divider),

          // Edge-to-edge Square Items Hairline List
          Expanded(
            child: filtered.isEmpty
                ? Center(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(SqIcons.items,
                              size: 38, color: SqColors.inkMuted),
                          const SizedBox(height: 12),
                          Text(
                            inventory.isEmpty
                                ? (sw ? 'Hakuna bidhaa bado' : 'No items yet')
                                : (sw
                                    ? 'Hakuna bidhaa inayofanana'
                                    : 'No matching items'),
                            style: SqText.modalTitle,
                          ),
                          if (inventory.isEmpty) ...[
                            const SizedBox(height: SqSpace.sm),
                            Text(
                              sw
                                  ? 'Ongeza bidhaa yako ya kwanza yenye bei na stoo ili uanze kuuza kwenye Rejista.'
                                  : 'Add your first product with a selling price and stock to start selling at Checkout.',
                              textAlign: TextAlign.center,
                              style: SqText.rowSubtitle,
                            ),
                          ],
                          const SizedBox(height: SqSpace.lg),
                          if (inventory.isEmpty && canManage)
                            SqPrimaryPillButton(
                              height: SqSize.controlHeight,
                              label: sw
                                  ? 'Ongeza bidhaa ya kwanza'
                                  : 'Add your first item',
                              onPressed: _openCreate,
                            )
                          else if (inventory.isNotEmpty)
                            SqSecondaryPillButton(
                              height: SqSize.chipBarHeight,
                              label: sw ? 'Ondoa vichujio' : 'Clear filters',
                              onPressed: () => setState(() {
                                _searchCtrl.clear();
                                _query = '';
                                _stockFilter = 'all';
                                _category = null;
                              }),
                            ),
                        ],
                      ),
                    ),
                  )
                : RefreshIndicator(
                    color: SqColors.primary,
                    onRefresh: () => store.refreshFromServer(),
                    child: ListView.builder(
                      padding: const EdgeInsets.only(bottom: 24),
                    itemCount: filtered.length,
                    itemBuilder: (context, index) {
                      final item = filtered[index];
                      final isOut = item.trackStock && item.stockCount <= 0;
                      final isLow = item.trackStock &&
                          !isOut &&
                          (item.isAmountOnly
                              ? item.stockState == InventoryStockState.lowStock
                              : item.stockCount <= threshold);
                      final hasImg = item.imagePath?.trim().isNotEmpty == true;
                      final isMeasured = !item.isAmountOnly &&
                          (item.allowFractional ||
                              item.unit.toLowerCase() != 'pcs');
                      final price = item.isAmountOnly
                          ? (sw ? 'Kwa pesa' : 'By amount')
                          : isMeasured
                              ? '${formatMoney(item.sellingPrice, currency)}/${item.unit}'
                              : formatMoney(item.sellingPrice, currency);
                      final daysLeft = item.daysUntilExpiry;
                      final expiryNote = daysLeft == null
                          ? null
                          : daysLeft < 0
                              ? (sw ? 'Imeisha muda!' : 'Expired!')
                              : daysLeft == 0
                                  ? (sw ? 'Inaisha leo' : 'Expires today')
                                  : item.isExpiringSoon
                                      ? (sw
                                          ? 'Siku $daysLeft kuisha'
                                          : '${daysLeft}d to expiry')
                                      : 'Exp ${formatExpiryDateIso(item.effectiveExpiryDate!)}';
                      final sub = [
                        if (item.code.trim().isNotEmpty) item.code.trim(),
                        if (item.category.trim().isNotEmpty)
                          item.category.trim(),
                        if (!item.isListedOnline)
                          (sw ? 'Imefichwa mtandaoni' : 'Hidden online'),
                        if (expiryNote != null) expiryNote,
                      ].join(' · ');
                      final stockPillLabel = !item.trackStock
                          ? (sw ? 'Wazi' : 'Available')
                          : item.isAmountOnly
                              ? (isOut
                                  ? (sw ? 'Baki 0' : 'Pool 0')
                                  : '~${formatMoney(item.stockCount, currency)}')
                              : (isOut
                                  ? (sw ? 'Imeisha' : 'Out')
                                  : formatStockWithUnit(
                                      item.stockCount,
                                      item.unit,
                                    ));
                      final stockPillTone = item.isExpired
                          ? SqTone.negative
                          : item.isExpiringSoon
                              ? SqTone.warning
                              : (item.isAmountOnly && !item.trackStock)
                                  ? SqTone.neutral
                                  : isOut
                                      ? (item.isAmountOnly
                                          ? SqTone.warning
                                          : SqTone.negative)
                                      : isLow
                                          ? SqTone.warning
                                          : SqTone.neutral;

                      return SqRow(
                        minHeight: 68,
                        onTap: canManage ? () => _openEdit(item) : null,
                        leading: hasImg
                            ? ClipRRect(
                                borderRadius:
                                    BorderRadius.circular(SqRadius.md),
                                child: Image(
                                  image: appImageProvider(
                                      context, item.imagePath!),
                                  width: 46,
                                  height: 46,
                                  fit: BoxFit.cover,
                                  errorBuilder: (_, __, ___) => SqMonogram(
                                    name: item.name,
                                    size: 46,
                                    colored: true,
                                  ),
                                ),
                              )
                            : SqMonogram(
                                name: item.name,
                                size: 46,
                                colored: true,
                              ),
                        title: item.name,
                        subtitle: sub,
                        trailing: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(price, style: SqText.rowAmount),
                            const SizedBox(height: 5),
                            SqStockPill(
                              label: stockPillLabel,
                              tone: stockPillTone,
                              onTap: canManage && !item.isAmountOnly
                                  ? () => _adjustStock(item)
                                  : null,
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
          ),
        ],
      ),
    );
  }
}
