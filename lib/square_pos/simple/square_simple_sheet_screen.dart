import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../service/barcode_scan_service.dart';
import '../../service/pos_local_store.dart';
import '../../service/pos_order_models.dart';
import '../../ui/models/product_item.dart';
import '../../ui/products/inventory_product_item.dart';
import '../../utils/currency_formatter.dart';
import '../../utils/quantity_formatter.dart';
import '../checkout/square_measurement_sheet.dart';
import '../checkout/square_review_sale_sheet.dart';
import '../checkout/square_saved_baskets_sheet.dart';
import '../core/square_core.dart';
import '../items/square_item_editor_screen.dart';
import '../items/square_manage_stock_sheet.dart';
import '../more/square_more_screen.dart';
import '../payment/square_tender_screen.dart';
import '../reports/square_reports_screen.dart';
import '../reports/square_sales_analytics.dart';
import '../transactions/square_transaction_detail_screen.dart';
import 'square_simple_sell_sheet.dart';

enum _SimpleSheetTab { products, todaySales }

/// Single unified, ultra-simple Excel / Daftari POS screen:
/// top daily totals, search + add item, an Excel product grid (Item Name, Buy,
/// Sell, Profit, Unit/Stock), 1-tap row adding straight into the bottom
/// selling/charge button, and calm access to Reports, Settings, and Tools.
class SquareSimpleSheetScreen extends StatefulWidget {
  const SquareSimpleSheetScreen({super.key});

  @override
  State<SquareSimpleSheetScreen> createState() =>
      _SquareSimpleSheetScreenState();
}

class _SquareSimpleSheetScreenState extends State<SquareSimpleSheetScreen> {
  final TextEditingController _searchCtrl = TextEditingController();

  _SimpleSheetTab _sheetTab = _SimpleSheetTab.products;
  String _query = '';
  bool _lowStockOnly = false;
  String? _selectedCustomer;
  double _discountAmount = 0;
  String? _discountLabel;
  bool _taxExempt = false;

  static final NumberFormat _cellNumFmt = NumberFormat('#,##0.##');
  static const double _wideBreakpoint = 580.0;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  String _fmtCellNum(double value) => _cellNumFmt.format(value);

  ProductItem _productForInventory(
    PosLocalStore store,
    InventoryProductItem inv,
  ) {
    for (final p in store.products) {
      if (p.code == inv.code) return p;
    }
    return ProductItem(
      inv.name,
      inv.unit,
      inv.sellingPrice.toStringAsFixed(2),
      inv.artType,
      code: inv.code,
      category: inv.category,
      imagePath: inv.imagePath,
      unit: inv.unit,
      allowFractional: inv.allowFractional,
      packName: inv.packName,
      packSize: inv.packSize,
      sellingMode: inv.effectiveSellingMode,
      packPrice: inv.packPrice,
      costRatio: inv.effectiveCostRatio,
      trackStock: inv.trackStock,
      amountPresets: inv.amountPresets,
      portions: inv.portions,
      expiryDate: inv.effectiveExpiryDate,
      expiryAlertDays: inv.effectiveExpiryAlertDays,
    );
  }

  /// 1-tap adds the tapped product directly into the current sale
  /// (updating the bottom Charge button immediately, just like Checkout).
  Future<void> _addProductToSale(
    PosLocalStore store,
    InventoryProductItem item,
    bool sw,
  ) async {
    final product = _productForInventory(store, item);

    if (item.isExpired) {
      final expIso = formatExpiryDateIso(item.effectiveExpiryDate!);
      final proceed = await showSqConfirmSheet(
        context,
        title: sw ? 'Bidhaa imeisha muda!' : 'Item expired!',
        message: sw
            ? '${item.name} ilifika mwisho wa matumizi ($expIso). Bado unataka kuiuza?'
            : '${item.name} expired on $expIso. Sell anyway?',
        cancelLabel: sw ? 'Ghairi' : 'Cancel',
        confirmLabel: sw ? 'Endelea' : 'Sell anyway',
      );
      if (!proceed || !mounted) return;
    }

    final inCart = store.cartQuantityForProduct(product);
    final remaining = item.isAmountOnly
        ? roundQuantity(item.stockCount - store.cartAmountForProduct(product))
        : roundQuantity(item.stockCount - inCart);

    if (item.isAmountOnly) {
      final amt = await SquareAmountSaleSheet.show(
        context,
        product: product,
        remainingPool: item.trackStock ? remaining : double.infinity,
      );
      if (amt == null || !mounted) return;
      if (store.addToCartQuantity(product, 1.0, customPrice: amt)) {
        HapticFeedback.lightImpact();
      }
      return;
    }

    if (item.trackStock && remaining <= 0) {
      HapticFeedback.heavyImpact();
      showSqToast(
        context,
        inCart > 0
            ? (sw
                ? 'Bidhaa zote zilizopo zimo kwenye mauzo'
                : 'All available units are already in this sale')
            : (sw ? '${item.name} imeisha stoo' : '${item.name} is out of stock'),
        isError: true,
      );
      return;
    }

    if (item.allowFractional) {
      final res = await SquareMeasurementSheet.show(
        context,
        product: product,
        availableStock: item.trackStock ? remaining : double.infinity,
      );
      if (res == null || !mounted) return;
      if (store.addToCartQuantity(
        product,
        res.quantity,
        customPrice: res.customPrice,
      )) {
        HapticFeedback.lightImpact();
      }
      return;
    }

    if (store.addToCart(product)) {
      HapticFeedback.lightImpact();
    }
  }

  Future<void> _openRowOptions(
    PosLocalStore store,
    InventoryProductItem item,
    bool sw,
  ) async {
    final option = await SquareSimpleItemOptionsSheet.show(
      context,
      item: item,
    );
    if (option == null || !mounted) return;
    switch (option) {
      case SimpleRowOption.addToSale:
        await _addProductToSale(store, item, sw);
      case SimpleRowOption.editItem:
        await _openEditItem(store, item, sw);
      case SimpleRowOption.adjustStock:
        await _adjustStock(store, item);
    }
  }

  Future<void> _scanBarcode(PosLocalStore store, bool sw) async {
    final scanned = await BarcodeScanService.instance.scan(context);
    if (scanned == null || !mounted) return;
    final match = store.findProductByBarcode(scanned);
    if (match != null && match.code != null) {
      final inv = store.inventory.where((i) => i.code == match.code).toList();
      if (inv.isNotEmpty) {
        await _addProductToSale(store, inv.first, sw);
        return;
      }
    }
    setState(() {
      _searchCtrl.text = scanned;
      _query = scanned;
      _sheetTab = _SimpleSheetTab.products;
    });
  }

  Future<void> _openCreateItem(PosLocalStore store, bool sw) async {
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
          sw ? '${created.name} imeongezwa' : 'Added ${created.name}',
        );
      }
    } catch (e) {
      if (mounted) showSqToast(context, e.toString(), isError: true);
    }
  }

  Future<void> _openEditItem(
    PosLocalStore store,
    InventoryProductItem item,
    bool sw,
  ) async {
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

  Future<void> _adjustStock(
    PosLocalStore store,
    InventoryProductItem item,
  ) async {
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
    if (mounted) {
      showSqToast(
        context,
        '${item.name}: ${formatStockWithUnit(next, item.unit)}',
      );
    }
  }

  double _computeCartGrandTotal(PosLocalStore store) {
    final rawTotal = store.cartTotal;
    if (rawTotal <= 0) return 0;
    final netDiscount = store.hasPermission('Discounts')
        ? _discountAmount.clamp(0.0, rawTotal).toDouble()
        : 0.0;
    final netAfterDiscount = (rawTotal - netDiscount)
        .clamp(0.0, double.infinity)
        .toDouble();
    final exemptCodes = <String>{
      for (final inv in store.inventory)
        if (inv.categoryData['taxExempt'] == true) inv.code,
    };
    final taxableSub = store.cartItems.fold<double>(0.0, (sum, item) {
      final code = item.code ?? '';
      if (code.isNotEmpty && exemptCodes.contains(code)) return sum;
      return sum + item.lineTotal;
    });
    final taxableNet = (_taxExempt || rawTotal <= 0)
        ? 0.0
        : netAfterDiscount * (taxableSub / rawTotal);
    final taxAdded = _taxExempt ? 0.0 : store.taxSettings.taxFromNet(taxableNet);
    return ((netAfterDiscount + taxAdded) * 100).round() / 100;
  }

  Future<void> _openCharge(PosLocalStore store) async {
    if (store.cartItems.isEmpty) return;
    HapticFeedback.mediumImpact();
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SquareTenderScreen(
          items: List<ProductItem>.from(store.cartItems),
          initialCustomerName: _selectedCustomer,
          initialDiscountAmount: _discountAmount,
          initialDiscountLabel: _discountLabel,
          initialTaxExempt: _taxExempt,
        ),
      ),
    );
    if (mounted && store.cartItems.isEmpty) {
      setState(() {
        _selectedCustomer = null;
        _discountAmount = 0;
        _discountLabel = null;
        _taxExempt = false;
      });
    }
  }

  void _openReviewSale(PosLocalStore store) {
    if (store.cartItems.isEmpty) return;
    SquareReviewSaleSheet.show(
      context,
      selectedCustomer: _selectedCustomer,
      discountAmount: _discountAmount,
      discountLabel: _discountLabel,
      taxExempt: _taxExempt,
      onCustomerChanged: (c) => setState(() => _selectedCustomer = c),
      onDiscountChanged: (amt, lbl) => setState(() {
        _discountAmount = amt;
        _discountLabel = lbl;
      }),
      onTaxExemptChanged: (v) => setState(() => _taxExempt = v),
      onCharge: () => _openCharge(store),
    );
  }

  List<InventoryProductItem> _filteredProducts(PosLocalStore store) {
    final q = _query.trim().toLowerCase();
    final items = store.inventory.where((item) {
      if (_lowStockOnly &&
          item.stockState != InventoryStockState.lowStock &&
          item.stockState != InventoryStockState.outOfStock) {
        return false;
      }
      if (q.isEmpty) return true;
      final bc = item.categoryData['barcode']?.toString().toLowerCase() ?? '';
      return item.name.toLowerCase().contains(q) ||
          item.code.toLowerCase().contains(q) ||
          item.category.toLowerCase().contains(q) ||
          bc.contains(q);
    }).toList();
    items.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    return items;
  }

  List<CompletedOrder> _todayOrders(PosLocalStore store) {
    final now = DateTime.now();
    final q = _query.trim().toLowerCase();
    return store.orders.where((o) {
      final parsed = SquareSalesSnapshot.parseOrderDate(o);
      if (parsed == null) return false;
      final isToday = parsed.year == now.year &&
          parsed.month == now.month &&
          parsed.day == now.day;
      if (!isToday) return false;
      if (q.isEmpty) return true;
      return o.receiptNo.toLowerCase().contains(q) ||
          (o.customerName ?? '').toLowerCase().contains(q) ||
          o.paymentMethod.toLowerCase().contains(q) ||
          o.lines.any((l) => l.itemName.toLowerCase().contains(q));
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    SqThemeScope.watch(context);
    final store = context.watch<PosLocalStore>();
    final sw = store.languageCode == 'sw';
    final currency = store.profile.currency;
    final canManageInv = store.hasPermission('Manage Inventory');
    final canViewReports = store.hasPermission('View Reports');

    final lowOrOut = store.inventory
        .where(
          (i) =>
              i.stockState == InventoryStockState.lowStock ||
              i.stockState == InventoryStockState.outOfStock,
        )
        .length;

    final visibleProducts = _filteredProducts(store);
    final visibleTodayOrders = _todayOrders(store);
    final hasCart = store.cartItems.isNotEmpty;
    final chargeTotal = _computeCartGrandTotal(store);

    return Scaffold(
      backgroundColor: SqColors.canvas,
      body: SqAppUpdateBanner(
        enabled: true,
        child: SafeArea(
          bottom: false,
          child: Column(
            children: [
              // 1. Clean Top Bar: Hamburger Menu (left) + Reports (right)
              Padding(
                padding: const EdgeInsets.fromLTRB(10, 8, 10, 6),
                child: Row(
                  children: [
                    SqCircleButton(
                      size: 44,
                      icon: SqIcons.more,
                      tooltip: sw ? 'Menyu na Mipangilio' : 'Menu & Settings',
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const SquareMoreScreen(showBack: true),
                        ),
                      ),
                    ),
                    const Spacer(),
                    if (canViewReports)
                      Material(
                        color: SqColors.pillFill,
                        borderRadius: BorderRadius.circular(SqRadius.pill),
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) =>
                                  const SquareReportsScreen(showBack: true),
                            ),
                          ),
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(minHeight: 44),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 8,
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    SqIcons.reports,
                                    size: 19,
                                    color: SqColors.ink,
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    sw ? 'Ripoti' : 'Reports',
                                    style:
                                        SqText.label.copyWith(fontSize: 14),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),

              // 2. Search Item aligned with Add Item
              Padding(
                padding: const EdgeInsets.fromLTRB(10, 2, 10, 8),
                child: Row(
                  children: [
                    Expanded(
                      child: SqSearchField(
                        controller: _searchCtrl,
                        hintText: sw ? 'Tafuta bidhaa...' : 'Search item...',
                        onChanged: (v) => setState(() => _query = v),
                        onClear: () => setState(() => _query = ''),
                        onScanTap: () => _scanBarcode(store, sw),
                      ),
                    ),
                    if (canManageInv) ...[
                      const SizedBox(width: 8),
                      Material(
                        color: SqColors.primary,
                        borderRadius: BorderRadius.circular(SqRadius.pill),
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          onTap: () => _openCreateItem(store, sw),
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(minHeight: 44),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 8,
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    SqIcons.add,
                                    size: 19,
                                    color: SqColors.onPrimary,
                                  ),
                                  const SizedBox(width: 5),
                                  Text(
                                    sw ? 'Ongeza bidhaa' : 'Add item',
                                    style: SqText.label.copyWith(
                                      color: SqColors.onPrimary,
                                      fontSize: 14,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),

              // 3. Sheet Tabs + Currency
              Padding(
                padding: const EdgeInsets.fromLTRB(10, 0, 10, 8),
                child: Row(
                  children: [
                    Expanded(
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            _SheetTabPill(
                              label:
                                  '${sw ? 'Bidhaa' : 'Products'} (${visibleProducts.length})',
                              selected: _sheetTab == _SimpleSheetTab.products,
                              onTap: () => setState(
                                () => _sheetTab = _SimpleSheetTab.products,
                              ),
                            ),
                            const SizedBox(width: 6),
                            _SheetTabPill(
                              label:
                                  '${sw ? 'Mauzo Leo' : 'Today Sales'} (${visibleTodayOrders.length})',
                              selected: _sheetTab == _SimpleSheetTab.todaySales,
                              onTap: () => setState(
                                () => _sheetTab = _SimpleSheetTab.todaySales,
                              ),
                            ),
                            if (store.suspendedSales.isNotEmpty) ...[
                              const SizedBox(width: 6),
                              _SheetTabPill(
                                label: sw
                                    ? 'Makapu (${store.suspendedSales.length})'
                                    : 'Saved (${store.suspendedSales.length})',
                                selected: false,
                                accentColor: SqColors.accentBlue,
                                onTap: () =>
                                    SquareSavedBasketsSheet.show(context),
                              ),
                            ],
                            if (_sheetTab == _SimpleSheetTab.products &&
                                lowOrOut > 0) ...[
                              const SizedBox(width: 6),
                              _SheetTabPill(
                                label: sw
                                    ? 'Chini ($lowOrOut)'
                                    : 'Low ($lowOrOut)',
                                selected: _lowStockOnly,
                                accentColor: SqColors.warningFg,
                                onTap: () => setState(
                                  () => _lowStockOnly = !_lowStockOnly,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Semantics(
                      label: sw
                          ? 'Sarafu ${currency.isNotEmpty ? currency : 'TSh'}'
                          : 'Currency ${currency.isNotEmpty ? currency : 'TSh'}',
                      child: Text(
                        currency.isNotEmpty ? currency : 'TSh',
                        style: SqText.label.copyWith(
                          fontSize: 13.5,
                          color: SqColors.inkSecondary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // 5. Excel-Style Spreadsheet Grid (1-tap adds to bottom Charge button)
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(10, 0, 10, 10),
                  child: Container(
                    decoration: BoxDecoration(
                      color: SqColors.canvas,
                      borderRadius: BorderRadius.circular(SqRadius.md),
                      border: Border.all(color: SqColors.border, width: 1),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: _sheetTab == _SimpleSheetTab.products
                        ? _buildProductsExcel(
                            store: store,
                            items: visibleProducts,
                            currency: currency,
                            canManageInv: canManageInv,
                            sw: sw,
                          )
                        : _buildTodaySalesExcel(
                            store: store,
                            orders: visibleTodayOrders,
                            currency: currency,
                            sw: sw,
                          ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      // 6. Simple Bottom Selling / Charge Bar (just tap items above -> tap Charge below)
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: SqColors.canvas,
          border: Border(top: BorderSide(color: SqColors.divider)),
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (hasCart) ...[
                  Row(
                    children: [
                      Expanded(
                        child: SqSecondaryPillButton(
                          height: 44,
                          label: sw ? 'Kagua mauzo' : 'Review sale',
                          badgeCount: store.cartCount,
                          onPressed: () => _openReviewSale(store),
                        ),
                      ),
                      const SizedBox(width: 8),
                      TextButton(
                        style: TextButton.styleFrom(
                          minimumSize: const Size(64, 44),
                        ),
                        onPressed: () {
                          store.clearCart();
                          setState(() {
                            _selectedCustomer = null;
                            _discountAmount = 0;
                            _discountLabel = null;
                            _taxExempt = false;
                          });
                        },
                        child: Text(
                          sw ? 'Futa' : 'Clear',
                          style: SqText.label.copyWith(
                            fontSize: 14.5,
                            color: SqColors.negativeFg,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                ],
                SqPrimaryPillButton(
                  label:
                      '${sw ? 'Lipa' : 'Charge'} ${formatMoney(chargeTotal, currency)}',
                  onPressed:
                      hasCart && chargeTotal > 0 ? () => _openCharge(store) : null,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildProductsExcel({
    required PosLocalStore store,
    required List<InventoryProductItem> items,
    required String currency,
    required bool canManageInv,
    required bool sw,
  }) {
    if (store.inventory.isEmpty) {
      return Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.table_chart_outlined,
                size: 40,
                color: SqColors.inkMuted,
              ),
              const SizedBox(height: 12),
              Text(
                sw
                    ? 'Daftari lako halina bidhaa bado'
                    : 'No products in your sheet yet',
                textAlign: TextAlign.center,
                style: SqText.modalTitle,
              ),
              const SizedBox(height: 6),
              Text(
                sw
                    ? 'Ongeza bidhaa zako uone bei ya kununua, bei ya kuuza, faida, na kipimo kwenye jedwali hili.'
                    : 'Add your products to see buy price, selling price, profit, and unit right in this Excel view.',
                textAlign: TextAlign.center,
                style: SqText.rowSubtitle,
              ),
              const SizedBox(height: 18),
              if (canManageInv)
                SqPrimaryPillButton(
                  height: SqSize.controlHeight,
                  label:
                      sw ? '+ Ongeza bidhaa ya kwanza' : '+ Add first product',
                  onPressed: () => _openCreateItem(store, sw),
                ),
            ],
          ),
        ),
      );
    }

    if (items.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              sw ? 'Hakuna bidhaa inayolingana' : 'No matching items',
              style: SqText.rowSubtitle.copyWith(fontSize: 14.5),
            ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: () {
                _searchCtrl.clear();
                setState(() {
                  _query = '';
                  _lowStockOnly = false;
                });
              },
              child: Text(sw ? 'Onyesha bidhaa zote' : 'Show all products'),
            ),
          ],
        ),
      );
    }

    var totalCostValue = 0.0;
    var totalRetailValue = 0.0;
    for (final item in items) {
      totalCostValue += item.inventoryCostValue;
      totalRetailValue += item.inventoryRetailValue;
    }
    final totalPotentialProfit = totalRetailValue - totalCostValue;

    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth >= _wideBreakpoint;
        final headerStyle = SqText.sectionLabel.copyWith(
          fontSize: isWide ? 12.5 : 11.5,
          color: SqColors.inkSecondary,
        );
        final footerStyle = SqText.label.copyWith(
          fontSize: isWide ? 13.5 : 13,
        );
        return _ExcelResponsiveTable(
          itemCount: items.length,
          helperText: canManageInv
              ? (sw
                  ? 'Gusa bidhaa kuuza · Bonyeza Badili kurekebisha bei au stoo'
                  : 'Tap any item to sell · Tap Edit to change price or stock')
              : (sw
                  ? 'Gusa bidhaa yoyote kuongeza kwenye malipo'
                  : 'Tap any item to add to sale'),
          headerCells: isWide
              ? [
                  _ExcelCell(
                    width: 38,
                    text: '#',
                    align: TextAlign.center,
                    scaleDown: true,
                    style: headerStyle,
                  ),
                  _ExcelCell(
                    flex: 30,
                    text: sw ? 'BIDHAA' : 'ITEM NAME',
                    scaleDown: true,
                    style: headerStyle,
                  ),
                  _ExcelCell(
                    flex: 14,
                    text: sw ? 'NUNUA' : 'BUY',
                    align: TextAlign.right,
                    scaleDown: true,
                    style: headerStyle,
                  ),
                  _ExcelCell(
                    flex: 15,
                    text: sw ? 'UZA' : 'SELL',
                    align: TextAlign.right,
                    scaleDown: true,
                    style: headerStyle,
                  ),
                  _ExcelCell(
                    flex: 14,
                    text: sw ? 'FAIDA' : 'PROFIT',
                    align: TextAlign.right,
                    scaleDown: true,
                    style: headerStyle,
                  ),
                  _ExcelCell(
                    flex: 11,
                    text: sw ? 'KIPIMO' : 'UNIT',
                    align: TextAlign.center,
                    scaleDown: true,
                    style: headerStyle,
                  ),
                  _ExcelCell(
                    flex: 11,
                    text: sw ? 'STOO' : 'STOCK',
                    align: TextAlign.right,
                    scaleDown: true,
                    showRightBorder: canManageInv,
                    style: headerStyle,
                  ),
                  if (canManageInv)
                    _ExcelCell(
                      width: 72,
                      text: sw ? 'BADILI' : 'EDIT',
                      align: TextAlign.center,
                      scaleDown: true,
                      showRightBorder: false,
                      style: headerStyle,
                    ),
                ]
              : [
                  _ExcelCell(
                    flex: 32,
                    text: sw ? 'BIDHAA' : 'ITEM NAME',
                    scaleDown: true,
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    style: headerStyle,
                  ),
                  _ExcelCell(
                    flex: 15,
                    text: sw ? 'NUNUA' : 'BUY',
                    align: TextAlign.right,
                    scaleDown: true,
                    padding: const EdgeInsets.symmetric(horizontal: 5),
                    style: headerStyle,
                  ),
                  _ExcelCell(
                    flex: 17,
                    text: sw ? 'UZA' : 'SELL',
                    align: TextAlign.right,
                    scaleDown: true,
                    padding: const EdgeInsets.symmetric(horizontal: 5),
                    style: headerStyle,
                  ),
                  _ExcelCell(
                    flex: 16,
                    text: sw ? 'FAIDA' : 'PROFIT',
                    align: TextAlign.right,
                    scaleDown: true,
                    padding: const EdgeInsets.symmetric(horizontal: 5),
                    style: headerStyle,
                  ),
                  _ExcelCell(
                    flex: 20,
                    text: sw ? 'KIPIMO' : 'UNIT',
                    align: TextAlign.right,
                    scaleDown: true,
                    showRightBorder: canManageInv,
                    padding: const EdgeInsets.symmetric(horizontal: 5),
                    style: headerStyle,
                  ),
                  if (canManageInv)
                    _ExcelCell(
                      width: 60,
                      text: sw ? 'BADILI' : 'EDIT',
                      align: TextAlign.center,
                      scaleDown: true,
                      showRightBorder: false,
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      style: headerStyle,
                    ),
                ],
          rowBuilder: (index) {
            final item = items[index];
            final product = _productForInventory(store, item);
            final inCart = store.cartQuantityForProduct(product);
            final remaining = item.isAmountOnly
                ? roundQuantity(
                    item.stockCount - store.cartAmountForProduct(product),
                  )
                : roundQuantity(item.stockCount - inCart);
            final unit = item.unit.trim().isEmpty ? 'Pcs' : item.unit.trim();
            final isAmount = item.isAmountOnly;
            final hasCost = !isAmount && item.purchasePrice > 0;
            final unitProfit = item.sellingPrice - item.purchasePrice;
            final outOfStock = !isAmount && item.trackStock && remaining <= 0;
            final lowStock = !isAmount &&
                item.trackStock &&
                remaining > 0 &&
                item.stockState == InventoryStockState.lowStock;

            final buyText =
                item.purchasePrice > 0 ? _fmtCellNum(item.purchasePrice) : '—';
            final sellText = isAmount
                ? (sw ? 'Kwa pesa' : 'Amount')
                : _fmtCellNum(item.sellingPrice);
            final profitText = hasCost
                ? '${unitProfit >= 0 ? '+' : ''}${_fmtCellNum(unitProfit)}'
                : '—';
            final profitColor = !hasCost
                ? SqColors.inkMuted
                : (unitProfit >= 0 ? SqColors.positiveFg : SqColors.negativeFg);
            final stockText = !item.trackStock
                ? '∞'
                : (isAmount
                    ? _fmtCellNum(remaining.clamp(0, double.infinity))
                    : formatQuantity(remaining.clamp(0, double.infinity)));
            final stockColor = outOfStock
                ? SqColors.negativeFg
                : (lowStock ? SqColors.warningFg : SqColors.inkSecondary);
            final compactUnitStock = isAmount
                ? currency
                : (!item.trackStock
                    ? unit
                    : (outOfStock ? '0 $unit' : '$stockText $unit'));

            final nameCell = _ExcelCell(
              flex: isWide ? 30 : 32,
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
              child: Row(
                children: [
                  if (outOfStock || lowStock || item.isExpired)
                    Container(
                      width: 8,
                      height: 8,
                      margin: const EdgeInsets.only(right: 5),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: (outOfStock || item.isExpired)
                            ? SqColors.negativeFg
                            : SqColors.warningDot,
                      ),
                    ),
                  Expanded(
                    child: Text(
                      item.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: SqText.rowTitle.copyWith(
                        fontSize: isWide ? 15.5 : 15,
                        height: 1.2,
                        fontWeight:
                            inCart > 0 ? FontWeight.w700 : FontWeight.w600,
                      ),
                    ),
                  ),
                  if (inCart > 0) ...[
                    const SizedBox(width: 4),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: SqColors.primary,
                        borderRadius: BorderRadius.circular(SqRadius.pill),
                      ),
                      child: Text(
                        '×${formatQuantity(inCart)}',
                        style: SqText.caption.copyWith(
                          color: SqColors.onPrimary,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            );

            final editCell = _ExcelCell(
              width: isWide ? 72 : 60,
              showRightBorder: false,
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
              child: Center(
                child: Semantics(
                  button: true,
                  label: sw ? 'Badili ${item.name}' : 'Edit ${item.name}',
                  child: Material(
                    color: SqColors.controlFill,
                    borderRadius: BorderRadius.circular(SqRadius.pill),
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: () => _openEditItem(store, item, sw),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 36),
                        child: Padding(
                          padding: EdgeInsets.symmetric(
                            horizontal: isWide ? 11 : 8,
                            vertical: 6,
                          ),
                          child: Center(
                            child: Text(
                              sw ? 'Badili' : 'Edit',
                              maxLines: 1,
                              style: SqText.label.copyWith(
                                fontSize: 13,
                                color: SqColors.ink,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            );

            final rowSemantics = sw
                ? '${item.name}, nunua $buyText, uza $sellText, faida $profitText, stoo $compactUnitStock'
                : '${item.name}, buy $buyText, sell $sellText, profit $profitText, stock $compactUnitStock';

            return (
              semanticLabel: rowSemantics,
              onTap: () => _addProductToSale(store, item, sw),
              onLongPress: () => _openRowOptions(store, item, sw),
              cells: isWide
                  ? [
                      _ExcelCell(
                        width: 38,
                        text: '${index + 1}',
                        align: TextAlign.center,
                        scaleDown: true,
                        style: SqText.caption.copyWith(
                          fontSize: 13,
                          color: SqColors.inkSecondary,
                        ),
                      ),
                      nameCell,
                      _ExcelCell(
                        flex: 14,
                        text: buyText,
                        align: TextAlign.right,
                        scaleDown: true,
                        style: SqText.rowSubtitle.copyWith(
                          fontSize: 14,
                          color: item.purchasePrice > 0
                              ? SqColors.inkSecondary
                              : SqColors.inkMuted,
                        ),
                      ),
                      _ExcelCell(
                        flex: 15,
                        text: sellText,
                        align: TextAlign.right,
                        scaleDown: true,
                        style: SqText.rowAmount.copyWith(fontSize: 15),
                      ),
                      _ExcelCell(
                        flex: 14,
                        text: profitText,
                        align: TextAlign.right,
                        scaleDown: true,
                        style: SqText.rowAmount.copyWith(
                          fontSize: 14,
                          color: profitColor,
                        ),
                      ),
                      _ExcelCell(
                        flex: 11,
                        text: isAmount ? currency : unit,
                        align: TextAlign.center,
                        scaleDown: true,
                        style: SqText.label.copyWith(
                          fontSize: 13.5,
                          color: SqColors.inkSecondary,
                        ),
                      ),
                      _ExcelCell(
                        flex: 11,
                        text: stockText,
                        align: TextAlign.right,
                        scaleDown: true,
                        showRightBorder: canManageInv,
                        style: SqText.rowAmount.copyWith(
                          fontSize: 14,
                          color: stockColor,
                        ),
                      ),
                      if (canManageInv) editCell,
                    ]
                  : [
                      nameCell,
                      _ExcelCell(
                        flex: 15,
                        text: buyText,
                        align: TextAlign.right,
                        scaleDown: true,
                        padding: const EdgeInsets.symmetric(horizontal: 5),
                        style: SqText.rowSubtitle.copyWith(
                          fontSize: 13.5,
                          color: item.purchasePrice > 0
                              ? SqColors.inkSecondary
                              : SqColors.inkMuted,
                        ),
                      ),
                      _ExcelCell(
                        flex: 17,
                        text: sellText,
                        align: TextAlign.right,
                        scaleDown: true,
                        padding: const EdgeInsets.symmetric(horizontal: 5),
                        style: SqText.rowAmount.copyWith(fontSize: 14.5),
                      ),
                      _ExcelCell(
                        flex: 16,
                        text: profitText,
                        align: TextAlign.right,
                        scaleDown: true,
                        padding: const EdgeInsets.symmetric(horizontal: 5),
                        style: SqText.rowAmount.copyWith(
                          fontSize: 13.5,
                          color: profitColor,
                        ),
                      ),
                      _ExcelCell(
                        flex: 20,
                        text: compactUnitStock,
                        align: TextAlign.right,
                        scaleDown: true,
                        showRightBorder: canManageInv,
                        padding: const EdgeInsets.symmetric(horizontal: 5),
                        style: SqText.label.copyWith(
                          fontSize: 13,
                          color: stockColor,
                        ),
                      ),
                      if (canManageInv) editCell,
                    ],
            );
          },
          footerCells: isWide
              ? [
                  _ExcelCell(
                    width: 38,
                    text: 'Σ',
                    align: TextAlign.center,
                    style: footerStyle,
                  ),
                  _ExcelCell(
                    flex: 30,
                    text: sw
                        ? 'Jumla (${items.length})'
                        : 'Stock Total (${items.length})',
                    scaleDown: true,
                    style: footerStyle,
                  ),
                  _ExcelCell(
                    flex: 14,
                    text: _fmtCellNum(totalCostValue),
                    align: TextAlign.right,
                    scaleDown: true,
                    style: footerStyle,
                  ),
                  _ExcelCell(
                    flex: 15,
                    text: _fmtCellNum(totalRetailValue),
                    align: TextAlign.right,
                    scaleDown: true,
                    style: footerStyle,
                  ),
                  _ExcelCell(
                    flex: 14,
                    text: totalCostValue > 0
                        ? '${totalPotentialProfit >= 0 ? '+' : ''}${_fmtCellNum(totalPotentialProfit)}'
                        : '—',
                    align: TextAlign.right,
                    scaleDown: true,
                    style: footerStyle.copyWith(
                      color: totalCostValue > 0
                          ? (totalPotentialProfit >= 0
                              ? SqColors.positiveFg
                              : SqColors.negativeFg)
                          : SqColors.inkMuted,
                    ),
                  ),
                  const _ExcelCell(flex: 11, text: ''),
                  _ExcelCell(
                    flex: 11,
                    text: '',
                    showRightBorder: canManageInv,
                  ),
                  if (canManageInv)
                    const _ExcelCell(
                      width: 72,
                      text: '',
                      showRightBorder: false,
                    ),
                ]
              : [
                  _ExcelCell(
                    flex: 32,
                    text: sw
                        ? 'Jumla (${items.length})'
                        : 'Total (${items.length})',
                    scaleDown: true,
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    style: footerStyle,
                  ),
                  _ExcelCell(
                    flex: 15,
                    text: _fmtCellNum(totalCostValue),
                    align: TextAlign.right,
                    scaleDown: true,
                    padding: const EdgeInsets.symmetric(horizontal: 5),
                    style: footerStyle,
                  ),
                  _ExcelCell(
                    flex: 17,
                    text: _fmtCellNum(totalRetailValue),
                    align: TextAlign.right,
                    scaleDown: true,
                    padding: const EdgeInsets.symmetric(horizontal: 5),
                    style: footerStyle,
                  ),
                  _ExcelCell(
                    flex: 16,
                    text: totalCostValue > 0
                        ? '${totalPotentialProfit >= 0 ? '+' : ''}${_fmtCellNum(totalPotentialProfit)}'
                        : '—',
                    align: TextAlign.right,
                    scaleDown: true,
                    padding: const EdgeInsets.symmetric(horizontal: 5),
                    style: footerStyle.copyWith(
                      color: totalCostValue > 0
                          ? (totalPotentialProfit >= 0
                              ? SqColors.positiveFg
                              : SqColors.negativeFg)
                          : SqColors.inkMuted,
                    ),
                  ),
                  _ExcelCell(
                    flex: 20,
                    text: '',
                    showRightBorder: canManageInv,
                  ),
                  if (canManageInv)
                    const _ExcelCell(
                      width: 60,
                      text: '',
                      showRightBorder: false,
                    ),
                ],
        );
      },
    );
  }

  Widget _buildTodaySalesExcel({
    required PosLocalStore store,
    required List<CompletedOrder> orders,
    required String currency,
    required bool sw,
  }) {
    if (orders.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                SqIcons.ticket,
                size: 38,
                color: SqColors.inkMuted,
              ),
              const SizedBox(height: 10),
              Text(
                sw ? 'Hakuna mauzo ya leo bado' : 'No sales recorded today yet',
                style: SqText.modalTitle,
              ),
              const SizedBox(height: 6),
              Text(
                sw
                    ? 'Rudi kwenye jedwali la Bidhaa, gusa bidhaa, kisha bonyeza Lipa.'
                    : 'Switch to Products, tap items to add them, and tap Charge at the bottom.',
                textAlign: TextAlign.center,
                style: SqText.rowSubtitle,
              ),
              const SizedBox(height: 14),
              SqSecondaryPillButton(
                height: SqSize.controlHeight,
                label: sw ? 'Fungua Bidhaa' : 'Go to Products',
                onPressed: () =>
                    setState(() => _sheetTab = _SimpleSheetTab.products),
              ),
            ],
          ),
        ),
      );
    }

    var totalQty = 0.0;
    var totalSales = 0.0;
    var totalProfit = 0.0;
    var anyCost = false;

    final rows = <({
      CompletedOrder order,
      double qty,
      double? profit,
      String summary,
    })>[];

    for (final order in orders) {
      final qty = order.lines.fold<double>(0.0, (s, l) => s + l.quantity);
      final profit = SquareSalesSnapshot.orderKnownProfit(order);
      if (!order.isReversed) {
        totalQty += qty;
        totalSales += order.total;
        if (profit != null) {
          totalProfit += profit;
          anyCost = true;
        }
      }
      final summary = order.lines.isEmpty
          ? order.receiptNo
          : order.lines
              .map((l) => '${l.itemName} × ${formatQuantity(l.quantity)}')
              .join(', ');
      rows.add((order: order, qty: qty, profit: profit, summary: summary));
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth >= _wideBreakpoint;
        final headerStyle = SqText.sectionLabel.copyWith(
          fontSize: isWide ? 12.5 : 11.5,
          color: SqColors.inkSecondary,
        );
        final footerStyle = SqText.label.copyWith(
          fontSize: isWide ? 13.5 : 13,
        );
        return _ExcelResponsiveTable(
          itemCount: rows.length,
          helperText: sw
              ? 'Gusa muamala kuona risiti au kurejesha'
              : 'Tap any sale to view receipt or refund',
          headerCells: isWide
              ? [
                  _ExcelCell(
                    width: 38,
                    text: '#',
                    align: TextAlign.center,
                    scaleDown: true,
                    style: headerStyle,
                  ),
                  _ExcelCell(
                    width: 78,
                    text: sw ? 'MUDA' : 'TIME',
                    align: TextAlign.center,
                    scaleDown: true,
                    style: headerStyle,
                  ),
                  _ExcelCell(
                    flex: 34,
                    text: sw ? 'BIDHAA' : 'ITEMS',
                    scaleDown: true,
                    style: headerStyle,
                  ),
                  _ExcelCell(
                    flex: 12,
                    text: sw ? 'IDADI' : 'QTY',
                    align: TextAlign.right,
                    scaleDown: true,
                    style: headerStyle,
                  ),
                  _ExcelCell(
                    flex: 18,
                    text: sw ? 'JUMLA' : 'TOTAL',
                    align: TextAlign.right,
                    scaleDown: true,
                    style: headerStyle,
                  ),
                  _ExcelCell(
                    flex: 18,
                    text: sw ? 'FAIDA' : 'PROFIT',
                    align: TextAlign.right,
                    scaleDown: true,
                    style: headerStyle,
                  ),
                  _ExcelCell(
                    flex: 18,
                    text: sw ? 'MALIPO' : 'PAY',
                    align: TextAlign.center,
                    scaleDown: true,
                    showRightBorder: false,
                    style: headerStyle,
                  ),
                ]
              : [
                  _ExcelCell(
                    flex: 42,
                    text: sw ? 'BIDHAA / MUDA' : 'ITEMS / TIME',
                    scaleDown: true,
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    style: headerStyle,
                  ),
                  _ExcelCell(
                    flex: 12,
                    text: sw ? 'IDADI' : 'QTY',
                    align: TextAlign.right,
                    scaleDown: true,
                    padding: const EdgeInsets.symmetric(horizontal: 5),
                    style: headerStyle,
                  ),
                  _ExcelCell(
                    flex: 23,
                    text: sw ? 'JUMLA' : 'TOTAL',
                    align: TextAlign.right,
                    scaleDown: true,
                    padding: const EdgeInsets.symmetric(horizontal: 5),
                    style: headerStyle,
                  ),
                  _ExcelCell(
                    flex: 23,
                    text: sw ? 'FAIDA' : 'PROFIT',
                    align: TextAlign.right,
                    scaleDown: true,
                    showRightBorder: false,
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    style: headerStyle,
                  ),
                ],
          rowBuilder: (index) {
            final row = rows[index];
            final o = row.order;
            final reversed = o.isReversed;
            final profitText = row.profit == null
                ? '—'
                : '${row.profit! >= 0 ? '+' : ''}${_fmtCellNum(row.profit!)}';
            final profitColor = row.profit == null
                ? SqColors.inkMuted
                : (row.profit! >= 0 ? SqColors.positiveFg : SqColors.negativeFg);
            final payLabel =
                reversed ? (sw ? 'Imefutwa' : 'Refunded') : o.paymentMethod;
            final orderSemantics =
                '${row.summary}, ${_fmtCellNum(o.total)}, ${o.time}, $payLabel';

            return (
              semanticLabel: orderSemantics,
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => SquareTransactionDetailScreen(order: o),
                ),
              ),
              onLongPress: null,
              cells: isWide
                  ? [
                      _ExcelCell(
                        width: 38,
                        text: '${index + 1}',
                        align: TextAlign.center,
                        scaleDown: true,
                        style: SqText.caption.copyWith(
                          fontSize: 13,
                          color: SqColors.inkSecondary,
                        ),
                      ),
                      _ExcelCell(
                        width: 78,
                        text: o.time,
                        align: TextAlign.center,
                        scaleDown: true,
                        style: SqText.caption.copyWith(
                          fontSize: 13,
                          color: SqColors.inkSecondary,
                        ),
                      ),
                      _ExcelCell(
                        flex: 34,
                        text: row.summary,
                        style: SqText.rowTitle.copyWith(
                          fontSize: 15,
                          fontWeight: FontWeight.w500,
                          decoration:
                              reversed ? TextDecoration.lineThrough : null,
                          color: reversed ? SqColors.inkMuted : SqColors.ink,
                        ),
                      ),
                      _ExcelCell(
                        flex: 12,
                        text: formatQuantity(row.qty),
                        align: TextAlign.right,
                        scaleDown: true,
                        style: SqText.rowSubtitle.copyWith(fontSize: 14),
                      ),
                      _ExcelCell(
                        flex: 18,
                        text: _fmtCellNum(o.total),
                        align: TextAlign.right,
                        scaleDown: true,
                        style: SqText.rowAmount.copyWith(
                          fontSize: 15,
                          color: reversed ? SqColors.inkMuted : SqColors.ink,
                        ),
                      ),
                      _ExcelCell(
                        flex: 18,
                        text: profitText,
                        align: TextAlign.right,
                        scaleDown: true,
                        style: SqText.rowAmount.copyWith(
                          fontSize: 14,
                          color: profitColor,
                        ),
                      ),
                      _ExcelCell(
                        flex: 18,
                        text: payLabel,
                        align: TextAlign.center,
                        scaleDown: true,
                        showRightBorder: false,
                        style: SqText.label.copyWith(
                          fontSize: 13,
                          color: reversed
                              ? SqColors.negativeFg
                              : SqColors.inkSecondary,
                        ),
                      ),
                    ]
                  : [
                      _ExcelCell(
                        flex: 42,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 6,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              row.summary,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: SqText.rowTitle.copyWith(
                                fontSize: 14.5,
                                height: 1.2,
                                fontWeight: FontWeight.w600,
                                decoration: reversed
                                    ? TextDecoration.lineThrough
                                    : null,
                                color: reversed
                                    ? SqColors.inkMuted
                                    : SqColors.ink,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${o.time} · $payLabel',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: SqText.caption.copyWith(
                                fontSize: 12.5,
                                color: reversed
                                    ? SqColors.negativeFg
                                    : SqColors.inkSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      _ExcelCell(
                        flex: 12,
                        text: formatQuantity(row.qty),
                        align: TextAlign.right,
                        scaleDown: true,
                        padding: const EdgeInsets.symmetric(horizontal: 5),
                        style: SqText.rowSubtitle.copyWith(
                          fontSize: 13.5,
                          color: SqColors.inkSecondary,
                        ),
                      ),
                      _ExcelCell(
                        flex: 23,
                        text: _fmtCellNum(o.total),
                        align: TextAlign.right,
                        scaleDown: true,
                        padding: const EdgeInsets.symmetric(horizontal: 5),
                        style: SqText.rowAmount.copyWith(
                          fontSize: 14.5,
                          color: reversed ? SqColors.inkMuted : SqColors.ink,
                        ),
                      ),
                      _ExcelCell(
                        flex: 23,
                        text: profitText,
                        align: TextAlign.right,
                        scaleDown: true,
                        showRightBorder: false,
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        style: SqText.rowAmount.copyWith(
                          fontSize: 13.5,
                          color: profitColor,
                        ),
                      ),
                    ],
            );
          },
          footerCells: isWide
              ? [
                  _ExcelCell(
                    width: 38,
                    text: 'Σ',
                    align: TextAlign.center,
                    style: footerStyle,
                  ),
                  const _ExcelCell(width: 78, text: ''),
                  _ExcelCell(
                    flex: 34,
                    text: sw
                        ? 'Jumla ya leo (${orders.length})'
                        : 'Today Total (${orders.length})',
                    scaleDown: true,
                    style: footerStyle,
                  ),
                  _ExcelCell(
                    flex: 12,
                    text: formatQuantity(totalQty),
                    align: TextAlign.right,
                    scaleDown: true,
                    style: footerStyle,
                  ),
                  _ExcelCell(
                    flex: 18,
                    text: _fmtCellNum(totalSales),
                    align: TextAlign.right,
                    scaleDown: true,
                    style: footerStyle,
                  ),
                  _ExcelCell(
                    flex: 18,
                    text: anyCost
                        ? '${totalProfit >= 0 ? '+' : ''}${_fmtCellNum(totalProfit)}'
                        : '—',
                    align: TextAlign.right,
                    scaleDown: true,
                    style: footerStyle.copyWith(
                      color: anyCost
                          ? (totalProfit >= 0
                              ? SqColors.positiveFg
                              : SqColors.negativeFg)
                          : SqColors.inkMuted,
                    ),
                  ),
                  const _ExcelCell(
                    flex: 18,
                    text: '',
                    showRightBorder: false,
                  ),
                ]
              : [
                  _ExcelCell(
                    flex: 42,
                    text: sw
                        ? 'Jumla (${orders.length})'
                        : 'Total (${orders.length})',
                    scaleDown: true,
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    style: footerStyle,
                  ),
                  _ExcelCell(
                    flex: 12,
                    text: formatQuantity(totalQty),
                    align: TextAlign.right,
                    scaleDown: true,
                    padding: const EdgeInsets.symmetric(horizontal: 5),
                    style: footerStyle,
                  ),
                  _ExcelCell(
                    flex: 23,
                    text: _fmtCellNum(totalSales),
                    align: TextAlign.right,
                    scaleDown: true,
                    padding: const EdgeInsets.symmetric(horizontal: 5),
                    style: footerStyle,
                  ),
                  _ExcelCell(
                    flex: 23,
                    text: anyCost
                        ? '${totalProfit >= 0 ? '+' : ''}${_fmtCellNum(totalProfit)}'
                        : '—',
                    align: TextAlign.right,
                    scaleDown: true,
                    showRightBorder: false,
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    style: footerStyle.copyWith(
                      color: anyCost
                          ? (totalProfit >= 0
                              ? SqColors.positiveFg
                              : SqColors.negativeFg)
                          : SqColors.inkMuted,
                    ),
                  ),
                ],
        );
      },
    );
  }
}

class _SheetTabPill extends StatelessWidget {
  const _SheetTabPill({
    required this.label,
    required this.selected,
    required this.onTap,
    this.accentColor,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final Color? accentColor;

  @override
  Widget build(BuildContext context) {
    final bg = selected
        ? (accentColor ?? SqColors.primary)
        : SqColors.controlFill;
    final fg = selected ? SqColors.onPrimary : SqColors.ink;
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: bg,
        borderRadius: BorderRadius.circular(SqRadius.pill),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 40),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
              child: Center(
                child: Text(
                  label,
                  style: SqText.label.copyWith(fontSize: 13.5, color: fg),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ExcelResponsiveTable extends StatelessWidget {
  const _ExcelResponsiveTable({
    required this.itemCount,
    required this.helperText,
    required this.headerCells,
    required this.rowBuilder,
    required this.footerCells,
  });

  final int itemCount;
  final String helperText;
  final List<Widget> headerCells;
  final ({
    String semanticLabel,
    VoidCallback onTap,
    VoidCallback? onLongPress,
    List<Widget> cells,
  }) Function(int index) rowBuilder;
  final List<Widget> footerCells;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Container(
          constraints: const BoxConstraints(minHeight: 40),
          decoration: BoxDecoration(
            color: SqColors.surfaceSubtle,
            border: Border(
              bottom: BorderSide(color: SqColors.borderStrong, width: 1.2),
            ),
          ),
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: headerCells,
            ),
          ),
        ),
        Expanded(
          child: ListView.builder(
            itemCount: itemCount,
            itemBuilder: (context, index) {
              final row = rowBuilder(index);
              return Semantics(
                container: true,
                label: row.semanticLabel,
                child: Material(
                  color: index.isEven
                      ? SqColors.canvas
                      : SqColors.surfaceSubtle.withValues(alpha: 0.45),
                  child: InkWell(
                    onTap: row.onTap,
                    onLongPress: row.onLongPress,
                    child: Container(
                      constraints: const BoxConstraints(minHeight: 56),
                      decoration: BoxDecoration(
                        border: Border(
                          bottom: BorderSide(color: SqColors.hairline),
                        ),
                      ),
                      child: IntrinsicHeight(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: row.cells,
                        ),
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        Container(
          constraints: const BoxConstraints(minHeight: 32),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          alignment: Alignment.centerLeft,
          decoration: BoxDecoration(
            color: SqColors.canvas,
            border: Border(top: BorderSide(color: SqColors.hairline)),
          ),
          child: Text(
            helperText,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: SqText.caption.copyWith(
              fontSize: 12.5,
              color: SqColors.inkSecondary,
            ),
          ),
        ),
        Container(
          constraints: const BoxConstraints(minHeight: 44),
          decoration: BoxDecoration(
            color: SqColors.surfaceSubtle,
            border: Border(
              top: BorderSide(color: SqColors.borderStrong, width: 1.2),
            ),
          ),
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: footerCells,
            ),
          ),
        ),
      ],
    );
  }
}

class _ExcelCell extends StatelessWidget {
  const _ExcelCell({
    this.width,
    this.flex,
    this.text,
    this.child,
    this.style,
    this.align = TextAlign.left,
    this.showRightBorder = true,
    this.scaleDown = false,
    this.padding = const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
  }) : assert(width != null || flex != null);

  final double? width;
  final int? flex;
  final String? text;
  final Widget? child;
  final TextStyle? style;
  final TextAlign align;
  final bool showRightBorder;
  final bool scaleDown;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final alignment = switch (align) {
      TextAlign.right => Alignment.centerRight,
      TextAlign.center => Alignment.center,
      _ => Alignment.centerLeft,
    };

    final innerText = Text(
      text ?? '',
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      textAlign: align,
      style: style ?? SqText.rowTitle.copyWith(fontSize: 14.5),
    );

    final content = child ??
        (scaleDown
            ? FittedBox(
                fit: BoxFit.scaleDown,
                alignment: alignment,
                child: innerText,
              )
            : innerText);

    final box = Container(
      width: width,
      padding: padding,
      alignment: alignment,
      decoration: showRightBorder
          ? BoxDecoration(
              border: Border(right: BorderSide(color: SqColors.hairline)),
            )
          : null,
      child: content,
    );

    if (flex != null) {
      return Expanded(flex: flex!, child: box);
    }
    return box;
  }
}
