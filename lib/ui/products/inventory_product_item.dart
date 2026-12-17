import '../models/product_item.dart';

class InventoryProductItem {
  const InventoryProductItem({
    required this.code,
    required this.name,
    required this.category,
    required this.purchasePrice,
    required this.sellingPrice,
    required this.stockCount,
    required this.stockState,
    required this.artType,
    this.imagePath,
    this.unit = 'Pcs',
    this.allowFractional = false,
    this.packName,
    this.packSize,
    this.sellingMode,
    this.packPrice,
    this.costRatio,
    this.trackStock = true,
    this.amountPresets = const <double>[],
    this.portions = const <ProductPortion>[],
    this.expiryDate,
    this.expiryAlertDays = 30,
    this.categoryData = const <String, Object?>{},
  });

  final String code;
  final String name;
  final String category;
  final double purchasePrice;
  final double sellingPrice;
  final double stockCount;
  final InventoryStockState stockState;
  final ProductArtType artType;
  final String? imagePath;
  final String unit;
  final bool allowFractional;
  final String? packName;
  final double? packSize;
  final ProductSellingMode? sellingMode;
  final double? packPrice;
  final double? costRatio;
  final bool trackStock;
  final List<double> amountPresets;
  final List<ProductPortion> portions;
  final DateTime? expiryDate;
  final int expiryAlertDays;
  final Map<String, Object?> categoryData;

  ProductSellingMode get effectiveSellingMode =>
      sellingMode ??
      parseProductSellingMode(
        categoryData['selling_mode'],
        allowFractional: allowFractional,
        unit: unit,
      );

  bool get isAmountOnly => effectiveSellingMode == ProductSellingMode.amount;

  /// Controls whether this item is published on the connected Aza Market app.
  /// Defaults to `true` so existing catalog items are immediately discoverable
  /// unless the merchant explicitly hides them.
  bool get isListedOnline {
    final raw = categoryData['marketplace_listed'];
    if (raw == null) return true;
    if (raw is bool) return raw;
    if (raw is num) return raw != 0;
    final s = raw.toString().trim().toLowerCase();
    return s != 'false' && s != '0' && s != 'no';
  }

  bool get isMeasuredMode =>
      effectiveSellingMode == ProductSellingMode.measured;

  bool get hasBulkPack =>
      (packName?.trim().isNotEmpty ?? false) && (packSize ?? 0) > 0;

  double? get effectivePackPrice => (packPrice != null && packPrice! > 0)
      ? packPrice
      : (hasBulkPack ? sellingPrice * packSize! : null);

  double? get effectiveCostRatio {
    if (costRatio != null && costRatio! > 0) return costRatio;
    final raw = (categoryData['cost_ratio'] as num?)?.toDouble();
    return (raw != null && raw > 0) ? raw : null;
  }

  /// Cost value of remaining stock on hand (handles both unit and value-pool modes).
  double get inventoryCostValue {
    if (isAmountOnly) {
      if (!trackStock) return 0.0;
      final ratio = effectiveCostRatio;
      return ratio != null ? stockCount * ratio : 0.0;
    }
    return purchasePrice * stockCount;
  }

  /// Expected retail value of remaining stock on hand.
  double get inventoryRetailValue {
    if (isAmountOnly) {
      return trackStock ? stockCount : 0.0;
    }
    return sellingPrice * stockCount;
  }

  DateTime? get effectiveExpiryDate =>
      expiryDate ?? parseExpiryDate(categoryData['expiry_date']);

  int get effectiveExpiryAlertDays {
    if (expiryAlertDays > 0) return expiryAlertDays;
    final raw = (categoryData['expiry_alert_days'] as num?)?.toInt();
    return (raw != null && raw > 0) ? raw : 30;
  }

  int? get daysUntilExpiry => computeDaysUntilExpiry(effectiveExpiryDate);

  bool get hasExpiryDate => effectiveExpiryDate != null;

  bool get isExpired {
    final days = daysUntilExpiry;
    return days != null && days < 0;
  }

  bool get isExpiringSoon {
    final days = daysUntilExpiry;
    return days != null && days >= 0 && days <= effectiveExpiryAlertDays;
  }

  String get sellingPriceLabel => isAmountOnly
      ? 'By amount'
      : 'TSH ${sellingPrice.toStringAsFixed(0)}';

  InventoryProductItem copyWith({
    String? code,
    String? name,
    String? category,
    double? purchasePrice,
    double? sellingPrice,
    double? stockCount,
    InventoryStockState? stockState,
    ProductArtType? artType,
    String? imagePath,
    String? unit,
    bool? allowFractional,
    String? packName,
    double? packSize,
    bool clearBulkPack = false,
    ProductSellingMode? sellingMode,
    double? packPrice,
    bool clearPackPrice = false,
    double? costRatio,
    bool clearCostRatio = false,
    bool? trackStock,
    List<double>? amountPresets,
    List<ProductPortion>? portions,
    DateTime? expiryDate,
    bool clearExpiryDate = false,
    int? expiryAlertDays,
    Map<String, Object?>? categoryData,
  }) {
    return InventoryProductItem(
      code: code ?? this.code,
      name: name ?? this.name,
      category: category ?? this.category,
      purchasePrice: purchasePrice ?? this.purchasePrice,
      sellingPrice: sellingPrice ?? this.sellingPrice,
      stockCount: stockCount ?? this.stockCount,
      stockState: stockState ?? this.stockState,
      artType: artType ?? this.artType,
      imagePath: imagePath ?? this.imagePath,
      unit: unit ?? this.unit,
      allowFractional: allowFractional ?? this.allowFractional,
      packName: clearBulkPack ? null : (packName ?? this.packName),
      packSize: clearBulkPack ? null : (packSize ?? this.packSize),
      sellingMode: sellingMode ?? this.sellingMode,
      packPrice: clearPackPrice ? null : (packPrice ?? this.packPrice),
      costRatio: clearCostRatio ? null : (costRatio ?? this.costRatio),
      trackStock: trackStock ?? this.trackStock,
      amountPresets: amountPresets ?? this.amountPresets,
      portions: portions ?? this.portions,
      expiryDate: clearExpiryDate ? null : (expiryDate ?? this.expiryDate),
      expiryAlertDays: expiryAlertDays ?? this.expiryAlertDays,
      categoryData: categoryData ?? this.categoryData,
    );
  }
}

enum InventoryStockState {
  inStock,
  lowStock,
  outOfStock,
}
