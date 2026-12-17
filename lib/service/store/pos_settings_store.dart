part of '../pos_local_store.dart';

/// Receipt, tax, language, UI configuration and store profile settings for [PosLocalStore].
mixin PosSettingsStore on ChangeNotifier {
  String get _activeStoreId;
  set _activeStoreId(String value);
  PosLocalDatabase get _database;
  PosHybridDatabase? get _cloudApi;
  PhpApiClient? get cloudApi;
  set _receiptSettings(ReceiptSettings value);
  TaxSettings get _taxSettings;
  set _taxSettings(TaxSettings value);
  List<Store> get _stores;
  List<InventoryProductItem> get _allInventory;
  Future<void> saveStore(Store store);
  Future<void> updateProduct(InventoryProductItem product);
  StorePreferences get _storePreferences;
  set _storePreferences(StorePreferences value);
  String get _languageCode;
  set _languageCode(String value);
  bool get _hasCompletedOnboarding;
  set _hasCompletedOnboarding(bool value);
  AppProfileData get _profile;
  set _profile(AppProfileData value);
  StaffMemberData? get currentUser;
  bool hasPermission(String permission);
  Future<void> _recalculateStockStates();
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

  Future<void> updateReceiptSettings(ReceiptSettings settings) async {
    if (!hasPermission('System Settings')) {
      throw StateError('You do not have permission to change system settings.');
    }
    await _database.saveReceiptSettings(settings);
    _receiptSettings = settings;
    notifyListeners();
    unawaited(
      recordAuditEvent(
        module: AuditModule.settings,
        action: 'settings.receipt_updated',
        severity: AuditSeverity.info,
        entityType: 'Receipt Settings',
        entityLabel: 'Receipt layout',
        summary: 'Updated receipt layout & footer configuration',
      ),
    );
  }

  TaxSettings get taxSettings => _taxSettings;
  StorePreferences get storePreferences => _storePreferences;
  StorePreferences get preferences => _storePreferences;

  BusinessTypePreset get businessPreset =>
      BusinessTypeCatalog.byId(_storePreferences.businessType);

  StoreAvailabilityStatus get storeAvailabilityStatus =>
      StoreAvailabilityStatus.fromWire(_storePreferences.storeAvailability);

  int get onlineListedCount =>
      _allInventory.where((i) => i.isListedOnline).length;

  /// One-tap live store status switcher (Open / Paused / Closed) that works
  /// for both walk-in cashiers and online Aza Market discovery.
  Future<void> setStoreAvailability(StoreAvailabilityStatus status) async {
    _storePreferences = _storePreferences.copyWith(
      storeAvailability: status.wireValue,
    );
    await _writeUiConfig();
    await _syncStorefrontProfileToBackend();
    notifyListeners();
    unawaited(
      recordAuditEvent(
        module: AuditModule.settings,
        action: 'store.availability_changed',
        severity: AuditSeverity.info,
        entityType: 'Online Store',
        entityLabel: _profile.storeName,
        summary: 'Store availability set to ${status.labelEn}',
      ),
    );
  }

  /// Applies a business type preset (Retail, Restaurant, Pharmacy, Fashion,
  /// Electronics, Salon/Services, Wholesale, General) without deleting data.
  Future<void> applyBusinessType(
    String typeId, {
    bool syncFulfilmentDefaults = true,
  }) async {
    final preset = BusinessTypeCatalog.byId(typeId);
    _storePreferences = _storePreferences.copyWith(
      businessType: preset.id,
      supportsDelivery: syncFulfilmentDefaults
          ? preset.supportsDeliveryDefault
          : _storePreferences.supportsDelivery,
      supportsPickup: syncFulfilmentDefaults
          ? preset.supportsPickupDefault
          : _storePreferences.supportsPickup,
      supportsDineInOrBooking: syncFulfilmentDefaults
          ? preset.supportsDineInOrBooking
          : _storePreferences.supportsDineInOrBooking,
      prepTimeMinutes: syncFulfilmentDefaults
          ? preset.defaultPrepMinutes
          : _storePreferences.prepTimeMinutes,
    );
    _profile = _profile.copyWith(
      businessType: preset.id,
      businessCategory: preset.labelEn,
    );
    await _writeUiConfig();
    await _syncStorefrontProfileToBackend();
    notifyListeners();
    unawaited(
      recordAuditEvent(
        module: AuditModule.settings,
        action: 'store.business_type_changed',
        severity: AuditSeverity.info,
        entityType: 'Business Type',
        entityLabel: preset.labelEn,
        summary: 'Configured Aza POS for ${preset.labelEn}',
      ),
    );
  }

  /// Saves storefront & marketplace availability settings cleanly in one call.
  Future<void> updateOnlineStoreSettings({
    bool? marketplaceEnabled,
    StoreAvailabilityStatus? availability,
    bool? supportsDelivery,
    bool? supportsPickup,
    bool? supportsDineInOrBooking,
    int? deliveryFeeTzs,
    int? freeDeliveryOverTzs,
    int? prepTimeMinutes,
    String? serviceArea,
    String? storeTagline,
  }) async {
    _storePreferences = _storePreferences.copyWith(
      marketplaceEnabled: marketplaceEnabled,
      storeAvailability: availability?.wireValue,
      supportsDelivery: supportsDelivery,
      supportsPickup: supportsPickup,
      supportsDineInOrBooking: supportsDineInOrBooking,
      deliveryFeeTzs: deliveryFeeTzs,
      freeDeliveryOverTzs: freeDeliveryOverTzs,
      prepTimeMinutes: prepTimeMinutes,
      serviceArea: serviceArea,
      storeTagline: storeTagline,
    );
    await _writeUiConfig();
    await _syncStorefrontProfileToBackend();
    notifyListeners();
  }

  /// Toggles whether a single product appears on the connected Aza Market app.
  Future<void> setProductOnlineVisibility(
    String productCode,
    bool listedOnline,
  ) async {
    final idx = _allInventory.indexWhere((i) => i.code == productCode);
    if (idx == -1) return;
    final item = _allInventory[idx];
    final nextCategoryData = <String, Object?>{
      ...item.categoryData,
      'marketplace_listed': listedOnline,
    };
    await updateProduct(
      item.copyWith(categoryData: nextCategoryData),
    );
  }

  Future<void> _syncStorefrontProfileToBackend() async {
    try {
      if (_activeStoreId == _defaultStoreId) {
        await _database.saveAppProfile(_profileToMap(_profile));
      }
    } catch (_) {}
    final db = _cloudApi ?? _database;
    if (db is PosCloudDatabase && cloudApi != null) {
      try {
        await cloudApi!.put('preferences', '1', <String, Object?>{
          'languageCode': _languageCode,
          ..._storePreferences.toJson(),
        });
      } catch (_) {}
    }
  }

  Future<void> updateTaxSettings(TaxSettings settings) async {
    if (!hasPermission('System Settings')) {
      throw StateError('You do not have permission to change system settings.');
    }
    final previous = _taxSettings;
    await _database.saveTaxSettings(settings);
    _taxSettings = settings;
    notifyListeners();
    unawaited(
      recordAuditEvent(
        module: AuditModule.settings,
        action: 'settings.tax_updated',
        severity: AuditSeverity.warning,
        entityType: 'Tax Settings',
        entityLabel: settings.taxLabel,
        summary:
            'Updated ${settings.taxLabel} tax settings (${settings.enabled ? 'Enabled ${settings.ratePercent.toStringAsFixed(1)}%' : 'Disabled'})',
        beforeValues: {
          'Enabled': previous.enabled ? 'Yes' : 'No',
          'Rate %': previous.ratePercent.toStringAsFixed(2),
          'Tax ID': previous.taxId,
        },
        afterValues: {
          'Enabled': settings.enabled ? 'Yes' : 'No',
          'Rate %': settings.ratePercent.toStringAsFixed(2),
          'Tax ID': settings.taxId,
        },
      ),
    );
  }

  Future<void> setLanguageCode(String code) async {
    final nextCode = AppStrings.normalize(code);
    if (_languageCode == nextCode) return;
    final db = _cloudApi ?? _database;
    if (db is PosCloudDatabase) {
      await cloudApi!.put('preferences', '1', <String, Object?>{
        'languageCode': nextCode,
        ..._storePreferences.toJson(),
      });
    }
    _languageCode = nextCode;
    await _writeUiConfig();
    if (db is PosHybridDatabase) {
      await db.saveLanguagePreference(nextCode);
    }
    notifyListeners();
  }

  /// Updates the active app theme preference safely for any signed-in user.
  Future<void> setAppTheme(String themeId) async {
    final normalized = themeId.trim().toLowerCase();
    final nextTheme = StorePreferences.themeOptions.contains(normalized)
        ? normalized
        : StorePreferences.defaultAppTheme;
    _storePreferences = _storePreferences.copyWith(
      appTheme: nextTheme,
      themeDefaultVersion: StorePreferences.currentThemeDefaultVersion,
    );
    notifyListeners();
    try {
      await _writeUiConfig();
    } catch (_) {}
  }

  bool isFavoriteProduct(String code) {
    final key = code.trim();
    if (key.isEmpty) return false;
    return _storePreferences.favoriteProductCodes.contains(key);
  }

  /// Pins or unpins a product SKU on the Checkout Favorites grid.
  Future<void> toggleFavoriteProduct(String code) async {
    final key = code.trim();
    if (key.isEmpty) return;
    final next = List<String>.from(_storePreferences.favoriteProductCodes);
    if (next.contains(key)) {
      next.remove(key);
    } else {
      next.add(key);
    }
    _storePreferences = _storePreferences.copyWith(favoriteProductCodes: next);
    notifyListeners();
    try {
      await _writeUiConfig();
    } catch (_) {}
  }

  /// Sets the default checkout tab mode (`keypad`, `library`, or `favorites`).
  Future<void> setDefaultCheckoutMode(String mode) async {
    final normalized = mode.trim().toLowerCase();
    if (!StorePreferences.checkoutModeOptions.contains(normalized)) return;
    _storePreferences =
        _storePreferences.copyWith(defaultCheckoutMode: normalized);
    notifyListeners();
    try {
      await _writeUiConfig();
    } catch (_) {}
  }

  bool hasStaffPin(String staffId) {
    final value = _storePreferences.staffPins[staffId];
    return value != null && value.trim().isNotEmpty;
  }

  bool get hasAnyStaffPins => _storePreferences.staffPins.isNotEmpty;

  /// Sets or clears a 4-6 digit quick-switch register PIN for a staff member.
  Future<void> setStaffPin(String staffId, String? pin) async {
    final isSelf = currentUser?.id == staffId;
    if (!isSelf && !hasPermission('Manage Staff')) {
      throw StateError('You do not have permission to manage staff.');
    }
    final nextPins = Map<String, String>.from(_storePreferences.staffPins);
    final trimmed = pin?.trim() ?? '';
    if (trimmed.isEmpty) {
      nextPins.remove(staffId);
    } else {
      if (!RegExp(r'^\d{4,6}$').hasMatch(trimmed)) {
        throw StateError('PIN must be 4 to 6 digits.');
      }
      final creds = StaffCredentials.hashPassword(trimmed);
      nextPins[staffId] = '${creds.salt}|${creds.hash}';
    }
    _storePreferences = _storePreferences.copyWith(staffPins: nextPins);
    notifyListeners();
    await _writeUiConfig();
    unawaited(
      recordAuditEvent(
        module: AuditModule.staff,
        action: trimmed.isEmpty ? 'staff.pin_cleared' : 'staff.pin_updated',
        severity: AuditSeverity.warning,
        entityType: 'Staff PIN',
        entityId: staffId,
        entityLabel: staffId,
        summary: trimmed.isEmpty
            ? 'Cleared register PIN for staff $staffId'
            : 'Updated register PIN for staff $staffId',
      ),
    );
  }

  Future<void> setStorePreferences(StorePreferences preferences) async {
    if (!hasPermission('System Settings')) {
      throw StateError('You do not have permission to change system settings.');
    }
    final thresholdChanged =
        _storePreferences.lowStockThreshold != preferences.lowStockThreshold;
    _storePreferences = preferences;
    if (_profile.currencyCode != preferences.currencyCode) {
      _profile = _profile.copyWith(currencyCode: preferences.currencyCode);
    }
    if (thresholdChanged) {
      await _recalculateStockStates();
    }
    await _writeUiConfig();
    final db = _cloudApi ?? _database;
    if (db is PosCloudDatabase) {
      try {
        await cloudApi!.put('preferences', '1', <String, Object?>{
          'languageCode': _languageCode,
          ...preferences.toJson(),
        });
      } catch (_) {}
    }
    notifyListeners();
  }

  Future<void> _loadUiConfig() async {
    _storePreferences = const StorePreferences();
    var migratedThemeDefault = false;
    try {
      final dir = await getApplicationDocumentsDirectory();
      final file = File('${dir.path}/track_mauzo_ui_config.json');
      if (!await file.exists()) {
        final defaults = <String, dynamic>{
          'languageCode': _defaultLanguageCode,
          'activeStoreId': _activeStoreId,
          'hasCompletedOnboarding': 0,
          ..._storePreferences.toJson(),
        };
        await file.writeAsString(jsonEncode(defaults));
      } else {
        final jsonStr = await file.readAsString();
        final map = jsonDecode(jsonStr) as Map<String, dynamic>;
        _languageCode = AppStrings.normalize(
          map['languageCode'] as String? ?? _defaultLanguageCode,
        );
        _hasCompletedOnboarding =
            (map['hasCompletedOnboarding'] as int? ?? 0) == 1;
        final savedStoreId = (map['activeStoreId'] as String?)?.trim();
        if (savedStoreId != null && savedStoreId.isNotEmpty) {
          _activeStoreId = savedStoreId;
        }
        final savedThemeVersion =
            (map['themeDefaultVersion'] as num?)?.toInt() ?? 0;
        if (savedThemeVersion < StorePreferences.currentThemeDefaultVersion) {
          final savedTheme =
              (map['appTheme'] as String?)?.trim().toLowerCase();
          if (savedTheme == null ||
              savedTheme == 'graphite' ||
              !StorePreferences.themeOptions.contains(savedTheme)) {
            map['appTheme'] = StorePreferences.defaultAppTheme;
          }
          map['themeDefaultVersion'] =
              StorePreferences.currentThemeDefaultVersion;
          migratedThemeDefault = true;
        }
        _storePreferences = StorePreferences.fromJson(map);
      }
    } catch (_) {
      _languageCode = _defaultLanguageCode;
      _storePreferences = const StorePreferences();
    }

    if (_database is PosCloudDatabase) {
      try {
        final rows = await cloudApi!.rows('preferences');
        if (rows.isNotEmpty) {
          _languageCode = AppStrings.normalize(
            rows.first['languageCode'] as String? ?? _languageCode,
          );
          final cloudMap = Map<String, dynamic>.from(rows.first);
          final cloudThemeVersion =
              (cloudMap['themeDefaultVersion'] as num?)?.toInt() ?? 0;
          if (cloudThemeVersion < StorePreferences.currentThemeDefaultVersion) {
            final savedTheme =
                (cloudMap['appTheme'] as String?)?.trim().toLowerCase();
            if (savedTheme == null ||
                savedTheme == 'graphite' ||
                !StorePreferences.themeOptions.contains(savedTheme)) {
              cloudMap['appTheme'] = StorePreferences.defaultAppTheme;
            }
            cloudMap['themeDefaultVersion'] =
                StorePreferences.currentThemeDefaultVersion;
            migratedThemeDefault = true;
          }
          _storePreferences = StorePreferences.fromJson(
            <String, dynamic>{
              ..._storePreferences.toJson(),
              ...cloudMap,
            },
          );
        }
      } catch (_) {}
    }

    if (migratedThemeDefault) {
      await _saveUiConfig();
      if (_database is PosCloudDatabase) {
        try {
          await cloudApi!.put('preferences', '1', <String, Object?>{
            'languageCode': _languageCode,
            ..._storePreferences.toJson(),
          });
        } catch (_) {}
      }
    }
  }

  Future<void> _saveUiConfig() async {
    try {
      final dir = await getApplicationDocumentsDirectory();
      final file = File('${dir.path}/track_mauzo_ui_config.json');
      Map<String, dynamic> existing = <String, dynamic>{};
      if (await file.exists()) {
        try {
          final decoded = jsonDecode(await file.readAsString());
          if (decoded is Map<String, dynamic>) existing = decoded;
        } catch (_) {}
      }
      existing['languageCode'] = _languageCode;
      existing['activeStoreId'] = _activeStoreId;
      existing['hasCompletedOnboarding'] = _hasCompletedOnboarding ? 1 : 0;
      existing.addAll(_storePreferences.toJson());
      await file.writeAsString(jsonEncode(existing), flush: true);
    } catch (_) {}
  }

  Future<void> _writeUiConfig() => _saveUiConfig();

  Future<void> markOnboardingComplete() async {
    _hasCompletedOnboarding = true;
    await _saveUiConfig();
    notifyListeners();
  }

  Future<void> updateProfile(AppProfileData profile) async {
    if (!hasPermission('System Settings')) {
      throw StateError('You do not have permission to change system settings.');
    }
    if (_activeStoreId == _defaultStoreId) {
      await _database.saveAppProfile(_profileToMap(profile));
    }
    final activeIdx = _stores.indexWhere((s) => s.id == _activeStoreId);
    if (activeIdx != -1) {
      await saveStore(
        _stores[activeIdx].copyWith(
          name: profile.storeName.trim().isNotEmpty
              ? profile.storeName.trim()
              : _stores[activeIdx].name,
          address: profile.physicalAddress.trim(),
          contact: profile.contactNumber.trim(),
        ),
      );
    }
    _profile = profile;
    if (_storePreferences.currencyCode != profile.currencyCode) {
      _storePreferences =
          _storePreferences.copyWith(currencyCode: profile.currencyCode);
      await _writeUiConfig();
    }
    notifyListeners();
    unawaited(
      recordAuditEvent(
        module: AuditModule.settings,
        action: 'settings.profile_updated',
        severity: AuditSeverity.info,
        entityType: 'Store Profile',
        entityLabel: profile.storeName,
        summary: 'Updated business profile for ${profile.storeName}',
      ),
    );
  }

  Map<String, Object?> _profileToMap(AppProfileData profile) {
    final preset = BusinessTypeCatalog.byId(
      profile.businessType.isNotEmpty
          ? profile.businessType
          : _storePreferences.businessType,
    );
    return <String, Object?>{
      'store_name': profile.storeName,
      'owner_name': profile.ownerName,
      'role_title': profile.roleTitle,
      'business_type': preset.id,
      'business_category': profile.businessCategory.trim().isNotEmpty
          ? profile.businessCategory.trim()
          : preset.labelEn,
      'contact_number': profile.contactNumber,
      'email_address': profile.emailAddress,
      'physical_address': profile.physicalAddress,
      'member_since': profile.memberSince,
      'tax_id': profile.taxId,
      'weekday_open': profile.weekdayOpen,
      'weekday_close': profile.weekdayClose,
      'saturday_open': profile.saturdayOpen,
      'saturday_close': profile.saturdayClose,
      'sunday_schedule': profile.sundaySchedule,
      'open_24_hours': profile.open24Hours ? 1 : 0,
      'logo_path': profile.logoPath,
      // Connected Aza Market storefront availability & fulfilment metadata
      'marketplace_enabled': _storePreferences.marketplaceEnabled ? 1 : 0,
      'store_status': _storePreferences.storeAvailability,
      'supports_delivery': _storePreferences.supportsDelivery ? 1 : 0,
      'supports_pickup': _storePreferences.supportsPickup ? 1 : 0,
      'supports_dine_in': _storePreferences.supportsDineInOrBooking ? 1 : 0,
      'delivery_fee_tzs': _storePreferences.deliveryFeeTzs,
      'free_delivery_over_tzs': _storePreferences.freeDeliveryOverTzs,
      'prep_time_minutes': _storePreferences.prepTimeMinutes,
      'service_area': _storePreferences.serviceArea,
      'store_tagline': _storePreferences.storeTagline,
    };
  }
}
