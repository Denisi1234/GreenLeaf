part of '../pos_local_store.dart';

/// Checkout, order void/reopen, formatting and customer stats for [PosLocalStore].
mixin PosCheckoutStore on ChangeNotifier {
  String get _activeStoreId;
  PosLocalDatabase get _database;
  PosHybridDatabase? get _cloudApi;
  PhpApiClient? get cloudApi;
  bool get _savingCheckout;
  set _savingCheckout(bool value);
  List<CompletedOrder> get _orders;
  List<ProductItem> get _cartItems;
  List<InventoryProductItem> get _allInventory;
  List<CustomerData> get _customers;
  List<DebitEntry> get _debitEntries;
  StorePreferences get _storePreferences;
  TaxSettings get _taxSettings;
  RegisterShift? get openShift;
  bool hasPermission(String permission);

  int _findInventoryIndex(ProductItem product);
  InventoryStockState _deriveStockStateForItem(InventoryProductItem item);
  ProductItem _toProductItem(InventoryProductItem product);
  void _syncProductsFromInventory();
  void _updateCartTotals();
  bool addToCart(ProductItem product);
  bool addToCartQuantity(ProductItem product, double quantity, {double? customPrice});
  Future<void> clearCart();
  Future<void> refreshFromServer();
  CustomerData _customerFromMap(Map<String, Object?> map);
  Map<String, Object?> _customerToMap(CustomerData customer);
  Future<void> writeAutoBackupSnapshot();
  void scheduleAutoBackup();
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

  Future<CompletedOrder> completeCashSale({
    required List<OrderLineItem> items,
    required double cashTendered,
    required String cashierName,
    required String registerName,
    String? customerName,
    double? discountAmount,
    String? discountLabel,
    String paymentMethod = 'Cash',
    bool taxExempt = false,
  }) async {
    if (_savingCheckout) throw StateError('A sale is already being saved.');
    if (_storePreferences.requireOpenShiftForSales && openShift == null) {
      throw StateError(
        'Open a cash register shift before recording sales.',
      );
    }

    final normalized = items
        .where((line) => line.quantity > 0)
        .map(
          (line) => OrderLineItem(
            product: line.product,
            quantity: roundQuantity(line.quantity),
            discountPercent: line.discountPercent,
            customPrice: line.customPrice,
          ),
        )
        .toList();
    if (normalized.isEmpty) {
      throw StateError('Cannot complete a sale with no items.');
    }

    final subtotal = normalized.fold<double>(
      0,
      (sum, line) => sum + line.totalPrice,
    );
    if (discountAmount != null && discountAmount < 0) {
      throw StateError('Discount cannot be negative.');
    }
    final appliedDiscount =
        (discountAmount ?? 0).clamp(0.0, subtotal).toDouble();
    if (normalized.any((line) => !line.discountPercent.isFinite ||
        line.discountPercent < 0 || line.discountPercent > 100)) {
      throw StateError('Line discount must be between zero and 100 percent.');
    }
    if ((appliedDiscount > 0 || normalized.any((line) => line.discountPercent > 0)) &&
        !hasPermission('Discounts')) {
      throw StateError('You do not have permission to apply discounts.');
    }

    final indexByCode = <String, int>{};
    final indexByName = <String, int>{};
    for (var i = 0; i < _allInventory.length; i++) {
      final inv = _allInventory[i];
      indexByCode.putIfAbsent(inv.code, () => i);
      indexByName.putIfAbsent(inv.name, () => i);
    }

    final stockUpdates = <int, InventoryProductItem>{};
    final saleLines = <OrderLine>[];
    var taxableSubtotal = 0.0;
    for (final line in normalized) {
      final code = line.product.code ?? '';
      final isCustomLine = code.startsWith('CUSTOM-');
      final inventoryIndex = (code.isNotEmpty ? indexByCode[code] : null) ??
          (code.isEmpty ? indexByName[line.product.name] : null) ??
          -1;
      final effectiveUnitPrice = line.discountPercent > 0 && line.quantity > 0
          ? line.totalPrice / line.quantity
          : line.unitPrice;
      if (inventoryIndex == -1) {
        if (!isCustomLine) {
          throw StateError(
              'Product ${line.product.name} is no longer in inventory.');
        }
        taxableSubtotal += line.totalPrice;
        saleLines.add(OrderLine(
          itemCode: code.isEmpty ? null : code,
          itemCategory: line.product.category ?? 'Custom',
          itemName: line.product.name,
          itemSize: line.product.size,
          quantity: line.quantity,
          unitPrice: effectiveUnitPrice.toStringAsFixed(2),
          unitPriceValue: effectiveUnitPrice,
          unitCost: 0,
          discountPercent: line.discountPercent,
          artType: line.product.type,
          imagePath: line.product.imagePath,
          unit: line.product.unit,
        ));
        continue;
      }
      final inventoryItem =
          stockUpdates[inventoryIndex] ?? _allInventory[inventoryIndex];
      final enforceStockLimit =
          !inventoryItem.isAmountOnly && inventoryItem.trackStock;
      if (enforceStockLimit &&
          inventoryItem.stockCount + 0.0001 < line.quantity) {
        throw StateError(
          'Only ${formatStockWithUnit(inventoryItem.stockCount, inventoryItem.unit)} of ${inventoryItem.name} left in stock.',
        );
      }
      final isItemTaxExempt =
          inventoryItem.categoryData['taxExempt'] == true;
      if (!isItemTaxExempt) {
        taxableSubtotal += line.totalPrice;
      }
      double nextStock = inventoryItem.stockCount;
      if (inventoryItem.trackStock) {
        final deduction =
            inventoryItem.isAmountOnly ? line.totalPrice : line.quantity;
        if (deduction > inventoryItem.stockCount + 0.0001) {
          throw StateError('Insufficient stock for ${inventoryItem.name}');
        }
        nextStock = roundQuantity(
          (inventoryItem.stockCount - deduction)
              .clamp(0.0, double.infinity)
              .toDouble(),
        );
      }
      final nextItem = inventoryItem.copyWith(
        stockCount: nextStock,
      );
      stockUpdates[inventoryIndex] = nextItem.copyWith(
        stockState: _deriveStockStateForItem(nextItem),
      );
      final double? lineUnitCost;
      if (inventoryItem.isAmountOnly) {
        final ratio = inventoryItem.effectiveCostRatio;
        lineUnitCost = ratio != null ? effectiveUnitPrice * ratio : null;
      } else {
        lineUnitCost = inventoryItem.purchasePrice;
      }
      saleLines.add(OrderLine(
        itemCode: inventoryItem.code,
        itemCategory: inventoryItem.category,
        itemName: line.product.name,
        itemSize: line.product.size,
        quantity: line.quantity,
        unitPrice: effectiveUnitPrice.toStringAsFixed(2),
        unitPriceValue: effectiveUnitPrice,
        unitCost: lineUnitCost,
        discountPercent: line.discountPercent,
        artType: line.product.type,
        imagePath: line.product.imagePath,
        unit: inventoryItem.isAmountOnly ? 'Pcs' : inventoryItem.unit,
      ));
    }

    final netAfterDiscount =
        (subtotal - appliedDiscount).clamp(0.0, double.infinity).toDouble();
    final taxableRatio = subtotal > 0 ? (taxableSubtotal / subtotal) : 0.0;
    final taxableNet = netAfterDiscount * taxableRatio;
    final taxAdded =
        taxExempt ? 0.0 : _taxSettings.taxFromNet(taxableNet);
    final total = ((netAfterDiscount + taxAdded) * 100).round() / 100;
    final isCashSale = paymentMethod.toLowerCase() == 'cash';
    if (isCashSale && cashTendered + 0.001 < total) {
      throw StateError('Cash tendered is less than total due.');
    }

    final now = DateTime.now();
    var order = CompletedOrder(
      id: 'ORD-${now.microsecondsSinceEpoch}-${Random.secure().nextInt(1 << 32).toRadixString(16)}',
      dateTime: now.toIso8601String(),
      date: _formatDate(now),
      time: _formatTime(now),
      total: total,
      status: 'Completed',
      cashierName: cloudApi?.user['name'] as String? ?? cashierName,
      register: registerName,
      paymentMethod: paymentMethod,
      cashTendered: isCashSale ? cashTendered : (cashTendered > 0 ? cashTendered : 0),
      changeDue: isCashSale ? (cashTendered - total).clamp(0.0, double.infinity) : 0,
      customerName: customerName,
      discountAmount: appliedDiscount > 0 ? appliedDiscount : null,
      discountLabel: discountLabel,
      lines: saleLines,
      taxExempt: taxExempt,
    );

    final splitParts = parseSplitTenderAmounts(paymentMethod, total);
    final creditChargeAmount = splitParts.credit;
    CustomerData? creditCustomer;
    if (creditChargeAmount > 0) {
      final cleanName = customerName?.trim() ?? '';
      if (cleanName.isEmpty) {
        throw StateError('Choose a unique customer credit account.');
      }
      final matches =
          _customers.where((customer) => customer.name == cleanName);
      if (matches.length > 1) {
        throw StateError('Choose a unique customer credit account.');
      }
      if (matches.length == 1) {
        final customer = matches.single;
        creditCustomer = customer.copyWith(
          debitBalance: customer.debitBalance + creditChargeAmount,
        );
      } else {
        final createdAt = DateTime.now();
        final newCustomer = CustomerData(
          id: 'CUST-${createdAt.microsecondsSinceEpoch}',
          name: cleanName,
          phone: '',
          debitBalance: 0,
          createdAt: createdAt,
        );
        _customers.add(newCustomer);
        await _database.upsertCustomer(
          _customerToMap(newCustomer),
          _activeStoreId,
        );
        creditCustomer = newCustomer.copyWith(debitBalance: creditChargeAmount);
      }
    }

    _savingCheckout = true;
    try {
      await _database.saveCheckout(
        order: order,
        storeId: _activeStoreId,
        stockUpdates: stockUpdates.values.toList(),
        creditCustomer:
            creditCustomer == null ? null : _customerToMap(creditCustomer),
      );
      for (final entry in stockUpdates.entries) {
        _allInventory[entry.key] = entry.value;
        final item = entry.value;
        if (item.trackStock &&
            item.stockCount <= _storePreferences.lowStockThreshold &&
            !item.isAmountOnly) {
          unawaited(
            AppNotificationService.instance
                .showLowStockNotification(
                  productName: item.name,
                  remainingQuantity: item.stockCount,
                  unit: item.unit,
                )
                .catchError((Object _) {}),
          );
        }
      }
      if (creditCustomer != null) {
        final id = creditCustomer.id;
        final index = _customers.indexWhere((customer) => customer.id == id);
        if (index >= 0) {
          _customers[index] = creditCustomer;
        } else {
          _customers.add(creditCustomer);
        }
      }
      if (creditCustomer != null) {
        _debitEntries.insert(0, DebitEntry.fromMap(order.creditEntry(creditCustomer.id)));
      }
      final db = _cloudApi ?? _database;
      if (db is PosCloudDatabase) {
        final cloud = db;
        order = cloud.savedCheckout!;
        _allInventory
          ..clear()
          ..addAll(cloud.inventoryAfterCheckout!);
        _customers
          ..clear()
          ..addAll(cloud.customersAfterCheckout!.map(_customerFromMap));
      }
      _syncProductsFromInventory();
      _orders.insert(0, order);
      _cartItems.clear();
      _updateCartTotals();
      notifyListeners();
      scheduleAutoBackup();
      unawaited(
        recordAuditEvent(
          module: AuditModule.sales,
          action: 'sale.completed',
          severity: appliedDiscount > 0
              ? AuditSeverity.warning
              : AuditSeverity.info,
          entityType: 'Order',
          entityId: order.id,
          entityLabel: '${order.paymentMethod} • ${order.id}',
          summary:
              'Completed ${order.paymentMethod} sale for ${order.total.toStringAsFixed(0)} TSh (${order.lines.length} items${appliedDiscount > 0 ? ', discount ${appliedDiscount.toStringAsFixed(0)} TSh' : ''})',
          afterValues: {
            'Total': order.total.toStringAsFixed(2),
            'Payment': order.paymentMethod,
            'Items': '${order.lines.length}',
            if (appliedDiscount > 0)
              'Discount': appliedDiscount.toStringAsFixed(2),
            if (customerName != null && customerName.trim().isNotEmpty)
              'Customer': customerName.trim(),
          },
          metadata: {
            'Register': registerName,
            if (discountLabel != null && discountLabel.isNotEmpty)
              'Discount Note': discountLabel,
          },
        ),
      );
    } finally {
      _savingCheckout = false;
    }
    return order;
  }

  Future<void> voidOrder(
    String orderId, {
    String reason = '',
    bool restock = true,
  }) async {
    if (!hasPermission('Process Returns')) {
      throw StateError('You do not have permission to process returns.');
    }
    final index = _orders.indexWhere((o) => o.id == orderId);
    if (index == -1) return;

    final order = _orders[index];
    if (order.isReversed) return;
    final cleanReason = reason.trim();
    final db = _cloudApi ?? _database;
    if (db is PosCloudDatabase) {
      await db.voidRemoteOrder(orderId, restock: restock, reason: cleanReason);
      await refreshFromServer();
      unawaited(
        recordAuditEvent(
          module: AuditModule.sales,
          action: 'sale.voided',
          severity: AuditSeverity.critical,
          entityType: 'Order',
          entityId: order.id,
          entityLabel: order.id,
          summary:
              'Refunded ${order.paymentMethod} sale ${order.id} (${order.total.toStringAsFixed(0)})${cleanReason.isEmpty ? '' : ' • $cleanReason'}',
          beforeValues: {
            'Status': order.status,
            'Total': order.total.toStringAsFixed(2),
            'Payment': order.paymentMethod,
            'Items': '${order.lines.length}',
          },
          afterValues: const {'Status': 'Refunded'},
          metadata: {
            if (cleanReason.isNotEmpty) 'Reason': cleanReason,
            'Restocked': restock ? 'Yes' : 'No',
          },
        ),
      );
      return;
    }

    final restored = <int, InventoryProductItem>{};
    if (restock) {
      for (final line in order.lines) {
        final i = _allInventory.indexWhere((item) => item.code == line.itemCode);
        if (i < 0) continue;
        final item = restored[i] ?? _allInventory[i];
        if (!item.trackStock) continue;
        final qty = item.isAmountOnly ? line.lineTotal : line.quantity;
        final next = item.copyWith(stockCount: roundQuantity(item.stockCount + qty));
        restored[i] = next.copyWith(stockState: _deriveStockStateForItem(next));
      }
    }
    final credit = parseSplitTenderAmounts(order.paymentMethod, order.total).credit;
    final charge = _debitEntries.where((entry) => entry.orderId == order.id && !entry.isPayment);
    final customerIndex = credit <= 0 ? -1 : _customers.indexWhere((customer) =>
        charge.isEmpty ? customer.name == order.customerName : customer.id == charge.first.customerId);
    await _database.refundCheckout(
      order: order, storeId: _activeStoreId, restock: restock, reason: cleanReason,
      restoredItems: restored.values.toList(),
      creditCustomerId: customerIndex < 0 ? null : _customers[customerIndex].id,
    );
    _orders[index] = order.copyWith(status: 'Refunded');
    for (final entry in restored.entries) {
      _allInventory[entry.key] = entry.value;
    }
    if (customerIndex >= 0) {
      final customer = _customers[customerIndex];
      _customers[customerIndex] = customer.copyWith(
          debitBalance: max(0.0, customer.debitBalance - credit));
    }
    _debitEntries.removeWhere((entry) => entry.orderId == order.id && !entry.isPayment);
    _syncProductsFromInventory();
    notifyListeners();

    unawaited(
      recordAuditEvent(
        module: AuditModule.sales,
        action: 'sale.voided',
        severity: AuditSeverity.critical,
        entityType: 'Order',
        entityId: order.id,
        entityLabel: order.id,
        summary:
            'Refunded ${order.paymentMethod} sale ${order.id} (${order.total.toStringAsFixed(0)})${restock ? ' & restored stock' : ''}${cleanReason.isEmpty ? '' : ' • $cleanReason'}',
        beforeValues: {
          'Status': order.status,
          'Total': order.total.toStringAsFixed(2),
          'Payment': order.paymentMethod,
          if (order.customerName != null && order.customerName!.isNotEmpty)
            'Customer': order.customerName!,
        },
        afterValues: const {'Status': 'Refunded'},
        metadata: {
          if (cleanReason.isNotEmpty) 'Reason': cleanReason,
          'Restocked': restock ? 'Yes' : 'No',
        },
      ),
    );
  }

  /// Copies an existing order's items back into the active cart without
  /// refunding the original sale (Square "Ring up again" behavior).
  Future<int> duplicateOrderToCart(String orderId) async {
    final order = _orders.firstWhere((o) => o.id == orderId);
    var addedLines = 0;
    for (final line in order.lines) {
      final invIndex = _findInventoryIndex(line.product);
      final product = invIndex != -1
          ? _toProductItem(_allInventory[invIndex])
          : line.product;
      final customPrice =
          (product.priceValue - line.unitPriceValue).abs() > 0.001
              ? line.unitPriceValue
              : null;
      if (addToCartQuantity(product, line.quantity, customPrice: customPrice)) {
        addedLines++;
      }
    }
    return addedLines;
  }

  Future<void> reopenOrderForEdit(String orderId) async {
    final order = _orders.firstWhere((o) => o.id == orderId);

    // 1. Clear current cart
    await clearCart();

    // 2. Add order items back to cart
    for (final line in order.lines) {
      final invIndex = _findInventoryIndex(line.product);
      final product = invIndex != -1
          ? _toProductItem(_allInventory[invIndex])
          : line.product;
      final customPrice =
          (product.priceValue - line.unitPriceValue).abs() > 0.001
              ? line.unitPriceValue
              : null;
      addToCartQuantity(product, line.quantity, customPrice: customPrice);
    }

    unawaited(
      recordAuditEvent(
        module: AuditModule.sales,
        action: 'sale.reopened',
        severity: AuditSeverity.warning,
        entityType: 'Order',
        entityId: order.id,
        entityLabel: order.id,
        summary:
            'Reopened sale ${order.id} (${order.total.toStringAsFixed(0)}) back into active cart',
      ),
    );

    // 3. Void the original order
    await voidOrder(orderId, reason: 'Reopened for edit');
  }

  String _formatDate(DateTime dateTime) {
    final monthNames = <String>[
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    final month = monthNames[dateTime.month - 1];
    final day = dateTime.day.toString().padLeft(2, '0');
    final monthNumber = dateTime.month.toString().padLeft(2, '0');
    return switch (_storePreferences.dateFormat) {
      'd MMM yyyy' => '${dateTime.day} $month ${dateTime.year}',
      'dd/MM/yyyy' => '$day/$monthNumber/${dateTime.year}',
      'MM/dd/yyyy' => '$monthNumber/$day/${dateTime.year}',
      'yyyy-MM-dd' => '${dateTime.year}-$monthNumber-$day',
      _ => '$month ${dateTime.day}, ${dateTime.year}',
    };
  }

  String _formatTime(DateTime dateTime) {
    final minute = dateTime.minute.toString().padLeft(2, '0');
    if (_storePreferences.uses24HourTime) {
      return '${dateTime.hour.toString().padLeft(2, '0')}:$minute';
    }
    final hour = dateTime.hour == 0
        ? 12
        : dateTime.hour > 12
            ? dateTime.hour - 12
            : dateTime.hour;
    final suffix = dateTime.hour >= 12 ? 'PM' : 'AM';
    return '$hour:$minute $suffix';
  }

  Map<String, dynamic> customerStats() {
    final total = _customers.length;
    final names = _customers.map((c) => c.name).toSet();
    final active = _orders
        .map((o) => o.customerName)
        .where((n) => n != null && names.contains(n))
        .toSet()
        .length;

    final spendByCustomer = <String, double>{};
    for (final order in _orders) {
      final name = order.customerName;
      if (name == null) continue;
      spendByCustomer[name] = (spendByCustomer[name] ?? 0) + order.total;
    }

    String? topName;
    double topValue = 0;
    spendByCustomer.forEach((name, value) {
      if (value > topValue) {
        topValue = value;
        topName = name;
      }
    });

    return <String, dynamic>{
      'total': total,
      'active': active,
      'topName': topName,
      'topValue': topValue,
    };
  }
}
