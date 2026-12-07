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
  InventoryStockState _deriveStockState(double stockCount);
  ProductItem _toProductItem(InventoryProductItem product);
  void _syncProductsFromInventory();
  void _updateCartTotals();
  bool addToCart(ProductItem product);
  bool addToCartQuantity(ProductItem product, double quantity, {double? customPrice});
  Future<void> clearCart();
  Future<void> refreshFromServer();
  CustomerData _customerFromMap(Map<String, Object?> map);
  Map<String, Object?> _customerToMap(CustomerData customer);
  Future<void> _appendDebitEntry(DebitEntry entry);
  Future<void> _persistDebitEntries();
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
    if (appliedDiscount > 0 && !hasPermission('Discounts')) {
      throw StateError('You do not have permission to apply discounts.');
    }

    final stockUpdates = <int, InventoryProductItem>{};
    final saleLines = <OrderLine>[];
    var taxableSubtotal = 0.0;
    for (final line in normalized) {
      final code = line.product.code ?? '';
      final isCustomLine = code.startsWith('CUSTOM-');
      final inventoryIndex = _findInventoryIndex(line.product);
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
          artType: line.product.type,
          imagePath: line.product.imagePath,
          unit: line.product.unit,
        ));
        continue;
      }
      final inventoryItem =
          stockUpdates[inventoryIndex] ?? _allInventory[inventoryIndex];
      if (inventoryItem.stockCount + 0.0001 < line.quantity) {
        throw StateError(
          'Only ${formatStockWithUnit(inventoryItem.stockCount, inventoryItem.unit)} of ${inventoryItem.name} left in stock.',
        );
      }
      final isItemTaxExempt =
          inventoryItem.categoryData['taxExempt'] == true;
      if (!isItemTaxExempt) {
        taxableSubtotal += line.totalPrice;
      }
      final nextStock = roundQuantity(
        (inventoryItem.stockCount - line.quantity)
            .clamp(0.0, double.infinity)
            .toDouble(),
      );
      stockUpdates[inventoryIndex] = inventoryItem.copyWith(
        stockCount: nextStock,
        stockState: _deriveStockState(nextStock),
      );
      saleLines.add(OrderLine(
        itemCode: inventoryItem.code,
        itemCategory: inventoryItem.category,
        itemName: line.product.name,
        itemSize: line.product.size,
        quantity: line.quantity,
        unitPrice: effectiveUnitPrice.toStringAsFixed(2),
        unitPriceValue: effectiveUnitPrice,
        unitCost: inventoryItem.purchasePrice,
        artType: line.product.type,
        imagePath: line.product.imagePath,
        unit: inventoryItem.unit,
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
    );

    final splitParts = parseSplitTenderAmounts(paymentMethod, total);
    final creditChargeAmount = splitParts.credit;
    CustomerData? creditCustomer;
    if (creditChargeAmount > 0.001 &&
        customerName != null &&
        customerName.trim().isNotEmpty) {
      final customerIndex =
          _customers.indexWhere((customer) => customer.name == customerName);
      if (customerIndex != -1) {
        creditCustomer = _customers[customerIndex].copyWith(
          debitBalance:
              _customers[customerIndex].debitBalance + creditChargeAmount,
        );
      } else {
        // Credit taken for a name that is not on file: create the customer so
        // the debt is tracked instead of being lost.
        final now = DateTime.now();
        creditCustomer = CustomerData(
          id: 'CUST-${now.microsecondsSinceEpoch}',
          name: customerName.trim(),
          phone: '',
          debitBalance: creditChargeAmount,
          createdAt: now,
        );
        _customers.add(creditCustomer);
        await _database.upsertCustomer(
          _customerToMap(creditCustomer),
          _activeStoreId,
        );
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
      for (final item in stockUpdates.values) {
        final index =
            _allInventory.indexWhere((product) => product.code == item.code);
        if (index >= 0) _allInventory[index] = item;
        if (item.stockCount <= _storePreferences.lowStockThreshold) {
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
        if (index >= 0) _customers[index] = creditCustomer;
      }
      if (creditCustomer != null) {
        await _appendDebitEntry(
          DebitEntry.now(
            id: 'DEB-${order.id}',
            customerId: creditCustomer.id,
            customerName: creditCustomer.name,
            type: DebitType.charge,
            amount: creditChargeAmount,
            orderId: order.id,
            recordedBy: order.cashierName,
            note: 'Credit sale ${order.id}',
          ),
        );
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
      unawaited(writeAutoBackupSnapshot());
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
      await db.deleteOrder(orderId);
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

    final restoredDeltas = <String, double>{};

    // Restore stock when requested (skip custom keypad lines).
    if (restock) {
      for (final line in order.lines) {
        if ((line.itemCode ?? '').startsWith('CUSTOM-')) continue;
        final invIndex =
            _allInventory.indexWhere((item) => item.code == line.itemCode);
        if (invIndex != -1) {
          final item = _allInventory[invIndex];
          final nextStock = roundQuantity(item.stockCount + line.quantity);
          _allInventory[invIndex] = item.copyWith(
            stockCount: nextStock,
            stockState: _deriveStockState(nextStock),
          );
          restoredDeltas[item.code] =
              roundQuantity((restoredDeltas[item.code] ?? 0) + line.quantity);
        }
      }
    }

    _orders[index] = order.copyWith(status: 'Refunded');
    await _reverseVoidedCredit(order);
    _syncProductsFromInventory();
    notifyListeners();

    final database = _database;
    if (database is PosHybridDatabase) {
      if (restock && restoredDeltas.isNotEmpty) {
        await database.replaceInventoryLocal(_allInventory, _activeStoreId);
      }
      await database.markOrderVoided(orderId, status: 'Refunded');
    } else {
      if (restock && restoredDeltas.isNotEmpty) {
        await database.adjustInventoryStock(
          restoredDeltas,
          _activeStoreId,
          lowStockThreshold: _storePreferences.lowStockThreshold,
        );
      }
      await database.updateOrderStatus(orderId, 'Refunded');
    }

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

  /// Removes the ledger charge created by a credit (or split-credit) sale
  /// that is being refunded and reduces the customer's outstanding balance.
  Future<void> _reverseVoidedCredit(CompletedOrder order) async {
    final creditPortion =
        parseSplitTenderAmounts(order.paymentMethod, order.total).credit;
    if (creditPortion <= 0.001) return;
    final name = order.customerName;
    if (name == null || name.trim().isEmpty) return;

    final index = _customers.indexWhere((customer) => customer.name == name);
    if (index == -1) return;

    final customer = _customers[index];
    final remaining = customer.debitBalance - creditPortion;
    _customers[index] = customer.copyWith(
      debitBalance: remaining > 0 ? remaining : 0,
    );
    _debitEntries
        .removeWhere((entry) => entry.orderId == order.id && !entry.isPayment);

    await _database.upsertCustomer(
      _customerToMap(_customers[index]),
      _activeStoreId,
    );
    await _persistDebitEntries();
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
