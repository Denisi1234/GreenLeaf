part of '../pos_local_store.dart';

/// Multi-store management and cross-store snapshot loading for [PosLocalStore].
mixin PosMultiStore on ChangeNotifier {
  PosLocalDatabase get _database;
  List<Store> get _stores;
  String get _activeStoreId;
  set _activeStoreId(String value);
  bool get _isInitialized;
  set _isInitialized(bool value);
  bool get _disposed;
  AppProfileData get _profile;
  set _profile(AppProfileData value);
  List<InventoryProductItem> get _allInventory;
  List<StaffRoleData> get _staffRoles;
  List<StaffMemberData> get _staffMembers;
  bool get isLoggedIn;
  bool get canSwitchStores;
  bool hasPermission(String permission);
  InventoryStockState _deriveStockStateForItem(InventoryProductItem item);
  void _syncProductsFromInventory();
  Map<String, Object?> _staffRoleToMap(StaffRoleData role);
  Map<String, Object?> _staffMemberToMap(StaffMemberData staff);
  Future<void> reloadFromLocal({bool preserveCart = true});
  Future<void> initialize({bool preserveCart = false});
  Future<void> _saveUiConfig();
  CustomerData _customerFromMap(Map<String, Object?> map);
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

  Future<void> _ensureStoresLoaded() async {
    try {
      final rows = await _database.loadStores();
      _stores
        ..clear()
        ..addAll(
            rows.map((row) => Store.fromMap(Map<String, dynamic>.from(row))));
    } catch (_) {
      _stores.clear();
    }
    if (!_stores.any((s) => s.id == _defaultStoreId)) {
      const defaultStore = Store(
        id: _defaultStoreId,
        name: 'Default Store',
        address: '',
        contact: '',
      );
      _stores.insert(0, defaultStore);
      try {
        await _database.upsertStore(defaultStore.toMap());
      } catch (_) {}
    }
    if (!_stores.any((s) => s.id == _activeStoreId)) {
      _activeStoreId = _stores.first.id;
    }
    final db = _database;
    if (db is PosHybridDatabase) {
      db.storeId = _activeStoreId;
      db.onSynced = () {
        if (!_disposed && _isInitialized) {
          reloadFromLocal();
        }
      };
      db.startAutoSync();
    }
  }

  Future<void> saveStore(Store store) async {
    if (!hasPermission('System Settings')) {
      throw StateError('You do not have permission to manage store locations.');
    }
    if (_stores.isEmpty) {
      await _ensureStoresLoaded();
    }
    final existed = _stores.any((s) => s.id == store.id);
    await _database.upsertStore(store.toMap());
    await _ensureStoresLoaded();
    if (_activeStoreId == store.id) {
      _profile = _profile.copyWith(storeName: store.name);
    }
    notifyListeners();
    unawaited(
      recordAuditEvent(
        module: AuditModule.settings,
        action: 'store.saved',
        severity: AuditSeverity.info,
        entityType: 'Store',
        entityId: store.id,
        entityLabel: store.name,
        summary: '${existed ? 'Updated' : 'Created'} store ${store.name}',
      ),
    );
  }

  Future<Store> createStore({
    required String name,
    String address = '',
    String contact = '',
    String? copyProductsFromStoreId,
    bool copyStockQuantities = false,
    bool copyStaffAndRoles = true,
  }) async {
    if (!hasPermission('System Settings')) {
      throw StateError('You do not have permission to create store locations.');
    }
    if (_stores.isEmpty) {
      await _ensureStoresLoaded();
    }
    final cleanName = name.trim();
    if (cleanName.isEmpty) {
      throw ArgumentError('Store name cannot be empty.');
    }
    final id =
        'store-${DateTime.now().microsecondsSinceEpoch}-${Random.secure().nextInt(1 << 24).toRadixString(16)}';
    final store = Store(
      id: id,
      name: cleanName,
      address: address.trim(),
      contact: contact.trim(),
    );
    await _database.upsertStore(store.toMap());

    // Copy roles and owner/admin staff into the new branch so the owner (or
    // copied managers) can immediately sign in and manage that location.
    if (copyStaffAndRoles) {
      final sourceRoles = _staffRoles;
      for (final role in sourceRoles) {
        await _database.upsertStaffRole(_staffRoleToMap(role), id);
      }
      for (final member in _staffMembers) {
        final role = _staffRoles.cast<StaffRoleData?>().firstWhere(
              (r) => r?.id == member.roleId,
              orElse: () => null,
            );
        if (role != null && role.isOwnerAdmin) {
          await _database.saveStaffMember({
            ..._staffMemberToMap(member),
            'store_id': id,
          });
        }
      }
    }

    // Optionally clone the product catalog (prices, SKUs, categories, units).
    var copiedProductCount = 0;
    if (copyProductsFromStoreId != null &&
        copyProductsFromStoreId.trim().isNotEmpty) {
      final sourceItems = copyProductsFromStoreId == _activeStoreId
          ? List<InventoryProductItem>.from(_allInventory)
          : await _database.loadInventory(copyProductsFromStoreId);
      for (final item in sourceItems) {
        final qty = copyStockQuantities ? item.stockCount : 0.0;
        final nextItem = item.copyWith(
          stockCount: qty,
          stockState: _deriveStockStateForItem(
            item.copyWith(stockCount: qty),
          ),
        );
        await _database.upsertInventoryItem(nextItem, id);
        copiedProductCount++;
      }
    }

    await _ensureStoresLoaded();
    notifyListeners();
    unawaited(
      recordAuditEvent(
        module: AuditModule.settings,
        action: 'store.saved',
        severity: AuditSeverity.info,
        entityType: 'Store',
        entityId: store.id,
        entityLabel: store.name,
        summary: copiedProductCount > 0
            ? 'Created store ${store.name} with $copiedProductCount catalog items'
            : 'Created store ${store.name}',
      ),
    );
    return store;
  }

  /// Transfers [quantity] of [productCode] from [fromStoreId] to [toStoreId].
  /// Deducts from the source branch and increments (or creates) the SKU in the
  /// destination branch atomically in local/sync storage.
  Future<void> transferStockBetweenStores({
    required String fromStoreId,
    required String toStoreId,
    required String productCode,
    required double quantity,
    String notes = '',
  }) async {
    if (!hasPermission('Manage Inventory')) {
      throw StateError('You do not have permission to transfer stock.');
    }
    if (_stores.isEmpty) {
      await _ensureStoresLoaded();
    }
    if (fromStoreId == toStoreId) {
      throw ArgumentError('Source and destination locations must be different.');
    }
    final cleanQty = roundQuantity(quantity);
    if (cleanQty <= 0) {
      throw ArgumentError('Transfer quantity must be greater than zero.');
    }
    if (!_stores.any((s) => s.id == fromStoreId) ||
        !_stores.any((s) => s.id == toStoreId)) {
      throw StateError('Selected store location could not be found.');
    }

    final sourceInventory = fromStoreId == _activeStoreId
        ? List<InventoryProductItem>.from(_allInventory)
        : await _database.loadInventory(fromStoreId);
    final sourceIndex =
        sourceInventory.indexWhere((item) => item.code == productCode);
    if (sourceIndex == -1) {
      throw StateError('Product "$productCode" was not found in source branch.');
    }
    final sourceItem = sourceInventory[sourceIndex];
    if (sourceItem.trackStock && sourceItem.stockCount < cleanQty) {
      throw StateError(
        'Insufficient stock for ${sourceItem.name} (${formatQuantity(sourceItem.stockCount)} available).',
      );
    }

    final destInventory = toStoreId == _activeStoreId
        ? List<InventoryProductItem>.from(_allInventory)
        : await _database.loadInventory(toStoreId);
    final destIndex =
        destInventory.indexWhere((item) => item.code == productCode);

    final nextSourceQty = sourceItem.trackStock
        ? roundQuantity(
            (sourceItem.stockCount - cleanQty).clamp(0.0, 1e12).toDouble(),
          )
        : sourceItem.stockCount;
    final updatedSource = sourceItem.copyWith(
      stockCount: nextSourceQty,
      stockState: _deriveStockStateForItem(
        sourceItem.copyWith(stockCount: nextSourceQty),
      ),
    );

    final InventoryProductItem updatedDest;
    if (destIndex == -1) {
      final base = sourceItem.copyWith(stockCount: cleanQty);
      updatedDest = base.copyWith(
        stockState: _deriveStockStateForItem(base),
      );
    } else {
      final destItem = destInventory[destIndex];
      final nextDestQty = destItem.trackStock
          ? roundQuantity(destItem.stockCount + cleanQty)
          : destItem.stockCount;
      final base = destItem.copyWith(stockCount: nextDestQty);
      updatedDest = base.copyWith(
        stockState: _deriveStockStateForItem(base),
      );
    }

    await _database.upsertInventoryItem(updatedSource, fromStoreId);
    await _database.upsertInventoryItem(updatedDest, toStoreId);

    if (fromStoreId == _activeStoreId) {
      final activeIdx = _allInventory.indexWhere((i) => i.code == productCode);
      if (activeIdx != -1) {
        _allInventory[activeIdx] = updatedSource;
      }
      _syncProductsFromInventory();
    } else if (toStoreId == _activeStoreId) {
      final activeIdx = _allInventory.indexWhere((i) => i.code == productCode);
      if (activeIdx != -1) {
        _allInventory[activeIdx] = updatedDest;
      } else {
        _allInventory.insert(0, updatedDest);
      }
      _syncProductsFromInventory();
    }
    notifyListeners();

    final fromName = _stores.firstWhere((s) => s.id == fromStoreId).name;
    final toName = _stores.firstWhere((s) => s.id == toStoreId).name;
    final noteSuffix = notes.trim().isEmpty ? '' : ' (${notes.trim()})';
    unawaited(
      recordAuditEvent(
        module: AuditModule.inventory,
        action: 'store.stock_transfer',
        severity: AuditSeverity.warning,
        entityType: 'Stock Transfer',
        entityId: productCode,
        entityLabel: sourceItem.name,
        summary:
            'Transferred ${formatQuantity(cleanQty)} ${sourceItem.unit} of ${sourceItem.name} from $fromName to $toName$noteSuffix',
        beforeValues: {
          fromName: formatQuantity(sourceItem.stockCount),
          toName: destIndex == -1
              ? '0'
              : formatQuantity(destInventory[destIndex].stockCount),
        },
        afterValues: {
          fromName: formatQuantity(updatedSource.stockCount),
          toName: formatQuantity(updatedDest.stockCount),
        },
      ),
    );
  }

  Future<void> deleteStore(String id) async {
    if (!hasPermission('System Settings')) {
      throw StateError('You do not have permission to delete store locations.');
    }
    if (id == _defaultStoreId || _stores.length <= 1) return;
    Store? target;
    for (final s in _stores) {
      if (s.id == id) {
        target = s;
        break;
      }
    }
    await _database.deleteStore(id);
    unawaited(
      recordAuditEvent(
        module: AuditModule.settings,
        action: 'store.deleted',
        severity: AuditSeverity.critical,
        entityType: 'Store',
        entityId: id,
        entityLabel: target?.name ?? id,
        summary: 'Deleted store branch ${target?.name ?? id}',
      ),
    );
    if (_activeStoreId == id) {
      _activeStoreId = _defaultStoreId;
      await _saveUiConfig();
      await _reloadActiveStoreData();
    } else {
      await _ensureStoresLoaded();
      notifyListeners();
    }
  }

  /// Removes all inventory products from a non-default store branch cleanly
  /// without affecting any other store or wiping shared cloud catalogs.
  Future<int> clearStoreInventory(String storeId) async {
    if (!hasPermission('Manage Inventory')) {
      throw StateError(
        'You do not have permission to clear branch inventory.',
      );
    }
    if (storeId == _defaultStoreId) {
      throw StateError('Cannot bulk-clear the default store.');
    }
    if (_stores.isEmpty) {
      await _ensureStoresLoaded();
    }
    Store? target;
    for (final s in _stores) {
      if (s.id == storeId) {
        target = s;
        break;
      }
    }
    if (target == null) return 0;

    final existing = storeId == _activeStoreId
        ? List<InventoryProductItem>.from(_allInventory)
        : await _database.loadInventory(storeId);
    if (existing.isEmpty) return 0;

    final db = _database;
    if (db is PosHybridDatabase) {
      await db.replaceInventoryLocal(
        const <InventoryProductItem>[],
        storeId,
      );
    } else {
      await db.replaceInventory(
        const <InventoryProductItem>[],
        storeId,
      );
    }

    if (storeId == _activeStoreId) {
      _allInventory.clear();
      _syncProductsFromInventory();
    }
    notifyListeners();
    unawaited(
      recordAuditEvent(
        module: AuditModule.inventory,
        action: 'store.inventory_cleared',
        severity: AuditSeverity.warning,
        entityType: 'Store',
        entityId: storeId,
        entityLabel: target.name,
        summary:
            'Cleared ${existing.length} inventory item(s) from ${target.name}',
      ),
    );
    return existing.length;
  }

  Future<void> switchStore(String id) async {
    if (isLoggedIn && !canSwitchStores) {
      throw StateError('Only store admins can switch store locations.');
    }
    if (id == _activeStoreId) return;
    if (!_stores.any((s) => s.id == id)) return;
    final prevStoreId = _activeStoreId;
    final nextName = _stores.firstWhere((s) => s.id == id).name;
    _activeStoreId = id;
    final db = _database;
    if (db is PosHybridDatabase) {
      await db.switchStoreScope(_activeStoreId);
      db.onSynced = () {
        if (!_disposed && _isInitialized) {
          reloadFromLocal();
        }
      };
      db.startAutoSync();
    }
    await _saveUiConfig();
    await _reloadActiveStoreData();
    unawaited(
      recordAuditEvent(
        module: AuditModule.settings,
        action: 'store.switched',
        severity: AuditSeverity.info,
        entityType: 'Store',
        entityId: id,
        entityLabel: nextName,
        summary: 'Switched active store from $prevStoreId to $nextName',
      ),
    );
  }

  Future<void> _reloadActiveStoreData() async {
    await _ensureStoresLoaded();
    _isInitialized = false;
    await initialize();
  }

  Future<List<StoreSnapshot>> loadAllStoreSnapshots() async {
    await _ensureStoresLoaded();
    final snapshots = <StoreSnapshot>[];
    for (final store in _stores) {
      snapshots.add(await _loadStoreSnapshot(store));
    }
    return snapshots;
  }

  Future<StoreSnapshot> _loadStoreSnapshot(Store store) async {
    final sid = store.id;
    final orders = await _database.loadOrders(sid);
    final inventory = await _database.loadInventory(sid);
    final expenses = (await _database.loadExpenses(sid))
        .map((e) => Expense.fromMap(Map<String, dynamic>.from(e)))
        .toList();
    final customers = (await _database.loadCustomers(sid))
        .map((c) => _customerFromMap(Map<String, Object?>.from(c)))
        .toList();
    final shiftRows = await _database.loadRegisterShifts(sid);
    final movementRows = await _database.loadCashMovements(sid);
    final movements = movementRows
        .map((m) => CashMovement.fromMap(Map<String, dynamic>.from(m)))
        .toList();
    final shifts = shiftRows.map((s) {
      final shift = RegisterShift.fromMap(Map<String, dynamic>.from(s));
      final shiftKey = shift.id?.toString() ?? '';
      final list = movements.where((m) => m.shiftId == shiftKey).toList()
        ..sort((a, b) => b.at.compareTo(a.at));
      return RegisterShift(
        id: shift.id,
        register: shift.register,
        openedBy: shift.openedBy,
        openedAt: shift.openedAt,
        openingFloat: shift.openingFloat,
        closedAt: shift.closedAt,
        closedBy: shift.closedBy,
        countedCash: shift.countedCash,
        notes: shift.notes,
        movements: list,
      );
    }).toList();
    final suppliers = (await _database.loadSuppliers(sid))
        .map((s) => Supplier.fromMap(Map<String, dynamic>.from(s)))
        .toList();
    final receivingRows = await _database.loadReceivings(sid);
    final receivings = <Receiving>[];
    for (final row in receivingRows) {
      final map = Map<String, dynamic>.from(row);
      final id = map['id'] as int?;
      final lines = id == null
          ? const <ReceivingLine>[]
          : (await _database.loadReceivingLines(sid, id))
              .map((l) => ReceivingLine.fromMap(Map<String, dynamic>.from(l)))
              .toList();
      receivings.add(Receiving.fromMap(map, lines: lines));
    }
    final tax = await _database.loadTaxSettings();
    final accounts = (await _database.loadAccounts(sid))
        .map((a) => Account.fromMap(Map<String, dynamic>.from(a)))
        .toList();
    final journalRows = await _database.loadJournalEntries(sid);
    final journalEntries = <JournalEntry>[];
    for (final row in journalRows) {
      final map = Map<String, dynamic>.from(row);
      final id = map['id'] as int?;
      final lines = id == null
          ? const <JournalLine>[]
          : (await _database.loadJournalLines(sid, id))
              .map((l) => JournalLine.fromMap(Map<String, dynamic>.from(l)))
              .toList();
      journalEntries.add(JournalEntry.fromMap(map, lines: lines));
    }
    final fixedAssets = (await _database.loadFixedAssets(sid))
        .map((a) => FixedAsset.fromMap(Map<String, dynamic>.from(a)))
        .toList();
    final bankTransactions = (await _database.loadBankTransactions(sid))
        .map((b) => BankTransaction.fromMap(Map<String, dynamic>.from(b)))
        .toList();
    final postings = _accounting.postings(
      orders: orders,
      expenses: expenses,
      receivings: receivings,
      suppliers: suppliers,
      shifts: shifts,
      fixedAssets: fixedAssets,
      journalEntries: journalEntries,
      accounts: accounts,
      tax: tax,
    );
    final trial = _accounting.trialBalance(postings);
    return StoreSnapshot(
      store: store,
      orders: orders,
      inventory: inventory,
      expenses: expenses,
      customers: customers,
      shifts: shifts,
      suppliers: suppliers,
      receivings: receivings,
      tax: tax,
      trialBalanceRows: trial,
      fixedAssets: fixedAssets,
      bankTransactions: bankTransactions,
    );
  }
}
