import '../ui/models/product_item.dart';

/// Represents a completed sale order with all transaction details.
class CompletedOrder {
  /// Creates an immutable completed order record.
  const CompletedOrder({
    required this.id,
    required this.dateTime,
    required this.date,
    required this.time,
    required this.total,
    required this.status,
    required this.cashierName,
    required this.register,
    required this.paymentMethod,
    required this.cashTendered,
    required this.changeDue,
    required this.lines,
    this.customerName,
    this.discountAmount,
    this.discountLabel,
    this.taxExempt = false,
  });

  final String id;
  final String dateTime;
  final String date;
  final String time;
  final double total;
  final String status;
  final String cashierName;
  final String register;
  final String paymentMethod;
  final double cashTendered;
  final double changeDue;
  final List<OrderLine> lines;
  final String? customerName;
  final double? discountAmount;
  final String? discountLabel;
  final bool taxExempt;

  Map<String, Object?> toCheckoutMap() => {
        'id': id,
        'date_time': dateTime,
        'date_label': date,
        'time_label': time,
        'total': total,
        'status': status,
        'cashier_name': cashierName,
        'register_name': register,
        'payment_method': paymentMethod,
        'cash_tendered': cashTendered,
        'change_due': changeDue,
        'customer_name': customerName,
        'discount_amount': discountAmount,
        'discount_label': discountLabel,
        'tax_exempt': taxExempt,
        'lines': [
          for (final line in lines)
            {
              'item_code': line.itemCode,
              'item_category': line.itemCategory,
              'item_name': line.itemName,
              'item_size': line.itemSize,
              'quantity': line.quantity,
              'unit_price': line.unitPrice,
              'unit_price_value': line.unitPriceValue,
              'unit_cost': line.unitCost,
              if (line.discountPercent > 0) 'discount_percent': line.discountPercent,
              'art_type': line.artType.name,
              'image_path': line.imagePath,
              'item_unit': line.unit,
            },
        ],
      };

  Map<String, Object?> creditEntry(String customerId) => {
        'id': 'DEB-$id',
        'customer_id': customerId,
        'customer_name': customerName,
        'type': 'charge',
        'amount': parseSplitTenderAmounts(paymentMethod, total).credit,
        'order_id': id,
        'note': 'Credit sale $id',
        'recorded_by': cashierName,
        'created_at': dateTime,
      };

  /// Receipt reference printed on customer copies (the order id).
  String get receiptNo => id;

  /// True when the order has been voided, refunded, or cancelled.
  bool get isReversed =>
      RegExp(r'void|refund|cancel', caseSensitive: false).hasMatch(status);

  CompletedOrder copyWith({
    String? id,
    String? dateTime,
    String? date,
    String? time,
    double? total,
    String? status,
    String? cashierName,
    String? register,
    String? paymentMethod,
    double? cashTendered,
    double? changeDue,
    List<OrderLine>? lines,
    String? customerName,
    double? discountAmount,
    String? discountLabel,
  }) {
    return CompletedOrder(
      id: id ?? this.id,
      dateTime: dateTime ?? this.dateTime,
      date: date ?? this.date,
      time: time ?? this.time,
      total: total ?? this.total,
      status: status ?? this.status,
      cashierName: cashierName ?? this.cashierName,
      register: register ?? this.register,
      paymentMethod: paymentMethod ?? this.paymentMethod,
      cashTendered: cashTendered ?? this.cashTendered,
      changeDue: changeDue ?? this.changeDue,
      lines: lines ?? this.lines,
      taxExempt: taxExempt,
      customerName: customerName ?? this.customerName,
      discountAmount: discountAmount ?? this.discountAmount,
      discountLabel: discountLabel ?? this.discountLabel,
    );
  }
}

/// Splits a payment method string (single tender or `Split: Cash (...) + ...`)
/// into exact Cash, Credit, and Non-Cash (Card/Mobile/Bank) amounts.
({double cash, double credit, double nonCash}) parseSplitTenderAmounts(
  String paymentMethod,
  double orderTotal,
) {
  final raw = paymentMethod.trim();
  final lower = raw.toLowerCase();
  if (lower.startsWith('split:')) {
    final body = raw.substring(raw.indexOf(':') + 1);
    final parts = body.split('+');
    var cash = 0.0;
    var credit = 0.0;
    var nonCash = 0.0;
    final amountPattern = RegExp(r'\(([^)]+)\)');
    for (final part in parts) {
      final seg = part.trim();
      final match = amountPattern.firstMatch(seg);
      if (match == null) continue;
      final numeric = match.group(1)!.replaceAll(RegExp(r'[^0-9.]'), '');
      final amt = double.tryParse(numeric) ?? 0.0;
      if (amt <= 0) continue;
      final methodLower = seg.substring(0, match.start).trim().toLowerCase();
      if (methodLower.contains('cash')) {
        cash += amt;
      } else if (methodLower.contains('credit') ||
          methodLower.contains('debt') ||
          methodLower.contains('kopesh')) {
        credit += amt;
      } else {
        nonCash += amt;
      }
    }
    if (cash + credit + nonCash > 0.001) {
      return (
        cash: cash.clamp(0.0, orderTotal).toDouble(),
        credit: credit.clamp(0.0, orderTotal).toDouble(),
        nonCash: nonCash.clamp(0.0, orderTotal).toDouble(),
      );
    }
  }
  if (lower.contains('credit') ||
      lower.contains('debt') ||
      lower.contains('kopesh')) {
    return (cash: 0.0, credit: orderTotal, nonCash: 0.0);
  }
  if (lower.contains('cash')) {
    return (cash: orderTotal, credit: 0.0, nonCash: 0.0);
  }
  return (cash: 0.0, credit: 0.0, nonCash: orderTotal);
}

/// Single line item within an order.
/// Links to product data and calculates line total.
class OrderLine {
  const OrderLine({
    required this.itemCode,
    required this.itemCategory,
    required this.itemName,
    required this.itemSize,
    required this.quantity,
    required this.unitPrice,
    required this.unitPriceValue,
    required this.artType,
    required this.imagePath,
    this.unitCost,
    this.unit = 'Pcs',
    this.discountPercent = 0,
  });

  final String? itemCode;
  final String? itemCategory;
  final String itemName;
  final String itemSize;
  final double quantity;
  final String unitPrice;
  final double unitPriceValue;
  final double discountPercent;
  final ProductArtType artType;
  final String? imagePath;
  final double? unitCost;
  final String unit;

  double get lineTotal => ((unitPriceValue * quantity) * 100).round() / 100;

  ProductItem get product => ProductItem(
        itemName,
        itemSize,
        unitPriceValue.toString(),
        artType,
        code: itemCode,
        category: itemCategory,
        imagePath: imagePath,
        unit: unit,
        quantity: quantity,
      );
}
