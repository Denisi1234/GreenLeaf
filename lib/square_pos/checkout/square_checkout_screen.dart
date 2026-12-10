import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../service/barcode_scan_service.dart';
import '../../service/pos_local_store.dart';
import '../../ui/home/widgets/sales_dashboard_view_model.dart';
import '../../ui/models/product_item.dart';
import '../../utils/currency_formatter.dart';
import '../../utils/quantity_formatter.dart';
import '../core/square_core.dart';
import '../more/square_cash_drawer_screen.dart';
import '../payment/square_tender_screen.dart';
import '../shell/square_quick_switch_sheet.dart';
import 'square_catalog_views.dart';
import 'square_keypad_tab.dart';
import 'square_measurement_sheet.dart';
import 'square_review_sale_sheet.dart';
import 'square_saved_baskets_sheet.dart';

enum _RegisterMode { library, favorites, keypad }

/// Register for catalog items and custom amounts.
class SquareCheckoutScreen extends StatefulWidget {
  const SquareCheckoutScreen({super.key, this.onOpenItems});

  final VoidCallback? onOpenItems;

  @override
  State<SquareCheckoutScreen> createState() => _SquareCheckoutScreenState();
}

class _SquareCheckoutScreenState extends State<SquareCheckoutScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  late final SalesDashboardViewModel _vm;

  _RegisterMode _mode = _RegisterMode.library;
  String _lastDefaultMode = 'library';
  bool? _useGrid;
  String _keypadDigits = '';
  String _keypadNote = '';
  String? _selectedCustomer;
  double _discountAmount = 0;
  String? _discountLabel;
  bool _taxExempt = false;

  void _onBackspaceKeypad() {
    if (_keypadDigits.isEmpty) return;
    setState(
      () =>
          _keypadDigits = _keypadDigits.substring(0, _keypadDigits.length - 1),
    );
  }

  static _RegisterMode _tabForMode(String mode) => switch (mode) {
    'keypad' => _RegisterMode.keypad,
    'favorites' => _RegisterMode.favorites,
    _ => _RegisterMode.library,
  };

  @override
  void initState() {
    super.initState();
    final store = context.read<PosLocalStore>();
    _vm = SalesDashboardViewModel(store: store);
    _lastDefaultMode = store.storePreferences.defaultCheckoutMode;
    _mode = _tabForMode(_lastDefaultMode);
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    _vm.dispose();
    super.dispose();
  }

  double get _keypadAmount => double.tryParse(_keypadDigits) ?? 0;

  void _onDigit(String d) {
    if (_keypadDigits.length + d.length > 9) return;
    if (_keypadDigits.isEmpty && (d == '0' || d == '00')) return;
    setState(() => _keypadDigits += d);
  }

  void _onClearKeypad() {
    setState(() {
      _keypadDigits = '';
      _keypadNote = '';
    });
  }

  bool _addKeypadCustomAmount() {
    final amount = _keypadAmount;
    if (amount <= 0) return false;
    final store = context.read<PosLocalStore>();
    final sw = store.languageCode == 'sw';
    final label = _keypadNote.trim().isNotEmpty
        ? _keypadNote.trim()
        : (sw ? 'Kiasi maalum' : 'Custom amount');
    final item = ProductItem(
      label,
      '',
      amount.toStringAsFixed(0),
      ProductArtType.coke,
      code: 'CUSTOM-${DateTime.now().millisecondsSinceEpoch}',
      category: 'Custom',
      customPrice: amount,
    );
    HapticFeedback.lightImpact();
    if (!store.addToCart(item)) {
      showSqToast(
        context,
        sw ? 'Imeshindikana kuongeza kiasi' : 'Could not add amount',
        isError: true,
      );
      return false;
    }
    _onClearKeypad();
    return true;
  }

  Future<void> _editKeypadNote() async {
    final sw = context.read<PosLocalStore>().languageCode == 'sw';
    final ctrl = TextEditingController(text: _keypadNote);
    final saved = await showModalBottomSheet<String>(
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
                  title: sw ? 'Maelezo' : 'Add note',
                  actionLabel: sw ? 'Hifadhi' : 'Done',
                  onAction: () => Navigator.of(ctx).pop(ctrl.text.trim()),
                ),
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: TextField(
                    controller: ctrl,
                    autofocus: true,
                    textInputAction: TextInputAction.done,
                    onSubmitted: (v) => Navigator.of(ctx).pop(v.trim()),
                    decoration: InputDecoration(
                      hintText: sw
                          ? 'Andika maelezo ya mauzo...'
                          : 'Add a note for this amount...',
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (saved != null && mounted) {
      setState(() => _keypadNote = saved);
    }
  }

  Future<void> _handleOutOfStockTap(ProductItem product) async {
    final store = context.read<PosLocalStore>();
    final sw = store.languageCode == 'sw';
    final inSale = store.cartQuantityForProduct(product) > 0;
    HapticFeedback.heavyImpact();
    showSqToast(
      context,
      inSale
          ? (sw
                ? 'Bidhaa zote zilizopo zimo kwenye kapu'
                : 'All available units are already in this sale')
          : (sw
                ? '${product.name} imeisha stoo'
                : '${product.name} is out of stock'),
      isError: true,
    );
  }

  Future<void> _toggleFavorite(ProductItem product) async {
    final code = product.code?.trim() ?? '';
    if (code.isEmpty) return;
    final store = context.read<PosLocalStore>();
    HapticFeedback.selectionClick();
    await store.toggleFavoriteProduct(code);
  }

  Future<({double quantity, double? customPrice})?> _pickBulkPackQuantity(
    ProductItem product,
    double remaining,
  ) async {
    final store = context.read<PosLocalStore>();
    final sw = store.languageCode == 'sw';
    final currency = store.profile.currency;
    final unit = product.unit.trim().isEmpty ? 'Pcs' : product.unit.trim();
    final packSize = product.packSize ?? 1;
    final packName = product.packName?.trim().isNotEmpty == true
        ? product.packName!.trim()
        : (sw ? 'Pakiti' : 'Pack');
    final packTotal = product.effectivePackPrice;
    final packUnitPrice = product.effectivePackUnitPrice;

    return showModalBottomSheet<({double quantity, double? customPrice})>(
      context: context,
      backgroundColor: SqColors.surface,
      builder: (sheetCtx) => SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SqModalHeader(title: product.name),
            SqRow(
              minHeight: 60,
              title: '1 $unit',
              subtitle: sw ? 'Uza kwa kipimo kimoja' : 'Sell single unit',
              trailingText: formatMoney(product.priceValue, currency),
              showChevron: true,
              onTap: () => Navigator.of(sheetCtx)
                  .pop((quantity: 1.0, customPrice: null)),
            ),
            if (!product.trackStock || remaining + 0.0001 >= packSize)
              SqRow(
                minHeight: 60,
                title: '1 $packName (${formatQuantity(packSize)} $unit)',
                subtitle: sw ? 'Uza kwa pakiti/katoni' : 'Sell bulk pack',
                trailingText: formatMoney(packTotal, currency),
                showChevron: true,
                onTap: () => Navigator.of(sheetCtx)
                    .pop((quantity: packSize, customPrice: packUnitPrice)),
              ),
            if (!product.trackStock || remaining + 0.0001 >= packSize * 2)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final mult in const [2, 3, 5])
                      if (!product.trackStock ||
                          remaining + 0.0001 >= packSize * mult)
                        SqFilterChip(
                          label: '$mult × $packName',
                          selected: false,
                          onTap: () => Navigator.of(sheetCtx).pop(
                            (
                              quantity: packSize * mult,
                              customPrice: packUnitPrice,
                            ),
                          ),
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

  Future<void> _handleProductTap(ProductItem product) async {
    final store = context.read<PosLocalStore>();
    final sw = store.languageCode == 'sw';

    if (product.isExpired) {
      final expIso = formatExpiryDateIso(product.expiryDate!);
      final proceed = await showSqConfirmSheet(
        context,
        title: sw ? 'Bidhaa imeisha muda!' : 'Item expired!',
        message: sw
            ? '${product.name} ilifika mwisho wa matumizi ($expIso). Bado unataka kuiuza?'
            : '${product.name} expired on $expIso. Sell anyway?',
        cancelLabel: sw ? 'Ghairi' : 'Cancel',
        confirmLabel: sw ? 'Endelea' : 'Sell anyway',
      );
      if (!proceed || !mounted) return;
    }

    final inCart = store.cartQuantityForProduct(product);
    final remaining = product.isAmountOnly
        ? roundQuantity(
            store.availableStockForProduct(product) -
                store.cartAmountForProduct(product),
          )
        : roundQuantity(store.availableStockForProduct(product) - inCart);

    if (product.isAmountOnly) {
      final amt = await SquareAmountSaleSheet.show(
        context,
        product: product,
        remainingPool: remaining,
      );
      if (amt == null || !mounted) return;
      final ok = store.addToCartQuantity(product, 1.0, customPrice: amt);
      if (!ok) return;
      HapticFeedback.lightImpact();
      showSqToast(
        context,
        sw ? '${product.name} imeongezwa' : 'Added ${product.name}',
      );
      return;
    }

    if (product.trackStock && remaining <= 0) {
      await _handleOutOfStockTap(product);
      return;
    }

    if (product.allowFractional) {
      final res = await SquareMeasurementSheet.show(
        context,
        product: product,
        availableStock: remaining,
      );
      if (res == null || !mounted) return;
      final ok = store.addToCartQuantity(
        product,
        res.quantity,
        customPrice: res.customPrice,
      );
      if (!ok) return;
      HapticFeedback.lightImpact();
      showSqToast(
        context,
        sw ? '${product.name} imeongezwa' : 'Added ${product.name}',
      );
      return;
    }

    if (product.packSize != null &&
        product.packSize! > 1 &&
        (!product.trackStock || remaining + 0.0001 >= product.packSize!)) {
      final chosen = await _pickBulkPackQuantity(product, remaining);
      if (chosen == null || !mounted) return;
      HapticFeedback.lightImpact();
      store.addToCartQuantity(
        product,
        chosen.quantity,
        customPrice: chosen.customPrice,
      );
      return;
    }

    HapticFeedback.lightImpact();
    store.addToCart(product);
  }

  Future<void> _scanBarcode() async {
    final scanned = await BarcodeScanService.instance.scan(context);
    if (scanned == null || !mounted) return;
    await _handleBarcode(scanned);
  }

  Future<void> _handleBarcode(String rawCode) async {
    final store = context.read<PosLocalStore>();
    final sw = store.languageCode == 'sw';
    final match = store.findProductByBarcode(rawCode);
    if (match == null) {
      showSqToast(
        context,
        sw
            ? 'Bidhaa yenye msimbo "${rawCode.trim()}" haikupatikana'
            : 'No item matches "${rawCode.trim()}"',
        isError: true,
      );
      return;
    }
    await _handleProductTap(match);
    _searchCtrl.clear();
    _vm.setSearchQuery('');
  }

  void _openReviewSale() {
    final store = context.read<PosLocalStore>();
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
      onCharge: () => _openCharge(includeKeypad: false),
    );
  }

  Future<void> _openCharge({bool includeKeypad = true}) async {
    final store = context.read<PosLocalStore>();
    if (includeKeypad &&
        _mode == _RegisterMode.keypad &&
        _keypadAmount > 0 &&
        !_addKeypadCustomAmount()) {
      return;
    }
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

  Future<void> _holdCurrentSale(BuildContext context, bool sw) async {
    final held = await SquareSaveTicketSheet.show(
      context,
      initialCustomerName: _selectedCustomer,
    );
    if (held == null || !context.mounted) return;
    setState(() {
      _selectedCustomer = null;
      _discountAmount = 0;
      _discountLabel = null;
      _taxExempt = false;
    });
    final label = held.customerName?.trim().isNotEmpty == true
        ? held.customerName!.trim()
        : held.id;
    showSqToast(
      context,
      sw ? 'Tiketi imehifadhiwa ($label)' : 'Saved ticket ($label)',
    );
  }

  Future<void> _openSavedBaskets(BuildContext context) async {
    final resumed = await SquareSavedBasketsSheet.show(context);
    if (resumed != null &&
        resumed.customerName?.trim().isNotEmpty == true &&
        context.mounted) {
      setState(() => _selectedCustomer = resumed.customerName!.trim());
    }
  }

  Future<void> _onHoldButtonTap(
    BuildContext context,
    PosLocalStore store,
    bool hasCart,
    bool sw,
  ) async {
    if (!hasCart) {
      await _openSavedBaskets(context);
      return;
    }
    if (store.suspendedSales.isEmpty) {
      await _holdCurrentSale(context, sw);
      return;
    }
    final choice = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: SqColors.surface,
      builder: (sheetCtx) => SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SqModalHeader(
              title: sw ? 'Hifadhi & Makapu' : 'Hold & saved baskets',
            ),
            SqRow(
              leading: Icon(
                Icons.bookmark_add_outlined,
                size: 20,
                color: SqColors.ink,
              ),
              title:
                  sw ? 'Hifadhi mauzo ya sasa (Hold)' : 'Hold current sale',
              subtitle: sw
                  ? 'Weka kapu hili pembeni umhudumie mwingine'
                  : 'Pause this basket and start a new sale',
              showChevron: true,
              onTap: () => Navigator.of(sheetCtx).pop('hold'),
            ),
            SqRow(
              leading: Icon(
                Icons.bookmarks_outlined,
                size: 20,
                color: SqColors.ink,
              ),
              title:
                  '${sw ? 'Makapu yaliyohifadhiwa' : 'Saved baskets'} (${store.suspendedSales.length})',
              subtitle:
                  sw ? 'Fungua na uendelee na mauzo' : 'Resume a held basket',
              showDivider: false,
              showChevron: true,
              onTap: () => Navigator.of(sheetCtx).pop('held'),
            ),
            const SizedBox(height: SqSpace.sm),
          ],
        ),
      ),
    );
    if (!context.mounted || choice == null) return;
    if (choice == 'hold') {
      await _holdCurrentSale(context, sw);
    } else if (choice == 'held') {
      await _openSavedBaskets(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    SqThemeScope.watch(context);
    final store = context.watch<PosLocalStore>();
    final preferredMode = store.storePreferences.defaultCheckoutMode;
    if (preferredMode != _lastDefaultMode) {
      _lastDefaultMode = preferredMode;
      _mode = _tabForMode(preferredMode);
    }
    final sw = store.languageCode == 'sw';
    final currency = store.profile.currency;

    final location = store.activeStoreName.trim();
    final register =
        (store.openShift?.register ??
                store.storePreferences.defaultRegisterName)
            .trim();
    final registerLabel = {
      location,
      register,
    }.where((s) => s.isNotEmpty).join('  /  ');

    return ListenableBuilder(
      listenable: _vm,
      builder: (context, _) {
        final favorites = _mode == _RegisterMode.favorites;
        final favoriteCodes = store.storePreferences.favoriteProductCodes
            .toSet();
        final filtered = _vm.filteredProducts;
        final products = favorites
            ? filtered
                  .where((p) => favoriteCodes.contains(p.code?.trim()))
                  .toList()
            : filtered;
        final hasFilter =
            _vm.searchQuery.trim().isNotEmpty || _vm.selectedCategory != 'All';
        final categories = _vm.availableCategories;
        final hasCart = store.cartItems.isNotEmpty;
        final pendingKeypad = _mode == _RegisterMode.keypad && _keypadAmount > 0
            ? _keypadAmount
            : 0.0;
        final rawTotal = store.cartTotal + pendingKeypad;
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
        final taxableSub =
            store.cartItems.fold<double>(0.0, (sum, item) {
              final code = item.code ?? '';
              if (code.isNotEmpty && exemptCodes.contains(code)) return sum;
              return sum + item.lineTotal;
            }) +
            pendingKeypad;
        final taxableNet = (_taxExempt || rawTotal <= 0)
            ? 0.0
            : netAfterDiscount * (taxableSub / rawTotal);
        final taxAdded = _taxExempt
            ? 0.0
            : store.taxSettings.taxFromNet(taxableNet);
        final totalWithKeypad =
            ((netAfterDiscount + taxAdded) * 100).round() / 100;
        final canCharge = totalWithKeypad > 0 || rawTotal > 0;
        final needsOpenShift =
            store.storePreferences.requireOpenShiftForSales &&
            store.openShift == null;
        final activeCashier = store.currentUser?.name.trim().isNotEmpty == true
            ? store.currentUser!.name.trim()
            : (store.profile.ownerName.isNotEmpty
                  ? store.profile.ownerName
                  : '');

        return LayoutBuilder(
          builder: (context, constraints) {
            final showTicket = constraints.maxWidth >= 770;
            final grid = _useGrid ?? constraints.maxWidth >= 600;
            final charge = SqPrimaryPillButton(
              label:
                  '${sw ? 'Lipa' : 'Charge'} ${formatMoney(totalWithKeypad, currency)}',
              onPressed: canCharge ? _openCharge : null,
            );
            final counter = Column(
              children: [
                SafeArea(
                  bottom: false,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Whisper-quiet Square hardware & register status strip
                      Tooltip(
                        message: sw
                            ? 'Hali ya rejista, droo na printa'
                            : 'Register shift, drawer & printer status',
                        child: InkWell(
                          onTap: () => SquareRegisterStatusSheet.show(context),
                          child: Container(
                          height: 28,
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          alignment: Alignment.center,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                store.openShift != null
                                    ? SqIcons.check
                                    : Icons.circle,
                                size: store.openShift != null ? 13 : 7,
                                color: store.openShift != null
                                    ? SqColors.positiveFg
                                    : SqColors.inkMuted,
                              ),
                              const SizedBox(width: 5),
                              Flexible(
                                child: Text(
                                  [
                                    if (registerLabel.isNotEmpty) registerLabel,
                                    if (store.openShift != null)
                                      (sw ? 'Zamu wazi' : 'Shift open'),
                                    if (store.storePreferences
                                        .thermalPrinterAddress
                                        .trim()
                                        .isNotEmpty)
                                      (sw ? 'Printa tayari' : 'Printer ready'),
                                  ].join(' · '),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: SqText.caption.copyWith(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w500,
                                    color: SqColors.inkSecondary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      ),
                      SqModeTabs(
                        tabs: [
                          sw ? 'Orodha' : 'Library',
                          sw ? 'Vipendwa' : 'Favorites',
                          sw ? 'Kikokotoo' : 'Keypad',
                        ],
                        selectedIndex: _mode.index,
                        onSelected: (i) =>
                            setState(() => _mode = _RegisterMode.values[i]),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (activeCashier.isNotEmpty &&
                                store.staffMembers.length > 1) ...[
                              SqTileButton(
                                icon: SqIcons.staff,
                                tooltip: sw ? 'Badili mhudumu' : 'Switch cashier',
                                onTap: () =>
                                    SquareQuickSwitchSheet.show(context),
                              ),
                              const SizedBox(width: 6),
                            ],
                            SqTileButton(
                              icon: Icons.bookmark_border_rounded,
                              badgeCount: store.suspendedSales.length,
                              tooltip: hasCart
                                  ? (sw
                                      ? 'Hifadhi mauzo (Hold) / Makapu'
                                      : 'Hold sale / Saved baskets')
                                  : (sw
                                      ? 'Makapu yaliyohifadhiwa'
                                      : 'Saved baskets'),
                              onTap: () => _onHoldButtonTap(
                                context,
                                store,
                                hasCart,
                                sw,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Stack(
                              clipBehavior: Clip.none,
                              children: [
                                SizedBox(
                                  width: 36,
                                  height: 36,
                                  child: Material(
                                    color: SqColors.pillFill,
                                    borderRadius:
                                        BorderRadius.circular(SqRadius.md),
                                    clipBehavior: Clip.antiAlias,
                                    child: PopupMenuButton<String>(
                                      tooltip:
                                          sw ? 'Chaguo zaidi' : 'More options',
                                      padding: EdgeInsets.zero,
                                      icon: Icon(
                                        SqIcons.overflow,
                                        size: 19,
                                        color: SqColors.ink,
                                      ),
                                      onSelected: (val) async {
                                        if (val == 'status') {
                                          await SquareRegisterStatusSheet.show(
                                            context,
                                          );
                                        } else if (val == 'hold') {
                                          await _holdCurrentSale(context, sw);
                                        } else if (val == 'held') {
                                          await _openSavedBaskets(context);
                                        } else if (val == 'clear') {
                                          await store.clearCart();
                                          if (mounted) {
                                            setState(() {
                                              _selectedCustomer = null;
                                              _discountAmount = 0;
                                              _discountLabel = null;
                                              _taxExempt = false;
                                            });
                                          }
                                        } else if (val == 'items') {
                                          widget.onOpenItems?.call();
                                        }
                                      },
                                      itemBuilder: (_) => [
                                        PopupMenuItem(
                                          value: 'status',
                                          child: Text(
                                            '$registerLabel · ${sw ? 'Hali ya rejista' : 'Register status'}',
                                          ),
                                        ),
                                        if (hasCart)
                                          PopupMenuItem(
                                            value: 'hold',
                                            child: Text(
                                              sw ? 'Hifadhi kapu' : 'Save basket',
                                            ),
                                          ),
                                        PopupMenuItem(
                                          value: 'held',
                                          child: Text(
                                            store.suspendedSales.isEmpty
                                                ? (sw
                                                    ? 'Makapu yaliyohifadhiwa'
                                                    : 'Saved baskets')
                                                : '${sw ? 'Makapu' : 'Saved baskets'} (${store.suspendedSales.length})',
                                          ),
                                        ),
                                        if (widget.onOpenItems != null)
                                          PopupMenuItem(
                                            value: 'items',
                                            child: Text(
                                              sw
                                                  ? 'Simamia bidhaa'
                                                  : 'Manage items',
                                            ),
                                          ),
                                        if (hasCart) ...[
                                          const PopupMenuDivider(),
                                          PopupMenuItem(
                                            value: 'clear',
                                            child: Text(
                                              sw ? 'Futa mauzo' : 'Clear sale',
                                              style: TextStyle(
                                                color: SqColors.negativeFg,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                ),
                                if (store.suspendedSales.isNotEmpty)
                                  Positioned(
                                    top: -4,
                                    right: -4,
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 5,
                                        vertical: 1,
                                      ),
                                      decoration: BoxDecoration(
                                        color: SqColors.primary,
                                        borderRadius: BorderRadius.circular(99),
                                      ),
                                      child: Text(
                                        '${store.suspendedSales.length}',
                                        style: TextStyle(
                                          color: SqColors.onPrimary,
                                          fontSize: 9.5,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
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
                if (needsOpenShift)
                  InkWell(
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const SquareCashDrawerScreen(),
                      ),
                    ),
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 9,
                      ),
                      decoration: BoxDecoration(
                        color: SqColors.warningBg,
                        border: Border(
                          bottom: BorderSide(color: SqColors.divider),
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            SqIcons.register,
                            size: 16,
                            color: SqColors.warningFg,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              sw
                                  ? 'Zamu ya droo inahitajika kabla ya mauzo'
                                  : 'Open a drawer shift to take sales',
                              style: SqText.rowSubtitle.copyWith(
                                color: SqColors.warningFg,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          Text(
                            sw ? 'Fungua' : 'Start shift',
                            style: SqText.button.copyWith(
                              fontSize: 13,
                              color: SqColors.warningFg,
                              decoration: TextDecoration.underline,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                // 3. Body Content for Keypad / Library / Favorites
                Expanded(
                  child: _mode == _RegisterMode.keypad
                      ? SquareKeypadTab(
                          digits: _keypadDigits,
                          currency: currency,
                          note: _keypadNote,
                          isSwahili: sw,
                          onDigit: _onDigit,
                          onClear: _onClearKeypad,
                          onAddAmount: _addKeypadCustomAmount,
                          onEditNote: _editKeypadNote,
                          onBackspace: _onBackspaceKeypad,
                        )
                      : Column(
                          children: [
                            Padding(
                              padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: SqSearchField(
                                      controller: _searchCtrl,
                                      hintText: sw
                                          ? 'Tafuta bidhaa au barcode'
                                          : 'Search items or barcode',
                                      onChanged: _vm.setSearchQuery,
                                      onScanTap: _scanBarcode,
                                      onSubmitted: (val) {
                                        if (store.findProductByBarcode(val) !=
                                            null) {
                                          _handleBarcode(val);
                                        }
                                      },
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  SqTileButton(
                                    size: 40,
                                    icon: grid
                                        ? Icons.view_list_outlined
                                        : Icons.grid_view_outlined,
                                    tooltip: grid
                                        ? (sw ? 'Onyesha orodha' : 'Show list')
                                        : (sw ? 'Onyesha gridi' : 'Show grid'),
                                    onTap: () =>
                                        setState(() => _useGrid = !grid),
                                  ),
                                ],
                              ),
                            ),
                            if (categories.length > 1) ...[
                              SizedBox(
                                height: SqSize.chipBarHeight,
                                child: ListView.separated(
                                  scrollDirection: Axis.horizontal,
                                  padding: const EdgeInsets.fromLTRB(
                                    16,
                                    0,
                                    16,
                                    8,
                                  ),
                                  itemCount: categories.length,
                                  separatorBuilder: (_, __) =>
                                      const SizedBox(width: 8),
                                  itemBuilder: (_, i) {
                                    final cat = categories[i];
                                    return SqFilterChip(
                                      label: i == 0
                                          ? (sw ? 'Zote' : 'All')
                                          : cat,
                                      selected: _vm.selectedCategory == cat,
                                      onTap: () => _vm.setSelectedCategory(cat),
                                    );
                                  },
                                ),
                              ),
                            ],
                            Divider(
                              height: 1,
                              thickness: 1,
                              color: SqColors.hairline,
                            ),
                            Expanded(
                              child: products.isEmpty
                                  ? Center(
                                      child: SingleChildScrollView(
                                        padding: const EdgeInsets.all(SqSpace.xl),
                                        child: Column(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(
                                              SqIcons.items,
                                              size: 38,
                                              color: SqColors.inkMuted,
                                            ),
                                            const SizedBox(height: SqSpace.md),
                                            Text(
                                              store.products.isEmpty
                                                  ? (sw
                                                        ? 'Hakuna bidhaa bado'
                                                        : 'No items yet')
                                                  : hasFilter
                                                  ? (sw
                                                        ? 'Hakuna bidhaa inayolingana'
                                                        : 'No matching items')
                                                  : (sw
                                                        ? 'Hakuna vipendwa bado'
                                                        : 'No favorites yet'),
                                              style: SqText.modalTitle,
                                            ),
                                            if (store.products.isEmpty) ...[
                                              const SizedBox(height: SqSpace.sm),
                                              Text(
                                                sw
                                                    ? 'Orodha ya duka hili haina bidhaa bado. Ongeza bidhaa ya kwanza au tumia Kikokotoo kuuza.'
                                                    : 'Your store catalog is empty. Add your first product or switch to Keypad for custom amount sales.',
                                                textAlign: TextAlign.center,
                                                style: SqText.rowSubtitle,
                                              ),
                                            ] else if (favorites &&
                                                !hasFilter &&
                                                store.products.isNotEmpty)
                                              Padding(
                                                padding: const EdgeInsets.only(
                                                  top: 6,
                                                ),
                                                child: Text(
                                                  sw
                                                      ? 'Bonyeza kwa muda mrefu bidhaa kwenye Orodha ili kuiweka hapa.'
                                                      : 'Long-press any item in Library to pin it here.',
                                                  textAlign: TextAlign.center,
                                                  style: SqText.rowSubtitle,
                                                ),
                                              ),
                                            const SizedBox(height: SqSpace.lg),
                                            if (store.products.isEmpty &&
                                                widget.onOpenItems != null)
                                              SqPrimaryPillButton(
                                                height: SqSize.controlHeight,
                                                label: sw
                                                    ? 'Ongeza bidhaa ya kwanza'
                                                    : 'Add your first product',
                                                onPressed: widget.onOpenItems,
                                              )
                                            else if (hasFilter)
                                              TextButton(
                                                onPressed: () {
                                                  _searchCtrl.clear();
                                                  _vm.resetFilters();
                                                },
                                                child: Text(
                                                  sw
                                                      ? 'Ondoa vichujio'
                                                      : 'Clear filters',
                                                ),
                                              )
                                            else if (favorites &&
                                                store.products.isNotEmpty)
                                              TextButton(
                                                onPressed: () => setState(
                                                  () => _mode =
                                                      _RegisterMode.library,
                                                ),
                                                child: Text(
                                                  sw
                                                      ? 'Angalia bidhaa'
                                                      : 'Browse items',
                                                ),
                                              ),
                                          ],
                                        ),
                                      ),
                                    )
                                  : RegisterCatalog(
                                      products: products,
                                      grid: grid,
                                      onProductTap: _handleProductTap,
                                      onToggleFavorite: _toggleFavorite,
                                      onOutOfStockTap: _handleOutOfStockTap,
                                      favoriteCodes: favoriteCodes,
                                    ),
                            ),
                          ],
                        ),
                ),

                if (!showTicket)
                  Container(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
                    decoration: BoxDecoration(
                      color: SqColors.canvas,
                      border: Border(top: BorderSide(color: SqColors.divider)),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (hasCart) ...[
                          SqSecondaryPillButton(
                            height: 40,
                            label: sw ? 'Kagua mauzo' : 'Review sale',
                            badgeCount: store.cartCount,
                            onPressed: _openReviewSale,
                          ),
                          const SizedBox(height: 8),
                        ],
                        charge,
                      ],
                    ),
                  ),
              ],
            );
            return Scaffold(
              body: Row(
                children: [
                  Expanded(child: counter),
                  if (showTicket) ...[
                    const VerticalDivider(width: 1),
                    SizedBox(
                      width: (constraints.maxWidth * 0.32)
                          .clamp(300.0, 400.0)
                          .toDouble(),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Expanded(
                            child: SquareReviewSaleSheet(
                              embedded: true,
                              pendingAmount: _mode == _RegisterMode.keypad
                                  ? _keypadAmount
                                  : 0,
                              selectedCustomer: _selectedCustomer,
                              discountAmount: _discountAmount,
                              discountLabel: _discountLabel,
                              taxExempt: _taxExempt,
                              onCustomerChanged: (c) =>
                                  setState(() => _selectedCustomer = c),
                              onDiscountChanged: (amt, lbl) => setState(() {
                                _discountAmount = amt;
                                _discountLabel = lbl;
                              }),
                              onTaxExemptChanged: (v) =>
                                  setState(() => _taxExempt = v),
                              onCharge: _openCharge,
                            ),
                          ),
                          SafeArea(
                            top: false,
                            child: Padding(
                              padding: const EdgeInsets.all(16),
                              child: charge,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            );
          },
        );
      },
    );
  }
}
