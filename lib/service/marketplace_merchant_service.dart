import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../ui/models/product_item.dart';
import 'pos_local_store.dart';

class IncomingMarketplaceItem {
  const IncomingMarketplaceItem({
    required this.code,
    required this.name,
    required this.quantity,
    required this.unitPrice,
    required this.lineTotal,
  });

  final String code;
  final String name;
  final double quantity;
  final double unitPrice;
  final double lineTotal;

  factory IncomingMarketplaceItem.fromJson(Map<String, dynamic> json) {
    final qty = (json['quantity'] as num?)?.toDouble() ??
        (json['qty'] as num?)?.toDouble() ??
        1.0;
    final price = (json['price_tzs'] as num?)?.toDouble() ??
        (json['unit_price'] as num?)?.toDouble() ??
        0.0;
    final total = (json['line_total_tzs'] as num?)?.toDouble() ?? (price * qty);
    return IncomingMarketplaceItem(
      code: (json['code'] ?? json['item_code'] ?? '').toString().trim(),
      name: (json['name'] ?? json['item_name'] ?? 'Item').toString().trim(),
      quantity: qty <= 0 ? 1.0 : qty,
      unitPrice: price,
      lineTotal: total,
    );
  }
}

class IncomingMarketplaceOrder {
  const IncomingMarketplaceOrder({
    required this.id,
    required this.customerName,
    required this.customerPhone,
    required this.fulfilment,
    required this.paymentMethod,
    required this.deliveryAddress,
    required this.status,
    required this.subtotalTzs,
    required this.deliveryFeeTzs,
    required this.totalTzs,
    required this.items,
    required this.createdAt,
    this.recordedInPos = false,
  });

  final String id;
  final String customerName;
  final String customerPhone;
  final String fulfilment; // 'delivery' | 'pickup'
  final String paymentMethod;
  final String deliveryAddress;
  final String status; // 'placed' | 'confirmed' | 'paid' | 'fulfilling' | 'completed' | 'cancelled'
  final int subtotalTzs;
  final int deliveryFeeTzs;
  final int totalTzs;
  final List<IncomingMarketplaceItem> items;
  final String createdAt;
  final bool recordedInPos;

  bool get isActive =>
      status != 'completed' && status != 'cancelled';

  bool get isDelivery => fulfilment.toLowerCase() == 'delivery';

  IncomingMarketplaceOrder copyWith({
    String? status,
    bool? recordedInPos,
  }) {
    return IncomingMarketplaceOrder(
      id: id,
      customerName: customerName,
      customerPhone: customerPhone,
      fulfilment: fulfilment,
      paymentMethod: paymentMethod,
      deliveryAddress: deliveryAddress,
      status: status ?? this.status,
      subtotalTzs: subtotalTzs,
      deliveryFeeTzs: deliveryFeeTzs,
      totalTzs: totalTzs,
      items: items,
      createdAt: createdAt,
      recordedInPos: recordedInPos ?? this.recordedInPos,
    );
  }

  factory IncomingMarketplaceOrder.fromJson(Map<String, dynamic> json) {
    final rawItems = json['items'] ?? json['items_json'];
    List<dynamic> decodedItems = const [];
    if (rawItems is List) {
      decodedItems = rawItems;
    } else if (rawItems is String && rawItems.trim().isNotEmpty) {
      try {
        final parsed = jsonDecode(rawItems);
        if (parsed is List) decodedItems = parsed;
      } catch (_) {}
    }

    int parseCentsOrTzs(Object? tzsVal, Object? centsVal) {
      if (tzsVal is num) return tzsVal.round();
      if (centsVal is num) return (centsVal / 100).round();
      return 0;
    }

    return IncomingMarketplaceOrder(
      id: (json['id'] ?? '').toString(),
      customerName: (json['customer_name'] ?? 'Customer').toString(),
      customerPhone: (json['customer_phone'] ?? '').toString(),
      fulfilment: (json['fulfilment'] ?? 'delivery').toString(),
      paymentMethod: (json['payment_method'] ?? 'M-Pesa').toString(),
      deliveryAddress: (json['delivery_address'] ?? '').toString(),
      status: (json['status'] ?? 'placed').toString().toLowerCase(),
      subtotalTzs: parseCentsOrTzs(json['subtotal_tzs'], json['subtotal_cents']),
      deliveryFeeTzs:
          parseCentsOrTzs(json['delivery_fee_tzs'], json['delivery_fee_cents']),
      totalTzs: parseCentsOrTzs(json['total_tzs'], json['total_cents']),
      items: decodedItems
          .whereType<Map>()
          .map((m) => IncomingMarketplaceItem.fromJson(Map<String, dynamic>.from(m)))
          .toList(),
      createdAt: (json['created_at'] ?? '').toString(),
    );
  }
}

/// Manages incoming Aza Market orders inside Aza POS so merchants can confirm
/// stock, prepare pickup/Bolt deliveries, and auto-record completed sales into
/// the POS ledger & inventory in one tap.
class MarketplaceMerchantService extends ChangeNotifier {
  MarketplaceMerchantService._();

  static final MarketplaceMerchantService instance =
      MarketplaceMerchantService._();

  final List<IncomingMarketplaceOrder> _orders = <IncomingMarketplaceOrder>[];
  bool _loading = false;
  String? _lastError;

  List<IncomingMarketplaceOrder> get orders => List.unmodifiable(_orders);
  bool get loading => _loading;
  String? get lastError => _lastError;

  int get pendingCount => _orders.where((o) => o.isActive).length;

  Future<void> refreshOrders(PosLocalStore store) async {
    final api = store.cloudApi;
    if (api == null || api.token == null || api.token!.isEmpty) {
      return;
    }
    _loading = true;
    _lastError = null;
    notifyListeners();
    try {
      final rows = await api.fetchMarketplaceOrders();
      final recordedIds = _orders
          .where((o) => o.recordedInPos)
          .map((o) => o.id)
          .toSet();
      _orders
        ..clear()
        ..addAll(
          rows.map((r) {
            final parsed = IncomingMarketplaceOrder.fromJson(r);
            return parsed.copyWith(
              recordedInPos: recordedIds.contains(parsed.id),
            );
          }),
        );
    } catch (e) {
      _lastError = e.toString();
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  /// Updates the marketplace order status and, when completed, records the
  /// sale directly into Aza POS so stock, revenue, and reports stay unified.
  Future<void> updateStatus({
    required PosLocalStore store,
    required IncomingMarketplaceOrder order,
    required String nextStatus,
  }) async {
    final api = store.cloudApi;
    if (api != null && api.token != null && api.token!.isNotEmpty) {
      await api.updateMarketplaceOrderStatus(order.id, nextStatus);
    }

    var recorded = order.recordedInPos;
    if (nextStatus == 'completed' && !recorded) {
      recorded = await _recordSaleIntoPos(store, order);
    }

    final idx = _orders.indexWhere((o) => o.id == order.id);
    if (idx != -1) {
      _orders[idx] = order.copyWith(
        status: nextStatus,
        recordedInPos: recorded,
      );
      notifyListeners();
    }
  }

  Future<bool> _recordSaleIntoPos(
    PosLocalStore store,
    IncomingMarketplaceOrder order,
  ) async {
    try {
      final lines = <OrderLineItem>[];
      for (final item in order.items) {
        ProductItem? matched;
        if (item.code.isNotEmpty) {
          for (final p in store.products) {
            if ((p.code ?? '').toLowerCase() == item.code.toLowerCase()) {
              matched = p;
              break;
            }
          }
        }
        matched ??= ProductItem(
          item.name,
          '',
          item.unitPrice.toStringAsFixed(0),
          ProductArtType.coke,
          code: 'CUSTOM-MKT-${order.id}-${lines.length}',
          category: 'Online Order',
          customPrice: item.unitPrice,
        );
        lines.add(
          OrderLineItem(
            product: matched,
            quantity: item.quantity,
            customPrice: item.unitPrice > 0 ? item.unitPrice : null,
          ),
        );
      }
      if (lines.isEmpty) return false;
      await store.completeCashSale(
        items: lines,
        cashTendered: order.totalTzs.toDouble(),
        cashierName: store.currentUser?.name ??
            (store.profile.ownerName.isNotEmpty
                ? store.profile.ownerName
                : 'Online Store'),
        registerName: store.storePreferences.defaultRegisterName.isNotEmpty
            ? store.storePreferences.defaultRegisterName
            : 'Online Store',
        customerName: order.customerName,
        paymentMethod: order.paymentMethod.isNotEmpty
            ? order.paymentMethod
            : 'Mobile Money',
      );
      return true;
    } catch (_) {
      return false;
    }
  }
}
