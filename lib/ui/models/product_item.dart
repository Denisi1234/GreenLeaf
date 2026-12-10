import 'package:flutter/material.dart';

/// How an inventory item is priced and sold at the register.
enum ProductSellingMode {
  /// Sold by whole count (e.g. Pcs, Box) with optional bulk pack pricing.
  unit('unit'),

  /// Sold by measured quantity (Kg, g, L, mL, m), money amount, or quick portions.
  measured('measured'),

  /// Sold purely by money amount (e.g. cooking oil from a bucket, loose sweets).
  amount('amount');

  const ProductSellingMode(this.wireValue);
  final String wireValue;
}

ProductSellingMode parseProductSellingMode(
  Object? raw, {
  bool allowFractional = false,
  String unit = 'Pcs',
}) {
  final text = raw?.toString().trim().toLowerCase() ?? '';
  for (final mode in ProductSellingMode.values) {
    if (mode.wireValue == text) return mode;
  }
  if (allowFractional) return ProductSellingMode.measured;
  final u = unit.trim().toLowerCase();
  if (u == 'kg' || u == 'g' || u == 'l' || u == 'ml' || u == 'm') {
    return ProductSellingMode.measured;
  }
  return ProductSellingMode.unit;
}

/// Named quick-tap portion for measured items (e.g. Kijiko = 200, Robo = 800).
class ProductPortion {
  const ProductPortion({
    required this.label,
    required this.price,
    this.quantity,
  });

  final String label;
  final double price;
  final double? quantity;

  Map<String, Object?> toJson() => {
        'label': label,
        'price': price,
        if (quantity != null && quantity! > 0) 'quantity': quantity,
      };

  static ProductPortion? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final label = raw['label']?.toString().trim() ?? '';
    final price = (raw['price'] as num?)?.toDouble() ?? 0.0;
    final quantity = (raw['quantity'] as num?)?.toDouble();
    if (label.isEmpty || price <= 0) return null;
    return ProductPortion(
      label: label,
      price: price,
      quantity: (quantity != null && quantity > 0) ? quantity : null,
    );
  }
}

/// Shared calendar-date expiry utilities so catalog and inventory match exactly.
int? computeDaysUntilExpiry(DateTime? expiryDate, {DateTime? now}) {
  if (expiryDate == null) return null;
  final ref = now ?? DateTime.now();
  final today = DateTime(ref.year, ref.month, ref.day);
  final expDay = DateTime(expiryDate.year, expiryDate.month, expiryDate.day);
  return expDay.difference(today).inDays;
}

DateTime? parseExpiryDate(Object? raw) {
  if (raw == null) return null;
  if (raw is DateTime) return DateTime(raw.year, raw.month, raw.day);
  final text = raw.toString().trim();
  if (text.isEmpty) return null;
  final parsed = DateTime.tryParse(text);
  if (parsed == null) return null;
  return DateTime(parsed.year, parsed.month, parsed.day);
}

String formatExpiryDateIso(DateTime date) {
  final y = date.year.toString().padLeft(4, '0');
  final m = date.month.toString().padLeft(2, '0');
  final d = date.day.toString().padLeft(2, '0');
  return '$y-$m-$d';
}

/// Product item model for catalog and cart operations.
class ProductItem {
  const ProductItem(
    this.name,
    this.size,
    this.price,
    this.type, {
    this.code,
    this.category,
    this.imagePath,
    this.unit = 'Pcs',
    this.allowFractional = false,
    this.quantity = 1.0,
    this.customPrice,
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
  });

  final String name;
  final String size;
  final String price;
  final ProductArtType type;
  final String? code;
  final String? category;
  final String? imagePath;
  final String unit;
  final bool allowFractional;
  final double quantity;
  final double? customPrice;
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

  ProductSellingMode get effectiveSellingMode =>
      sellingMode ??
      parseProductSellingMode(
        null,
        allowFractional: allowFractional,
        unit: unit,
      );

  bool get isAmountOnly => effectiveSellingMode == ProductSellingMode.amount;

  bool get isMeasuredMode =>
      effectiveSellingMode == ProductSellingMode.measured;

  double get priceValue => double.tryParse(price) ?? 0;

  double get effectiveUnitPrice => customPrice ?? priceValue;

  double get effectivePackPrice {
    if (packPrice != null && packPrice! > 0) return packPrice!;
    if (packSize != null && packSize! > 0) return priceValue * packSize!;
    return priceValue;
  }

  double? get effectivePackUnitPrice {
    if (packSize == null || packSize! <= 0) return null;
    if (packPrice == null || packPrice! <= 0) return null;
    return packPrice! / packSize!;
  }

  int? get daysUntilExpiry => computeDaysUntilExpiry(expiryDate);

  bool get isExpired {
    final days = daysUntilExpiry;
    return days != null && days < 0;
  }

  bool get isExpiringSoon {
    final days = daysUntilExpiry;
    return days != null && days >= 0 && days <= expiryAlertDays;
  }

  double get lineTotal => ((effectiveUnitPrice * quantity) * 100).round() / 100;

  ProductItem copyWith({
    double? quantity,
    double? customPrice,
    bool clearCustomPrice = false,
    String? unit,
    bool? allowFractional,
    String? packName,
    double? packSize,
    ProductSellingMode? sellingMode,
    double? packPrice,
    double? costRatio,
    bool? trackStock,
    List<double>? amountPresets,
    List<ProductPortion>? portions,
    DateTime? expiryDate,
    bool clearExpiryDate = false,
    int? expiryAlertDays,
  }) {
    return ProductItem(
      name,
      size,
      price,
      type,
      code: code,
      category: category,
      imagePath: imagePath,
      unit: unit ?? this.unit,
      allowFractional: allowFractional ?? this.allowFractional,
      quantity: quantity ?? this.quantity,
      customPrice: clearCustomPrice ? null : (customPrice ?? this.customPrice),
      packName: packName ?? this.packName,
      packSize: packSize ?? this.packSize,
      sellingMode: sellingMode ?? this.sellingMode,
      packPrice: packPrice ?? this.packPrice,
      costRatio: costRatio ?? this.costRatio,
      trackStock: trackStock ?? this.trackStock,
      amountPresets: amountPresets ?? this.amountPresets,
      portions: portions ?? this.portions,
      expiryDate: clearExpiryDate ? null : (expiryDate ?? this.expiryDate),
      expiryAlertDays: expiryAlertDays ?? this.expiryAlertDays,
    );
  }
}

/// Category navigation item for product filtering.
class CategoryItem {
  const CategoryItem(this.label, this.icon, this.isActive);

  final String label;
  final IconData icon;
  final bool isActive;
}

/// Line item in an order with mutable quantity and line discount / price override.
class OrderLineItem {
  OrderLineItem({
    required this.product,
    required this.quantity,
    this.discountPercent = 0.0,
    this.customPrice,
  });

  final ProductItem product;
  double quantity;
  double discountPercent; // e.g. 10.0 for 10%
  double? customPrice; // price override per unit if set

  double get unitPrice => customPrice ?? product.effectiveUnitPrice;

  double get lineDiscountAmount =>
      (unitPrice * quantity) * (discountPercent.clamp(0.0, 100.0) / 100.0);

  double get totalPrice =>
      (((unitPrice * quantity) - lineDiscountAmount) * 100).round() / 100;
}

enum ProductArtType {
  aquafina,
  coke,
  lays,
  galaxy,
  kelloggs,
  dove,
  colgate,
  dettol,
  tide,
}

