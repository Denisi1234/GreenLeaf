class StorePreferences {
  static const int currentThemeDefaultVersion = 2;
  static const String defaultAppTheme = 'light';

  const StorePreferences({
    this.lowStockThreshold = 20,
    this.dateFormat = 'MMM d, yyyy',
    this.timeFormat = '12h',
    this.autoDailySmsReport = true,
    this.dailySmsTime = '21:00',
    this.lastDailySmsDate = '',
    this.ownerSmsPhone = '',
    this.defaultRegisterName = 'Register 1',
    this.thermalPrinterName = '',
    this.thermalPrinterAddress = '',
    this.thermalPaperWidthMm = 58,
    this.openCashDrawerOnPrint = false,
    this.autoPrintReceipt = false,
    this.enableAdvancedAccounting = false,
    this.requireOpenShiftForSales = false,
    this.currencyCode = 'TSh',
    this.defaultCheckoutMode = 'library',
    this.favoriteProductCodes = const <String>[],
    this.staffPins = const <String, String>{},
    this.appTheme = defaultAppTheme,
    this.themeDefaultVersion = currentThemeDefaultVersion,
    this.businessType = 'retail',
    this.marketplaceEnabled = true,
    this.storeAvailability = 'open',
    this.supportsDelivery = true,
    this.supportsPickup = true,
    this.supportsDineInOrBooking = false,
    this.deliveryFeeTzs = 2500,
    this.freeDeliveryOverTzs = 25000,
    this.prepTimeMinutes = 20,
    this.serviceArea = 'Dar es Salaam',
    this.storeTagline = '',
  });

  static const currencyOptions = <String>[
    'TSh',
    'KES',
    'UGX',
    'RWF',
    'USD',
    'EUR',
    'GBP',
    'ZAR',
  ];

  static const checkoutModeOptions = <String>[
    'keypad',
    'library',
    'favorites',
  ];

  static const themeOptions = <String>[
    'graphite',
    'whatsapp_dark',
    'system',
    'light',
    'slate',
    'warm',
    'emerald',
    'dark',
    'oled',
  ];

  static const dateFormatOptions = <String>[
    'MMM d, yyyy',
    'd MMM yyyy',
    'dd/MM/yyyy',
    'MM/dd/yyyy',
    'yyyy-MM-dd',
  ];

  static const timeFormatOptions = <String>['12h', '24h'];

  final int lowStockThreshold;
  final String dateFormat;
  final String timeFormat;
  final bool autoDailySmsReport;
  final String dailySmsTime;
  final String lastDailySmsDate;
  final String ownerSmsPhone;
  final String defaultRegisterName;
  final String thermalPrinterName;
  final String thermalPrinterAddress;
  final int thermalPaperWidthMm;
  final bool openCashDrawerOnPrint;
  final bool autoPrintReceipt;
  final bool enableAdvancedAccounting;
  final bool requireOpenShiftForSales;
  final String currencyCode;
  final String defaultCheckoutMode;
  final List<String> favoriteProductCodes;
  final Map<String, String> staffPins;
  final String appTheme;
  final int themeDefaultVersion;
  final String businessType;
  final bool marketplaceEnabled;
  final String storeAvailability; // 'open' | 'busy' | 'closed'
  final bool supportsDelivery;
  final bool supportsPickup;
  final bool supportsDineInOrBooking;
  final int deliveryFeeTzs;
  final int freeDeliveryOverTzs;
  final int prepTimeMinutes;
  final String serviceArea;
  final String storeTagline;

  bool get uses24HourTime => timeFormat == '24h';
  bool get isOnlineOpen => marketplaceEnabled && storeAvailability == 'open';
  bool get isOnlinePaused => marketplaceEnabled && storeAvailability == 'busy';

  StorePreferences copyWith({
    int? lowStockThreshold,
    String? dateFormat,
    String? timeFormat,
    bool? autoDailySmsReport,
    String? dailySmsTime,
    String? lastDailySmsDate,
    String? ownerSmsPhone,
    String? defaultRegisterName,
    String? thermalPrinterName,
    String? thermalPrinterAddress,
    int? thermalPaperWidthMm,
    bool? openCashDrawerOnPrint,
    bool? autoPrintReceipt,
    bool? enableAdvancedAccounting,
    bool? requireOpenShiftForSales,
    String? currencyCode,
    String? defaultCheckoutMode,
    List<String>? favoriteProductCodes,
    Map<String, String>? staffPins,
    String? appTheme,
    int? themeDefaultVersion,
    String? businessType,
    bool? marketplaceEnabled,
    String? storeAvailability,
    bool? supportsDelivery,
    bool? supportsPickup,
    bool? supportsDineInOrBooking,
    int? deliveryFeeTzs,
    int? freeDeliveryOverTzs,
    int? prepTimeMinutes,
    String? serviceArea,
    String? storeTagline,
  }) {
    return StorePreferences(
      lowStockThreshold: lowStockThreshold ?? this.lowStockThreshold,
      dateFormat: dateFormat ?? this.dateFormat,
      timeFormat: timeFormat ?? this.timeFormat,
      autoDailySmsReport: autoDailySmsReport ?? this.autoDailySmsReport,
      dailySmsTime: dailySmsTime ?? this.dailySmsTime,
      lastDailySmsDate: lastDailySmsDate ?? this.lastDailySmsDate,
      ownerSmsPhone: ownerSmsPhone ?? this.ownerSmsPhone,
      defaultRegisterName: defaultRegisterName ?? this.defaultRegisterName,
      thermalPrinterName: thermalPrinterName ?? this.thermalPrinterName,
      thermalPrinterAddress:
          thermalPrinterAddress ?? this.thermalPrinterAddress,
      thermalPaperWidthMm: thermalPaperWidthMm ?? this.thermalPaperWidthMm,
      openCashDrawerOnPrint:
          openCashDrawerOnPrint ?? this.openCashDrawerOnPrint,
      autoPrintReceipt: autoPrintReceipt ?? this.autoPrintReceipt,
      enableAdvancedAccounting:
          enableAdvancedAccounting ?? this.enableAdvancedAccounting,
      requireOpenShiftForSales:
          requireOpenShiftForSales ?? this.requireOpenShiftForSales,
      currencyCode: currencyCode ?? this.currencyCode,
      defaultCheckoutMode: defaultCheckoutMode ?? this.defaultCheckoutMode,
      favoriteProductCodes: favoriteProductCodes ?? this.favoriteProductCodes,
      staffPins: staffPins ?? this.staffPins,
      appTheme: appTheme ?? this.appTheme,
      themeDefaultVersion: themeDefaultVersion ?? this.themeDefaultVersion,
      businessType: businessType ?? this.businessType,
      marketplaceEnabled: marketplaceEnabled ?? this.marketplaceEnabled,
      storeAvailability: storeAvailability ?? this.storeAvailability,
      supportsDelivery: supportsDelivery ?? this.supportsDelivery,
      supportsPickup: supportsPickup ?? this.supportsPickup,
      supportsDineInOrBooking:
          supportsDineInOrBooking ?? this.supportsDineInOrBooking,
      deliveryFeeTzs: deliveryFeeTzs ?? this.deliveryFeeTzs,
      freeDeliveryOverTzs: freeDeliveryOverTzs ?? this.freeDeliveryOverTzs,
      prepTimeMinutes: prepTimeMinutes ?? this.prepTimeMinutes,
      serviceArea: serviceArea ?? this.serviceArea,
      storeTagline: storeTagline ?? this.storeTagline,
    );
  }

  factory StorePreferences.fromJson(Map<String, dynamic> json) {
    final dateFormat = json['dateFormat'] as String? ?? 'MMM d, yyyy';
    final timeFormat = json['timeFormat'] as String? ?? '12h';
    final autoSms = json['autoDailySmsReport'];
    final paperRaw = (json['thermalPaperWidthMm'] as num?)?.toInt() ?? 58;
    final openDrawer = json['openCashDrawerOnPrint'];
    final autoPrint = json['autoPrintReceipt'];
    final advAcc = json['enableAdvancedAccounting'];
    final reqShift = json['requireOpenShiftForSales'];
    final rawCurrency = (json['currencyCode'] as String? ?? 'TSh').trim();
    final resolvedCurrency =
        rawCurrency.isEmpty ? 'TSh' : rawCurrency;
    final rawMode =
        (json['defaultCheckoutMode'] as String? ?? 'library').trim().toLowerCase();
    final resolvedMode =
        checkoutModeOptions.contains(rawMode) ? rawMode : 'library';
    final rawFavs = json['favoriteProductCodes'];
    final favoriteCodes = rawFavs is List
        ? rawFavs
            .map((e) => e.toString().trim())
            .where((e) => e.isNotEmpty)
            .toSet()
            .toList()
        : const <String>[];
    final rawPins = json['staffPins'];
    final pins = <String, String>{};
    if (rawPins is Map) {
      rawPins.forEach((key, value) {
        final k = key.toString().trim();
        final v = value?.toString().trim() ?? '';
        if (k.isNotEmpty && v.isNotEmpty) pins[k] = v;
      });
    }
    final rawTheme =
        (json['appTheme'] as String? ?? defaultAppTheme).trim().toLowerCase();
    final resolvedTheme =
        themeOptions.contains(rawTheme) ? rawTheme : defaultAppTheme;
    bool parseBool(Object? raw, bool fallback) {
      if (raw == null) return fallback;
      if (raw is bool) return raw;
      if (raw is num) return raw != 0;
      final s = raw.toString().trim().toLowerCase();
      if (s == 'true' || s == '1' || s == 'yes') return true;
      if (s == 'false' || s == '0' || s == 'no') return false;
      return fallback;
    }

    final rawBizType =
        (json['businessType'] as String? ?? 'retail').trim().toLowerCase();
    final rawAvail =
        (json['storeAvailability'] as String? ?? 'open').trim().toLowerCase();
    final resolvedAvail =
        const <String>['open', 'busy', 'closed'].contains(rawAvail)
            ? rawAvail
            : 'open';

    return StorePreferences(
      lowStockThreshold:
          ((json['lowStockThreshold'] as num?)?.toInt() ?? 20).clamp(0, 100000),
      dateFormat:
          dateFormatOptions.contains(dateFormat) ? dateFormat : 'MMM d, yyyy',
      timeFormat: timeFormatOptions.contains(timeFormat) ? timeFormat : '12h',
      autoDailySmsReport: autoSms == null
          ? true
          : (autoSms == true ||
              autoSms == 1 ||
              autoSms == '1' ||
              (autoSms is String && autoSms.toLowerCase() == 'true')),
      dailySmsTime: json['dailySmsTime'] as String? ?? '21:00',
      lastDailySmsDate: json['lastDailySmsDate'] as String? ?? '',
      ownerSmsPhone: json['ownerSmsPhone'] as String? ?? '',
      defaultRegisterName:
          json['defaultRegisterName'] as String? ?? 'Register 1',
      thermalPrinterName: json['thermalPrinterName'] as String? ?? '',
      thermalPrinterAddress: json['thermalPrinterAddress'] as String? ?? '',
      thermalPaperWidthMm: paperRaw >= 80 ? 80 : 58,
      openCashDrawerOnPrint: openDrawer == true ||
          openDrawer == 1 ||
          openDrawer == '1' ||
          (openDrawer is String && openDrawer.toLowerCase() == 'true'),
      autoPrintReceipt: autoPrint == true ||
          autoPrint == 1 ||
          autoPrint == '1' ||
          (autoPrint is String && autoPrint.toLowerCase() == 'true'),
      enableAdvancedAccounting: advAcc == true ||
          advAcc == 1 ||
          advAcc == '1' ||
          (advAcc is String && advAcc.toLowerCase() == 'true'),
      requireOpenShiftForSales: reqShift == true ||
          reqShift == 1 ||
          reqShift == '1' ||
          (reqShift is String && reqShift.toLowerCase() == 'true'),
      currencyCode: resolvedCurrency,
      defaultCheckoutMode: resolvedMode,
      favoriteProductCodes: favoriteCodes,
      staffPins: pins,
      appTheme: resolvedTheme,
      themeDefaultVersion: currentThemeDefaultVersion,
      businessType: rawBizType.isEmpty ? 'retail' : rawBizType,
      marketplaceEnabled: parseBool(json['marketplaceEnabled'], true),
      storeAvailability: resolvedAvail,
      supportsDelivery: parseBool(json['supportsDelivery'], true),
      supportsPickup: parseBool(json['supportsPickup'], true),
      supportsDineInOrBooking: parseBool(json['supportsDineInOrBooking'], false),
      deliveryFeeTzs:
          ((json['deliveryFeeTzs'] as num?)?.toInt() ?? 2500).clamp(0, 500000),
      freeDeliveryOverTzs:
          ((json['freeDeliveryOverTzs'] as num?)?.toInt() ?? 25000)
              .clamp(0, 10000000),
      prepTimeMinutes:
          ((json['prepTimeMinutes'] as num?)?.toInt() ?? 20).clamp(5, 240),
      serviceArea: (json['serviceArea'] as String? ?? 'Dar es Salaam').trim(),
      storeTagline: (json['storeTagline'] as String? ?? '').trim(),
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
        'lowStockThreshold': lowStockThreshold,
        'dateFormat': dateFormat,
        'timeFormat': timeFormat,
        'autoDailySmsReport': autoDailySmsReport,
        'dailySmsTime': dailySmsTime,
        'lastDailySmsDate': lastDailySmsDate,
        'ownerSmsPhone': ownerSmsPhone,
        'defaultRegisterName': defaultRegisterName,
        'thermalPrinterName': thermalPrinterName,
        'thermalPrinterAddress': thermalPrinterAddress,
        'thermalPaperWidthMm': thermalPaperWidthMm,
        'openCashDrawerOnPrint': openCashDrawerOnPrint,
        'autoPrintReceipt': autoPrintReceipt,
        'enableAdvancedAccounting': enableAdvancedAccounting,
        'requireOpenShiftForSales': requireOpenShiftForSales,
        'currencyCode': currencyCode,
        'defaultCheckoutMode': defaultCheckoutMode,
        'favoriteProductCodes': favoriteProductCodes,
        'staffPins': staffPins,
        'appTheme': appTheme,
        'themeDefaultVersion': themeDefaultVersion,
        'businessType': businessType,
        'marketplaceEnabled': marketplaceEnabled,
        'storeAvailability': storeAvailability,
        'supportsDelivery': supportsDelivery,
        'supportsPickup': supportsPickup,
        'supportsDineInOrBooking': supportsDineInOrBooking,
        'deliveryFeeTzs': deliveryFeeTzs,
        'freeDeliveryOverTzs': freeDeliveryOverTzs,
        'prepTimeMinutes': prepTimeMinutes,
        'serviceArea': serviceArea,
        'storeTagline': storeTagline,
      };
}
