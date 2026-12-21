part of '../pos_local_store.dart';

/// Cart operations, suspended sales and inventory management for [PosLocalStore].
mixin PosCartInventoryStore on ChangeNotifier {
  String get _activeStoreId;
  PosLocalDatabase get _database;
  PhpApiClient? get cloudApi;
  bool get _disposed;
  set _lastPersistenceError(String? value);
  bool hasPermission(String permission);
  List<ProductItem> get _products;
  List<ProductItem> get _cartItems;
  List<ProductItem> get cartItems;
  List<InventoryProductItem> get _allInventory;
  List<SuspendedSale> get _suspendedSales;
  set _cartCount(int value);
  set _cartTotal(double value);
  StorePreferences get _storePreferences;
  Future<void> writeAutoBackupSnapshot();
  Future<AuditLogEntry> recordAuditEvent({
    required AuditModule module,
    required String action,
    AuditSeverity severity = AuditSeverity.info,
    required String entityType,
    String entityId = '',
    String entityLabel = '',
    required String summary,
    Map<String, String> beforeValues = const <String, String>{},
    Map<String, String> afterValues = const <String, String>{},
    Map<String, String> metadata = const <String, String>{},
    String? actorIdOverride,
    String? actorNameOverride,
    String? actorRoleOverride,
  });

  /// Looks up a sellable product matching a scanned or typed barcode/SKU.
  ProductItem? findProductByBarcode(String rawCode) {
    final needle = rawCode.trim().toLowerCase();
    if (needle.isEmpty) return null;
    for (final item in _allInventory) {
      if (item.code.trim().toLowerCase() == needle) {
        return _toProductItem(item);
      }
      final barcode =
          item.categoryData['barcode']?.toString().trim().toLowerCase();
      if (barcode != null && barcode == needle) {
        return _toProductItem(item);
      }
    }
    for (final product in _products) {
      if (product.code?.trim().toLowerCase() == needle) {
        return product;
      }
    }
    return null;
  }

  double cartQuantityForProduct(ProductItem product) {
    return roundQuantity(
      cartItems
          .where(_sameProduct(product))
          .fold<double>(0.0, (sum, item) => sum + item.quantity),
    );
  }

  double cartAmountForProduct(ProductItem product) {
    return roundQuantity(
      cartItems
          .where(_sameProduct(product))
          .fold<double>(0.0, (sum, item) => sum + item.lineTotal),
    );
  }

  bool _samePrice(double? a, double? b) {
    if (a == null && b == null) return true;
    if (a != null && b != null) return (a - b).abs() < 0.001;
    return false;
  }

  bool addToCart(ProductItem product) {
    return addToCartQuantity(
      product,
      product.quantity,
      customPrice: product.customPrice,
    );
  }

  bool addToCartQuantity(
    ProductItem product,
    double quantity, {
    double? customPrice,
  }) {
    if (quantity <= 0 || !quantity.isFinite) return false;
    final normalizedQty = roundQuantity(quantity);
    if (normalizedQty <= 0) return false;
    final effectiveCustomPrice = customPrice ?? product.customPrice;

    final inventoryIndex = _findInventoryIndex(product);
    if (inventoryIndex != -1) {
      final inv = _allInventory[inventoryIndex];
      final enforceStockLimit = !inv.isAmountOnly && inv.trackStock;
      if (enforceStockLimit) {
        final availableStock = inv.stockCount;
        final currentCartQuantity = cartQuantityForProduct(product);
        if (availableStock <= 0 ||
            roundQuantity(currentCartQuantity + normalizedQty) >
                availableStock + 0.0001) {
          return false;
        }
      }
    }

    final useMeasuredLine = product.allowFractional ||
        product.isAmountOnly ||
        effectiveCustomPrice != null ||
        normalizedQty != normalizedQty.truncateToDouble();

    if (useMeasuredLine) {
      final existingIndex = _cartItems.indexWhere(
        (item) =>
            _sameProduct(product)(item) &&
            _samePrice(item.customPrice, effectiveCustomPrice),
      );
      if (existingIndex != -1) {
        final existing = _cartItems[existingIndex];
        _cartItems[existingIndex] = existing.copyWith(
          quantity: roundQuantity(existing.quantity + normalizedQty),
        );
      } else {
        _cartItems.add(
          product.copyWith(
            quantity: normalizedQty,
            customPrice: effectiveCustomPrice,
            clearCustomPrice: effectiveCustomPrice == null,
          ),
        );
      }
    } else {
      final wholeUnits = normalizedQty.toInt();
      for (var i = 0; i < wholeUnits; i++) {
        _cartItems.add(
          product.copyWith(quantity: 1.0, clearCustomPrice: true),
        );
      }
    }
    _updateCartTotals();
    notifyListeners();
    unawaited(_persistCart());
    return true;
  }

  bool removeQuantityFromCart(
    ProductItem product,
    double quantity, {
    double? customPrice,
  }) {
    if (quantity <= 0 || !quantity.isFinite) return false;
    final normalizedQty = roundQuantity(quantity);
    if (normalizedQty <= 0) return false;

    final index = _cartItems.lastIndexWhere(
      (item) =>
          _sameProduct(product)(item) &&
          _samePrice(item.customPrice, customPrice),
    );
    if (index == -1) return false;

    final target = _cartItems[index];
    if (product.allowFractional ||
        customPrice != null ||
        target.quantity > 1.0001 ||
        normalizedQty != normalizedQty.truncateToDouble()) {
      final next = roundQuantity(target.quantity - normalizedQty);
      if (next > 0) {
        _cartItems[index] = target.copyWith(quantity: next);
      } else {
        _cartItems.removeAt(index);
      }
    } else {
      var remainingToRemove = normalizedQty.round();
      while (remainingToRemove > 0) {
        final idx = _cartItems.lastIndexWhere(
          (item) =>
              _sameProduct(product)(item) &&
              _samePrice(item.customPrice, customPrice),
        );
        if (idx == -1) break;
        _cartItems.removeAt(idx);
        remainingToRemove--;
      }
    }

    _updateCartTotals();
    notifyListeners();
    unawaited(_persistCart());
    return true;
  }

  bool setCartItemQuantity(
    ProductItem product,
    double quantity, {
    double? customPrice,
    double? matchCustomPrice,
  }) {
    if (!quantity.isFinite) return false;
    final normalizedQty = roundQuantity(quantity);
    final matchPrice = matchCustomPrice ?? product.customPrice;

    if (normalizedQty <= 0) {
      final before = _cartItems.length;
      _cartItems.removeWhere(
        (item) =>
            _sameProduct(product)(item) &&
            _samePrice(item.customPrice, matchPrice),
      );
      if (_cartItems.length == before) return false;
      _updateCartTotals();
      notifyListeners();
      unawaited(_persistCart());
      return true;
    }

    final inventoryIndex = _findInventoryIndex(product);
    if (inventoryIndex != -1) {
      final inv = _allInventory[inventoryIndex];
      final enforceStockLimit = !inv.isAmountOnly && inv.trackStock;
      if (enforceStockLimit) {
        final availableStock = inv.stockCount;
        final otherCartQty = _cartItems
            .where(
              (item) =>
                  _sameProduct(product)(item) &&
                  !_samePrice(item.customPrice, matchPrice),
            )
            .fold<double>(0.0, (sum, item) => sum + item.quantity);
        if (availableStock <= 0 ||
            roundQuantity(otherCartQty + normalizedQty) >
                availableStock + 0.0001) {
          return false;
        }
      }
    }

    final firstIndex = _cartItems.indexWhere(
      (item) =>
          _sameProduct(product)(item) &&
          _samePrice(item.customPrice, matchPrice),
    );
    _cartItems.removeWhere(
      (item) =>
          _sameProduct(product)(item) &&
          _samePrice(item.customPrice, matchPrice),
    );

    final useMeasuredLine = product.allowFractional ||
        product.isAmountOnly ||
        customPrice != null ||
        normalizedQty != normalizedQty.truncateToDouble();

    final insertAt = firstIndex == -1
        ? _cartItems.length
        : firstIndex.clamp(0, _cartItems.length);
    if (useMeasuredLine) {
      _cartItems.insert(
        insertAt,
        product.copyWith(
          quantity: normalizedQty,
          customPrice: customPrice,
          clearCustomPrice: customPrice == null,
        ),
      );
    } else {
      final wholeUnits = normalizedQty.toInt();
      for (var i = 0; i < wholeUnits; i++) {
        _cartItems.insert(
          insertAt + i,
          product.copyWith(quantity: 1.0, clearCustomPrice: true),
        );
      }
    }

    _updateCartTotals();
    notifyListeners();
    unawaited(_persistCart());
    return true;
  }

  bool removeSingleFromCart(ProductItem product) {
    if (product.allowFractional || product.customPrice != null) {
      return removeQuantityFromCart(
        product,
        stepForUnit(product.unit, product.allowFractional),
        customPrice: product.customPrice,
      );
    }
    final index = _cartItems.indexWhere(_sameProduct(product));
    if (index == -1) return false;
    final item = _cartItems[index];
    if (item.quantity > 1.0001) {
      _cartItems[index] =
          item.copyWith(quantity: roundQuantity(item.quantity - 1.0));
    } else {
      _cartItems.removeAt(index);
    }
    _updateCartTotals();
    notifyListeners();
    unawaited(_persistCart());
    return true;
  }

  void removeFromCart(int index) {
    if (index < 0 || index >= _cartItems.length) return;
    _cartItems.removeAt(index);
    _updateCartTotals();
    notifyListeners();
    unawaited(_persistCart());
  }

  void updateQuantity(int index, int delta) {
    if (index < 0 || index >= _cartItems.length) return;
    final item = _cartItems[index];
    if (delta > 0) {
      addToCart(item);
      return;
    }

    _cartItems.removeAt(index);
    _updateCartTotals();
    notifyListeners();
    unawaited(_persistCart());
  }

  bool _cartPersistRunning = false;
  bool _cartPersistAgain = false;

  Future<void> _persistCart() async {
    if (_cartPersistRunning) {
      _cartPersistAgain = true;
      return;
    }
    _cartPersistRunning = true;
    try {
      do {
        _cartPersistAgain = false;
        final snapshot = List<ProductItem>.from(_cartItems);
        await _database.replaceCart(snapshot, _activeStoreId);
        _lastPersistenceError = null;
      } while (_cartPersistAgain && !_disposed);
    } catch (error) {
      _lastPersistenceError = error.toString();
    } finally {
      _cartPersistRunning = false;
    }
    if (!_disposed) notifyListeners();
  }

  List<SuspendedSale> get suspendedSales => List.unmodifiable(_suspendedSales);

  /// Holds / parks current cart (OSPOS Suspended Sale pattern)
  Future<SuspendedSale?> suspendCurrentSale(
      {String? customerName, String? comment}) async {
    if (_cartItems.isEmpty) return null;
    final sale = SuspendedSale(
      id: 'HOLD-${DateTime.now().millisecondsSinceEpoch.toString().substring(7)}',
      createdAt: DateTime.now(),
      items: List<ProductItem>.from(_cartItems),
      customerName: customerName,
      comment: comment,
    );
    _suspendedSales.insert(0, sale);
    _cartItems.clear();
    _updateCartTotals();
    notifyListeners();
    await _persistCart();
    await _database.upsertSuspendedSale(sale.toJson(), _activeStoreId);
    return sale;
  }

  /// Resumes a previously suspended sale and puts its items back into the active cart
  Future<void> resumeSuspendedSale(String id) async {
    final index = _suspendedSales.indexWhere((s) => s.id == id);
    if (index == -1) return;
    final sale = _suspendedSales.removeAt(index);
    _cartItems.addAll(sale.items);
    _updateCartTotals();
    notifyListeners();
    await _persistCart();
    await _database.deleteSuspendedSaleRecord(id, _activeStoreId);
  }

  /// Cancels / deletes a suspended sale without resuming it
  Future<void> deleteSuspendedSale(String id) async {
    _suspendedSales.removeWhere((s) => s.id == id);
    notifyListeners();
    await _database.deleteSuspendedSaleRecord(id, _activeStoreId);
  }

  Future<void> clearCart() async {
    _cartItems.clear();
    _updateCartTotals();
    notifyListeners();
    await _persistCart();
  }

  static final RegExp _autoProductCodePattern =
      RegExp(r'^P(\d+)$', caseSensitive: false);

  static bool isAutoProductCode(String code) =>
      _autoProductCodePattern.hasMatch(code.trim());

  /// Computes the next strictly increasing product code (`P001`, `P002`, ...)
  /// above all existing codes and barcodes so already-added or deleted codes
  /// never collide.
  static String computeNextAutoProductCode(
    Iterable<InventoryProductItem> inventory, {
    Iterable<String> extraUsedCodes = const <String>[],
  }) {
    final used = <String>{};
    var maxNumber = 0;

    void inspect(String raw) {
      final normalized = raw.trim().toUpperCase();
      if (normalized.isEmpty) return;
      used.add(normalized);
      final match = _autoProductCodePattern.firstMatch(normalized);
      if (match != null) {
        final numVal = int.tryParse(match.group(1) ?? '');
        if (numVal != null && numVal > maxNumber) {
          maxNumber = numVal;
        }
      }
    }

    for (final item in inventory) {
      inspect(item.code);
      final barcode = item.categoryData['barcode']?.toString();
      if (barcode != null) inspect(barcode);
    }
    for (final code in extraUsedCodes) {
      inspect(code);
    }

    var candidateNumber = maxNumber + 1;
    var candidate = 'P${candidateNumber.toString().padLeft(3, '0')}';
    while (used.contains(candidate)) {
      candidateNumber++;
      candidate = 'P${candidateNumber.toString().padLeft(3, '0')}';
    }
    return candidate;
  }

  String nextAutoProductCode({
    Iterable<String> extraUsedCodes = const <String>[],
  }) =>
      computeNextAutoProductCode(
        _allInventory,
        extraUsedCodes: extraUsedCodes,
      );

  static String _normalizeProductName(String name) =>
      name.trim().replaceAll(RegExp(r'\s+'), ' ').toLowerCase();

  /// Returns an existing product with the same name (ignoring case and extra
  /// spacing), optionally excluding [excludeCode] when editing an item.
  InventoryProductItem? findProductByName(
    String name, {
    String? excludeCode,
  }) {
    final target = _normalizeProductName(name);
    if (target.isEmpty) return null;
    final excluded = excludeCode?.trim().toUpperCase();
    for (final item in _allInventory) {
      if (excluded != null &&
          excluded.isNotEmpty &&
          item.code.trim().toUpperCase() == excluded) {
        continue;
      }
      if (_normalizeProductName(item.name) == target) {
        return item;
      }
    }
    return null;
  }

  Future<InventoryProductItem> addProduct(InventoryProductItem product) async {
    if (!hasPermission('Manage Inventory')) {
      throw StateError('You do not have permission to manage inventory.');
    }
    final duplicate = findProductByName(product.name);
    if (duplicate != null) {
      throw StateError('A product named "${duplicate.name}" already exists.');
    }
    var resolvedProduct = product;
    final trimmedCode = product.code.trim();
    final normalizedUpper = trimmedCode.toUpperCase();
    final codeExists = trimmedCode.isNotEmpty &&
        _allInventory.any(
          (item) => item.code.trim().toUpperCase() == normalizedUpper,
        );
    if (trimmedCode.isEmpty ||
        (codeExists && isAutoProductCode(trimmedCode))) {
      final autoCode = nextAutoProductCode(
        extraUsedCodes: trimmedCode.isEmpty
            ? const <String>[]
            : <String>[trimmedCode],
      );
      resolvedProduct = product.copyWith(code: autoCode);
    } else if (codeExists) {
      throw StateError(
          'A product with this code already exists. Refresh and try again.');
    } else if (trimmedCode != product.code) {
      resolvedProduct = product.copyWith(code: trimmedCode);
    }

    await _database.upsertInventoryItem(resolvedProduct, _activeStoreId);
    _allInventory.insert(0, resolvedProduct);
    _syncProductsFromInventory();
    notifyListeners();
    unawaited(writeAutoBackupSnapshot());
    unawaited(
      recordAuditEvent(
        module: AuditModule.inventory,
        action: 'inventory.added',
        severity: AuditSeverity.info,
        entityType: 'Product',
        entityId: resolvedProduct.code,
        entityLabel: resolvedProduct.name,
        summary:
            'Added product ${resolvedProduct.name} (${resolvedProduct.code}) at ${resolvedProduct.sellingPrice.toStringAsFixed(0)} TSh, qty ${formatQuantity(resolvedProduct.stockCount)} ${resolvedProduct.unit}',
        afterValues: {
          'Name': resolvedProduct.name,
          'Category': resolvedProduct.category,
          'Cost Price': resolvedProduct.purchasePrice.toStringAsFixed(2),
          'Selling Price': resolvedProduct.sellingPrice.toStringAsFixed(2),
          'Stock':
              '${formatQuantity(resolvedProduct.stockCount)} ${resolvedProduct.unit}',
        },
      ),
    );
    return resolvedProduct;
  }

  Future<void> updateProduct(InventoryProductItem product) async {
    if (!hasPermission('Manage Inventory')) {
      throw StateError('You do not have permission to manage inventory.');
    }
    final index = _allInventory.indexWhere((item) => item.code == product.code);
    if (index != -1) {
      final duplicate = findProductByName(
        product.name,
        excludeCode: product.code,
      );
      if (duplicate != null) {
        throw StateError('A product named "${duplicate.name}" already exists.');
      }
      final previous = _allInventory[index];
      await _database.upsertInventoryItem(product, _activeStoreId);
      _allInventory[index] = product;
      _syncProductsFromInventory();
      notifyListeners();
      unawaited(writeAutoBackupSnapshot());

      final before = <String, String>{};
      final after = <String, String>{};
      if (previous.name != product.name) {
        before['Name'] = previous.name;
        after['Name'] = product.name;
      }
      if (previous.category != product.category) {
        before['Category'] = previous.category;
        after['Category'] = product.category;
      }
      if ((previous.purchasePrice - product.purchasePrice).abs() > 0.001) {
        before['Cost Price'] = previous.purchasePrice.toStringAsFixed(2);
        after['Cost Price'] = product.purchasePrice.toStringAsFixed(2);
      }
      if ((previous.sellingPrice - product.sellingPrice).abs() > 0.001) {
        before['Selling Price'] = previous.sellingPrice.toStringAsFixed(2);
        after['Selling Price'] = product.sellingPrice.toStringAsFixed(2);
      }
      if ((previous.stockCount - product.stockCount).abs() > 0.001) {
        before['Stock'] =
            '${formatQuantity(previous.stockCount)} ${previous.unit}';
        after['Stock'] =
            '${formatQuantity(product.stockCount)} ${product.unit}';
      }
      final sensitiveChanged =
          (previous.sellingPrice - product.sellingPrice).abs() > 0.001 ||
              (previous.purchasePrice - product.purchasePrice).abs() > 0.001 ||
              (previous.stockCount - product.stockCount).abs() > 0.001;
      unawaited(
        recordAuditEvent(
          module: AuditModule.inventory,
          action: 'inventory.updated',
          severity:
              sensitiveChanged ? AuditSeverity.warning : AuditSeverity.info,
          entityType: 'Product',
          entityId: product.code,
          entityLabel: product.name,
          summary: after.isEmpty
              ? 'Updated product details for ${product.name}'
              : 'Updated ${product.name}: ${after.keys.join(', ')}',
          beforeValues: before,
          afterValues: after,
        ),
      );
    }
  }

  Future<void> removeProduct(String code) async {
    if (!hasPermission('Manage Inventory')) {
      throw StateError('You do not have permission to manage inventory.');
    }
    final removedIndex = _allInventory.indexWhere((item) => item.code == code);
    final removedItem = removedIndex == -1 ? null : _allInventory[removedIndex];
    final cartChanged = _cartItems.any((item) => item.code?.trim() == code);

    _allInventory.removeWhere((item) => item.code == code);
    _cartItems.removeWhere((item) => item.code?.trim() == code);
    _syncProductsFromInventory();
    _updateCartTotals();
    notifyListeners();
    await _database.deleteInventoryItem(code, _activeStoreId);
    if (cartChanged) {
      await _database.replaceCart(_cartItems, _activeStoreId);
    }
    unawaited(
      recordAuditEvent(
        module: AuditModule.inventory,
        action: 'inventory.deleted',
        severity: AuditSeverity.critical,
        entityType: 'Product',
        entityId: code,
        entityLabel: removedItem?.name ?? code,
        summary:
            'Deleted product ${removedItem?.name ?? code} (${removedItem == null ? code : 'stock ${formatQuantity(removedItem.stockCount)} ${removedItem.unit}'})',
        beforeValues: removedItem == null
            ? const <String, String>{}
            : {
                'Name': removedItem.name,
                'Selling Price': removedItem.sellingPrice.toStringAsFixed(2),
                'Stock':
                    '${formatQuantity(removedItem.stockCount)} ${removedItem.unit}',
              },
      ),
    );

    final imagePath = removedItem?.imagePath;
    if (cloudApi != null) return;
    if (imagePath != null && imagePath.isNotEmpty) {
      final file = File(imagePath);
      if (await file.exists()) {
        await file.delete();
      }
    }
  }

  Future<void> applyInventoryAdjustments(
    Map<String, num> adjustments,
  ) async {
    if (!hasPermission('Manage Inventory')) {
      throw StateError('You do not have permission to manage inventory.');
    }
    if (adjustments.isEmpty) return;

    final applied = <String, double>{};
    final before = <String, String>{};
    final after = <String, String>{};
    for (var index = 0; index < _allInventory.length; index++) {
      final item = _allInventory[index];
      final delta = adjustments[item.code];
      if (delta == null || delta == 0) continue;

      final nextStock = roundQuantity(
        (item.stockCount + delta.toDouble()).clamp(0.0, 1e12).toDouble(),
      );
      _allInventory[index] = item.copyWith(
        stockCount: nextStock,
        stockState: _deriveStockState(nextStock),
      );
      applied[item.code] = delta.toDouble();
      before[item.name] = formatQuantity(item.stockCount);
      after[item.name] = formatQuantity(nextStock);
    }

    if (applied.isEmpty) return;
    _syncProductsFromInventory();
    notifyListeners();
    await _database.adjustInventoryStock(
      applied,
      _activeStoreId,
      lowStockThreshold: _storePreferences.lowStockThreshold,
    );
    unawaited(
      recordAuditEvent(
        module: AuditModule.inventory,
        action: 'inventory.stock_adjusted',
        severity: AuditSeverity.warning,
        entityType: 'Stock Adjustment',
        entityLabel: '${applied.length} product(s)',
        summary: 'Adjusted stock levels across ${applied.length} product(s)',
        beforeValues: before,
        afterValues: after,
      ),
    );
  }

  bool _isDemoProduct(String? code, String name) =>
      _demoProducts[code?.trim()] == name.trim();

  Future<void> _removeDemoInventory() async {
    final inventoryBefore = _allInventory.length;
    final cartBefore = _cartItems.length;
    _allInventory.removeWhere((item) => _isDemoProduct(item.code, item.name));
    _cartItems.removeWhere((item) => _isDemoProduct(item.code, item.name));
    if (_allInventory.length != inventoryBefore) {
      await _database.replaceInventory(_allInventory, _activeStoreId);
    }
    if (_cartItems.length != cartBefore) {
      _updateCartTotals();
      await _persistCart();
    }
  }

  void _syncProductsFromInventory() {
    _products
      ..clear()
      ..addAll(_allInventory.map(_toProductItem));
  }

  ProductItem _toProductItem(InventoryProductItem product) {
    return ProductItem(
      product.name,
      _deriveProductSize(product),
      product.sellingPrice.toStringAsFixed(2),
      product.artType,
      code: product.code,
      category: product.category,
      imagePath: product.imagePath,
      unit: product.unit,
      allowFractional: product.allowFractional,
      packName: product.packName,
      packSize: product.packSize,
      sellingMode: product.effectiveSellingMode,
      packPrice: product.packPrice,
      costRatio: product.effectiveCostRatio,
      trackStock: product.trackStock,
      amountPresets: product.amountPresets,
      portions: product.portions,
      expiryDate: product.effectiveExpiryDate,
      expiryAlertDays: product.effectiveExpiryAlertDays,
    );
  }

  List<InventoryProductItem> get expiredProducts => _allInventory
      .where((item) => item.isExpired)
      .toList()
    ..sort((a, b) => a.effectiveExpiryDate!.compareTo(b.effectiveExpiryDate!));

  List<InventoryProductItem> get expiringSoonProducts => _allInventory
      .where((item) => item.isExpiringSoon)
      .toList()
    ..sort((a, b) => a.effectiveExpiryDate!.compareTo(b.effectiveExpiryDate!));

  int get expiryAlertCount =>
      _allInventory.where((i) => i.isExpired || i.isExpiringSoon).length;

  double availableStockForProduct(ProductItem product) {
    return _availableStockForProduct(product);
  }

  double _availableStockForProduct(ProductItem product) {
    final index = _findInventoryIndex(product);
    if (index == -1) return 0.0;
    return _allInventory[index].stockCount;
  }

  int _findInventoryIndex(ProductItem product) {
    return _allInventory.indexWhere(
      (item) => item.code == product.code || item.name == product.name,
    );
  }

  bool Function(ProductItem) _sameProduct(ProductItem product) {
    final productCode = product.code?.trim();
    if (productCode != null && productCode.isNotEmpty) {
      return (item) => item.code?.trim() == productCode;
    }

    final productName = product.name.trim();
    final productSize = product.size.trim();
    return (item) =>
        item.name.trim() == productName && item.size.trim() == productSize;
  }

  void _updateCartTotals() {
    _cartCount = _cartItems.fold<int>(
      0,
      (sum, item) => sum +
          (item.allowFractional || item.isAmountOnly
              ? 1
              : item.quantity.round()),
    );
    _cartTotal = _cartItems.fold<double>(
      0,
      (sum, item) => sum + item.lineTotal,
    );
  }

  InventoryStockState _deriveStockState(double stockCount) {
    if (stockCount <= 0) return InventoryStockState.outOfStock;
    if (stockCount <= _storePreferences.lowStockThreshold) {
      return InventoryStockState.lowStock;
    }
    return InventoryStockState.inStock;
  }

  InventoryStockState _deriveStockStateForItem(InventoryProductItem item) {
    if (item.isAmountOnly) {
      if (!item.trackStock) return InventoryStockState.inStock;
      if (item.stockCount <= 0) return InventoryStockState.outOfStock;
      final lowAmt = item.purchasePrice > 0
          ? (item.purchasePrice * 0.15).clamp(200.0, 5000.0)
          : 500.0;
      if (item.stockCount <= lowAmt) return InventoryStockState.lowStock;
      return InventoryStockState.inStock;
    }
    if (!item.trackStock) return InventoryStockState.inStock;
    return _deriveStockState(item.stockCount);
  }

  Future<void> _recalculateStockStates() async {
    var changed = false;
    for (var i = 0; i < _allInventory.length; i++) {
      final item = _allInventory[i];
      final nextState = _deriveStockStateForItem(item);
      if (item.stockState != nextState) {
        _allInventory[i] = item.copyWith(stockState: nextState);
        changed = true;
      }
    }
    if (!changed) return;
    _syncProductsFromInventory();
    final database = _database;
    if (database is PosHybridDatabase) {
      await database.replaceInventoryLocal(_allInventory, _activeStoreId);
    } else {
      await database.replaceInventory(_allInventory, _activeStoreId);
    }
  }

  String _deriveProductSize(InventoryProductItem product) {
    if (product.isAmountOnly) {
      return 'by amount';
    }
    final unit = product.unit.trim();
    if (product.allowFractional && unit.isNotEmpty) {
      return 'per $unit';
    }
    if (unit.isNotEmpty && unit.toLowerCase() != 'pcs') {
      return '1 $unit';
    }
    final lowerCategory = product.category.toLowerCase();
    final lowerName = product.name.toLowerCase();
    if (lowerName.contains('500ml')) return '500 ml';
    if (lowerName.contains('330ml')) return '330 ml';
    if (lowerName.contains('250ml')) return '250 ml';
    if (lowerName.contains('500g')) return '500 g';
    if (lowerName.contains('100g')) return '100 g';
    if (lowerName.contains('40g')) return '40 g';
    if (lowerCategory.contains('beverage')) return '1 item';
    if (lowerCategory.contains('snack')) return '1 pack';
    if (lowerCategory.contains('personal')) return '1 unit';
    if (lowerCategory.contains('household')) return '1 pack';
    return '1 item';
  }
}
