import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../models/marketplace_models.dart';

class AzaApiException implements Exception {
  AzaApiException(this.message, [this.statusCode]);
  final String message;
  final int? statusCode;

  @override
  String toString() => message;
}

class LiveStoreSnapshot {
  const LiveStoreSnapshot({
    required this.shop,
    required this.products,
    required this.listings,
  });

  final MarketplaceShop shop;
  final List<CanonicalProduct> products;
  final List<ShopListing> listings;
}

class PublicMarketplaceCatalog {
  const PublicMarketplaceCatalog({
    required this.shops,
    required this.products,
    required this.listings,
  });

  final List<MarketplaceShop> shops;
  final List<CanonicalProduct> products;
  final List<ShopListing> listings;
}

/// Connects directly to the shared Aza POS & Aza Market PHP REST API (`backend/public`).
class AzaPosApiClient {
  AzaPosApiClient({http.Client? httpClient})
      : _client = httpClient ?? http.Client();

  final http.Client _client;

  /// Shares the exact same production backend URL as Aza POS (`PhpApiClient`).
  static const String defaultApiBaseUrl = String.fromEnvironment(
    'AZA_API_URL',
    defaultValue: 'https://api.azagroup.co.tz/api',
  );

  static String? _cleanImageUrl(Object? raw) {
    final s = (raw ?? '').toString().trim();
    if (s.startsWith('http://') || s.startsWith('https://')) return s;
    return null;
  }

  Future<Map<String, dynamic>> _request(
    String baseUrl,
    String path, {
    String method = 'GET',
    String? token,
    String? storeId,
    Map<String, dynamic>? body,
  }) async {
    final cleanBase = baseUrl.replaceAll(RegExp(r'/+$'), '');
    final cleanPath = path.startsWith('/') ? path : '/$path';
    final uri = Uri.parse('$cleanBase$cleanPath');

    final headers = <String, String>{
      'Accept': 'application/json',
      if (body != null) 'Content-Type': 'application/json',
      if (token != null && token.isNotEmpty) 'Authorization': 'Bearer $token',
      if (storeId != null && storeId.isNotEmpty) 'X-Store-Id': storeId,
    };

    late final http.Response res;
    try {
      switch (method) {
        case 'POST':
          res = await _client
              .post(uri, headers: headers, body: jsonEncode(body ?? const {}))
              .timeout(const Duration(seconds: 12));
          break;
        case 'PUT':
          res = await _client
              .put(uri, headers: headers, body: jsonEncode(body ?? const {}))
              .timeout(const Duration(seconds: 12));
          break;
        case 'DELETE':
          res = await _client
              .delete(uri, headers: headers)
              .timeout(const Duration(seconds: 12));
          break;
        default:
          res = await _client
              .get(uri, headers: headers)
              .timeout(const Duration(seconds: 12));
      }
    } on TimeoutException {
      throw AzaApiException('Connection timed out. Please try again.');
    } on SocketException {
      throw AzaApiException(
        'Unable to connect. Check your internet connection.',
      );
    } on http.ClientException {
      throw AzaApiException('Network request could not be completed.');
    }

    Map<String, dynamic> decoded = <String, dynamic>{};
    if (res.body.isNotEmpty) {
      try {
        final raw = jsonDecode(res.body);
        if (raw is Map<String, dynamic>) {
          decoded = raw;
        }
      } on FormatException {
        throw AzaApiException('Unexpected response from server.');
      }
    }

    if (res.statusCode < 200 || res.statusCode >= 300) {
      final errObj = decoded['error'];
      final message = (errObj is String && errObj.trim().isNotEmpty)
          ? errObj.trim()
          : (errObj is Map && errObj['message'] is String)
              ? (errObj['message'] as String).trim()
              : (decoded['message'] is String &&
                      (decoded['message'] as String).trim().isNotEmpty)
                  ? (decoded['message'] as String).trim()
                  : 'Request failed (${res.statusCode})';
      throw AzaApiException(message, res.statusCode);
    }

    return decoded;
  }

  Future<bool> checkHealth([String baseUrl = defaultApiBaseUrl]) async {
    try {
      final res = await _request(baseUrl, '/health');
      final data = res['data'];
      return data is Map && data['status'] == 'ok';
    } catch (_) {
      return false;
    }
  }

  // ---- Real Consumer Marketplace Authentication & Account Sync ----

  static PaymentMethod _parsePaymentMethod(String raw) {
    final norm = raw.trim().toLowerCase();
    for (final m in PaymentMethod.values) {
      if (m.name.toLowerCase() == norm ||
          m.wireValue.toLowerCase() == norm ||
          m.label.toLowerCase() == norm) {
        return m;
      }
    }
    return PaymentMethod.mpesa;
  }

  static CustomerRemoteAccount _parseCustomerAuthResponse(
    String baseUrl,
    Map<String, dynamic> res, {
    String? existingToken,
    int? existingExpiresAt,
  }) {
    final data = (res['data'] as Map?)?.cast<String, dynamic>() ?? res;
    final token = (data['token'] ?? existingToken ?? '').toString().trim();
    final expiresAt =
        (data['expires_at'] as num?)?.toInt() ?? existingExpiresAt ?? 0;
    final cust =
        (data['customer'] as Map?)?.cast<String, dynamic>() ?? const {};

    final rawAddrs = (cust['addresses'] as List?) ?? const [];
    final addresses = rawAddrs
        .whereType<Map>()
        .map((m) => SavedAddress.fromJson(m.cast<String, dynamic>()))
        .where((a) => a.street.isNotEmpty || a.area.isNotEmpty)
        .toList();

    final favMap =
        (cust['favorites'] as Map?)?.cast<String, dynamic>() ?? const {};
    final favShops = ((favMap['shops'] as List?) ?? const [])
        .map((e) => e.toString().trim())
        .where((s) => s.isNotEmpty)
        .toList();
    final favProds = ((favMap['products'] as List?) ?? const [])
        .map((e) => e.toString().trim())
        .where((s) => s.isNotEmpty)
        .toList();

    final session = CustomerAccountSession(
      apiBaseUrl: baseUrl,
      token: token,
      customerId: (cust['id'] ?? '').toString(),
      name: (cust['name'] ?? 'Customer').toString(),
      phone: (cust['phone'] ?? '').toString(),
      expiresAt: expiresAt,
    );

    return CustomerRemoteAccount(
      session: session,
      defaultPaymentMethod: _parsePaymentMethod(
        (cust['default_payment_method'] ?? 'mpesa').toString(),
      ),
      addresses: addresses,
      favoriteShopIds: favShops,
      favoriteProductIds: favProds,
    );
  }

  Future<CustomerRemoteAccount> registerCustomer({
    required String name,
    required String phone,
    required String password,
    String baseUrl = defaultApiBaseUrl,
    PaymentMethod defaultPaymentMethod = PaymentMethod.mpesa,
    List<SavedAddress> addresses = const <SavedAddress>[],
    List<String> favoriteShopIds = const <String>[],
    List<String> favoriteProductIds = const <String>[],
  }) async {
    final res = await _request(
      baseUrl,
      '/marketplace/auth/register',
      method: 'POST',
      body: <String, dynamic>{
        'name': name.trim(),
        'phone': phone.trim(),
        'password': password,
        'default_payment_method': defaultPaymentMethod.name,
        'addresses': addresses.map((a) => a.toJson()).toList(),
        'favorites': <String, dynamic>{
          'shops': favoriteShopIds,
          'products': favoriteProductIds,
        },
      },
    );
    return _parseCustomerAuthResponse(baseUrl, res);
  }

  Future<CustomerRemoteAccount> loginCustomer({
    required String phone,
    required String password,
    String baseUrl = defaultApiBaseUrl,
  }) async {
    final res = await _request(
      baseUrl,
      '/marketplace/auth/login',
      method: 'POST',
      body: <String, dynamic>{
        'phone': phone.trim(),
        'password': password,
      },
    );
    return _parseCustomerAuthResponse(baseUrl, res);
  }

  Future<CustomerRemoteAccount> fetchCustomerMe(
    CustomerAccountSession session,
  ) async {
    final base = session.apiBaseUrl.isEmpty
        ? defaultApiBaseUrl
        : session.apiBaseUrl;
    final res = await _request(
      base,
      '/marketplace/auth/me',
      token: session.token,
    );
    return _parseCustomerAuthResponse(
      base,
      res,
      existingToken: session.token,
      existingExpiresAt: session.expiresAt,
    );
  }

  Future<CustomerRemoteAccount> updateCustomerProfileRemote(
    CustomerAccountSession session, {
    String? name,
    PaymentMethod? defaultPaymentMethod,
    List<SavedAddress>? addresses,
    List<String>? favoriteShopIds,
    List<String>? favoriteProductIds,
  }) async {
    final base = session.apiBaseUrl.isEmpty
        ? defaultApiBaseUrl
        : session.apiBaseUrl;
    final res = await _request(
      base,
      '/marketplace/customer/profile',
      method: 'PUT',
      token: session.token,
      body: <String, dynamic>{
        if (name != null) 'name': name.trim(),
        if (defaultPaymentMethod != null)
          'default_payment_method': defaultPaymentMethod.name,
        if (addresses != null)
          'addresses': addresses.map((a) => a.toJson()).toList(),
        if (favoriteShopIds != null || favoriteProductIds != null)
          'favorites': <String, dynamic>{
            'shops': favoriteShopIds ?? const <String>[],
            'products': favoriteProductIds ?? const <String>[],
          },
      },
    );
    return _parseCustomerAuthResponse(
      base,
      res,
      existingToken: session.token,
      existingExpiresAt: session.expiresAt,
    );
  }

  Future<void> logoutCustomer(CustomerAccountSession session) async {
    final base = session.apiBaseUrl.isEmpty
        ? defaultApiBaseUrl
        : session.apiBaseUrl;
    await _request(
      base,
      '/marketplace/auth/logout',
      method: 'POST',
      token: session.token,
    );
  }

  Future<void> changeCustomerPassword(
    CustomerAccountSession session, {
    required String currentPassword,
    required String newPassword,
  }) async {
    final base = session.apiBaseUrl.isEmpty
        ? defaultApiBaseUrl
        : session.apiBaseUrl;
    await _request(
      base,
      '/marketplace/customer/change-password',
      method: 'POST',
      token: session.token,
      body: <String, dynamic>{
        'current_password': currentPassword,
        'new_password': newPassword,
      },
    );
  }

  Future<void> sendCustomerResetOtp({
    required String phone,
    String baseUrl = defaultApiBaseUrl,
  }) async {
    await _request(
      baseUrl,
      '/marketplace/auth/otp/send',
      method: 'POST',
      body: <String, dynamic>{'phone': phone.trim()},
    );
  }

  Future<String> verifyCustomerResetOtp({
    required String phone,
    required String code,
    String baseUrl = defaultApiBaseUrl,
  }) async {
    final res = await _request(
      baseUrl,
      '/marketplace/auth/otp/verify',
      method: 'POST',
      body: <String, dynamic>{
        'phone': phone.trim(),
        'code': code.trim(),
      },
    );
    final data = (res['data'] as Map?)?.cast<String, dynamic>() ?? res;
    return (data['reset_token'] ?? '').toString();
  }

  Future<void> resetCustomerPassword({
    required String phone,
    required String resetToken,
    required String newPassword,
    String baseUrl = defaultApiBaseUrl,
  }) async {
    await _request(
      baseUrl,
      '/marketplace/auth/reset-password',
      method: 'POST',
      body: <String, dynamic>{
        'phone': phone.trim(),
        'reset_token': resetToken,
        'new_password': newPassword,
      },
    );
  }

  Future<List<MarketplaceOrder>> fetchCustomerOrders(
    CustomerAccountSession session,
  ) async {
    final base = session.apiBaseUrl.isEmpty
        ? defaultApiBaseUrl
        : session.apiBaseUrl;
    final res = await _request(
      base,
      '/marketplace/customer/orders',
      token: session.token,
    );
    final data = (res['data'] as Map?)?.cast<String, dynamic>() ?? const {};
    final rawOrders = (data['orders'] as List?) ?? const [];

    OrderStage parseStage(String raw) {
      return switch (raw.trim().toLowerCase()) {
        'confirmed' => OrderStage.confirmed,
        'paid' => OrderStage.paid,
        'fulfilling' => OrderStage.fulfilling,
        'completed' => OrderStage.completed,
        _ => OrderStage.placed,
      };
    }

    final out = <MarketplaceOrder>[];
    for (final raw in rawOrders.whereType<Map>()) {
      final m = raw.cast<String, dynamic>();
      final id = (m['id'] ?? '').toString().trim();
      if (id.isEmpty) continue;
      final shopId = (m['store_id'] ?? '').toString();
      final shopName = (m['store_name'] ?? 'Aza POS Shop').toString();
      final rawItems = (m['items'] as List?) ?? const [];
      final items = rawItems.whereType<Map>().map((im) {
        final item = im.cast<String, dynamic>();
        final code = (item['code'] ?? 'ITEM').toString();
        final name = (item['name'] ?? code).toString();
        return CartItem(
          listingId: 'mkt-list-$shopId-$code',
          productId: 'mkt-$shopId-$code',
          shopId: shopId,
          itemCode: code,
          name: name,
          brand: shopName,
          sizeLabel: (item['size'] ?? 'Standard').toString(),
          unit: (item['unit'] ?? 'Pcs').toString(),
          emoji: '🛒',
          priceTzs: (item['price_tzs'] as num?)?.toInt() ?? 0,
          quantity: (item['qty'] as num?)?.toInt() ?? 1,
        );
      }).toList();

      final fulStr = (m['fulfilment'] ?? 'delivery').toString().toLowerCase();
      final deliveryAddr = (m['delivery_address'] ?? '').toString().trim();
      out.add(
        MarketplaceOrder(
          id: id,
          shopId: shopId,
          shopName: shopName,
          createdAt: DateTime.tryParse((m['created_at'] ?? '').toString()) ??
              DateTime.now(),
          stage: parseStage((m['status'] ?? 'placed').toString()),
          fulfilment: fulStr == 'pickup'
              ? FulfilmentType.pickup
              : FulfilmentType.delivery,
          paymentMethod: _parsePaymentMethod(
            (m['payment_method'] ?? 'mpesa').toString(),
          ),
          deliveryAddress: deliveryAddr.isEmpty ? null : deliveryAddr,
          customerPhone: (m['customer_phone'] ?? session.phone).toString(),
          items: items,
          subtotalTzs: (m['subtotal_tzs'] as num?)?.toInt() ?? 0,
          deliveryFeeTzs: (m['delivery_fee_tzs'] as num?)?.toInt() ?? 0,
          platformFeeTzs: 0,
          totalTzs: (m['total_tzs'] as num?)?.toInt() ?? 0,
          syncedToAzaPos: true,
        ),
      );
    }
    return out;
  }

  // ---- Merchant Store Snapshot & Public Marketplace Catalog ----

  Future<AzaPosSession> login(
    String baseUrl,
    String phone,
    String password,
  ) async {
    final res = await _request(
      baseUrl,
      '/auth/login',
      method: 'POST',
      body: <String, dynamic>{'phone': phone, 'password': password},
    );
    final data = (res['data'] as Map?)?.cast<String, dynamic>() ?? res;
    final token = (data['token'] ?? '').toString();
    final user = (data['user'] as Map?)?.cast<String, dynamic>() ?? const {};
    final storeId = (user['store_id'] ?? 'store-default').toString();

    var branches = <AzaStoreBranch>[
      AzaStoreBranch(id: storeId, name: 'Main Aza POS Store', isPrimary: true),
    ];

    try {
      final storesRes = await _request(baseUrl, '/stores', token: token);
      final storesData = storesRes['data'];
      final rawItems = storesData is Map ? storesData['items'] : storesData;
      if (rawItems is List && rawItems.isNotEmpty) {
        branches = rawItems
            .whereType<Map>()
            .map(
              (m) => AzaStoreBranch(
                id: (m['id'] ?? '').toString(),
                name: (m['name'] ?? 'Store Branch').toString(),
                address: (m['address'] ?? '').toString(),
                isPrimary: m['is_primary'] == true,
              ),
            )
            .where((b) => b.id.isNotEmpty)
            .toList();
      }
    } catch (_) {}

    return AzaPosSession(
      apiBaseUrl: baseUrl,
      token: token,
      userId: (user['id'] ?? '').toString(),
      userName: (user['name'] ?? 'Merchant').toString(),
      userRole: (user['role'] ?? 'owner').toString(),
      stores: branches,
      activeStoreId: storeId,
    );
  }

  Future<LiveStoreSnapshot> fetchStoreSnapshot(AzaPosSession session) async {
    final productsRes = await _request(
      session.apiBaseUrl,
      '/products',
      token: session.token,
      storeId: session.activeStoreId,
    );

    Map<String, dynamic> profile = const <String, dynamic>{};
    try {
      final profileRes = await _request(
        session.apiBaseUrl,
        '/profile',
        token: session.token,
        storeId: session.activeStoreId,
      );
      final pData = profileRes['data'];
      final pItems = pData is Map ? pData['items'] : null;
      if (pItems is List && pItems.isNotEmpty && pItems.first is Map) {
        profile = (pItems.first as Map).cast<String, dynamic>();
      }
    } catch (_) {}

    final activeBranch = session.stores
        .where((s) => s.id == session.activeStoreId)
        .cast<AzaStoreBranch?>()
        .firstOrNull;
    final storeName =
        (profile['store_name']?.toString().trim().isNotEmpty ?? false)
            ? profile['store_name'].toString().trim()
            : (activeBranch?.name ?? 'Live Aza POS Store');
    final address =
        (profile['physical_address']?.toString().trim().isNotEmpty ?? false)
            ? profile['physical_address'].toString().trim()
            : 'Synced live from Aza POS backend';
    final category =
        (profile['business_category']?.toString().trim().isNotEmpty ?? false)
            ? profile['business_category'].toString().trim()
            : 'General Retail';

    final shopId = 'live-${session.activeStoreId}';
    final shop = MarketplaceShop(
      id: shopId,
      name: storeName,
      area: address,
      address: address,
      category: category,
      distanceKm: 0.8,
      etaMinutes: '20-35 min',
      rating: 4.9,
      reviewCount: 42,
      isOpen: true,
      openHours:
          profile['open_24_hours'] == 1 ? 'Open 24 Hours' : '08:00 - 21:30',
      deliveryFeeTzs: 2500,
      freeDeliveryOverTzs: 50000,
      supportsDelivery: true,
      supportsPickup: true,
      lastSyncedMinutesAgo: 0,
      accentColorValue: 0xFF047857,
      isLivePos: true,
      phone: profile['contact_number']?.toString(),
      imageUrl: _cleanImageUrl(
        profile['cover_url'] ?? profile['logo_url'] ?? profile['image_url'],
      ),
    );

    final pData = productsRes['data'];
    final rawItems =
        (pData is Map ? pData['items'] : null) as List? ?? const [];
    final today = DateTime.now();
    final products = <CanonicalProduct>[];
    final listings = <ShopListing>[];

    for (final raw in rawItems.whereType<Map>()) {
      final payload =
          (raw['payload'] as Map?)?.cast<String, dynamic>() ?? const {};
      final code = (raw['code'] ?? payload['code'] ?? '').toString();
      if (code.isEmpty) continue;
      final name = (payload['name'] ?? code).toString();
      final sizeLabel = (payload['size'] ?? 'Standard').toString();
      final unit = (payload['unit'] ?? 'Pcs').toString();
      final cat = (payload['category'] ?? 'General').toString();
      final priceCents = (raw['price_cents'] as num?)?.toInt() ?? 0;
      final priceTzs = (priceCents / 100).round();
      final stockCount = (raw['stock_count'] as num?)?.toDouble() ?? 0;
      final productId = 'live-prod-$code';

      products.add(
        CanonicalProduct(
          id: productId,
          skuKey: '${name.toLowerCase()}-${sizeLabel.toLowerCase()}',
          name: name,
          brand: storeName,
          sizeLabel: sizeLabel,
          unit: unit,
          category: cat,
          barcode: code,
          description: 'Live catalog item synced from $storeName via Aza POS.',
          emoji: '🛒',
          imageUrl: _cleanImageUrl(
            payload['image_url'] ??
                payload['imageUrl'] ??
                payload['photo_url'] ??
                raw['image_url'],
          ),
          priceHistory: <PriceObservation>[
            PriceObservation(
              date: DateTime(today.year, today.month, today.day),
              shopId: shopId,
              shopName: storeName,
              priceTzs: priceTzs,
            ),
          ],
        ),
      );

      listings.add(
        ShopListing(
          id: 'live-list-$shopId-$code',
          productId: productId,
          shopId: shopId,
          itemCode: code,
          priceTzs: priceTzs,
          stockCount: stockCount,
          updatedMinutesAgo: 0,
          isLivePos: true,
        ),
      );
    }

    return LiveStoreSnapshot(
      shop: shop,
      products: products,
      listings: listings,
    );
  }

  Future<void> submitCheckout(
    AzaPosSession session,
    String orderId,
    List<CartItem> items,
    PaymentMethod paymentMethod,
  ) async {
    final totalTzs = items.fold<int>(0, (sum, i) => sum + i.lineTotalTzs);
    await _request(
      session.apiBaseUrl,
      '/checkout',
      method: 'POST',
      token: session.token,
      storeId: session.activeStoreId,
      body: <String, dynamic>{
        'id': orderId,
        'date_time': DateTime.now().toIso8601String(),
        'payment_method': paymentMethod.wireValue,
        'cash_tendered': paymentMethod == PaymentMethod.cash ? totalTzs : 0,
        'discount_amount': 0,
        'tax_exempt': true,
        'total': totalTzs,
        'lines': items
            .map(
              (item) => <String, dynamic>{
                'item_code': item.itemCode,
                'item_name': item.name,
                'item_size': item.sizeLabel,
                'item_unit': item.unit,
                'quantity': item.quantity,
                'unit_price_value': item.priceTzs,
                'discount_percent': 0,
              },
            )
            .toList(),
      },
    );
  }

  /// Fetches live participating Aza POS stores, availability, and online-listed
  /// products from the shared Aza POS backend (`GET /marketplace/catalog`).
  Future<PublicMarketplaceCatalog> fetchPublicCatalog([
    String baseUrl = defaultApiBaseUrl,
  ]) async {
    final res = await _request(baseUrl, '/marketplace/catalog');
    final data = (res['data'] as Map?)?.cast<String, dynamic>() ?? const {};
    final rawShops = (data['shops'] as List?) ?? const [];
    final rawListings = (data['listings'] as List?) ?? const [];

    final shops = <MarketplaceShop>[];
    final shopNameById = <String, String>{};
    for (final raw in rawShops.whereType<Map>()) {
      final m = raw.cast<String, dynamic>();
      final id = (m['id'] ?? '').toString().trim();
      if (id.isEmpty) continue;
      final name = (m['name'] ?? 'Aza POS Shop').toString().trim();
      final area =
          (m['area'] ?? m['address'] ?? 'Dar es Salaam').toString().trim();
      final address = (m['address'] ?? area).toString().trim();
      shopNameById[id] = name;
      shops.add(
        MarketplaceShop(
          id: id,
          name: name,
          area: area,
          address: address,
          category: (m['category'] ?? 'Retail & Mini-Mart').toString(),
          distanceKm: 1.2,
          etaMinutes: (m['eta_minutes'] ?? '20-35 min').toString(),
          rating: (m['rating'] as num?)?.toDouble() ?? 4.8,
          reviewCount: (m['review_count'] as num?)?.toInt() ?? 0,
          isOpen: m['is_open'] != false,
          openHours: (m['open_hours'] ?? '08:00 - 21:00').toString(),
          deliveryFeeTzs: (m['delivery_fee_tzs'] as num?)?.toInt() ?? 2500,
          freeDeliveryOverTzs: (m['free_delivery_over_tzs'] as num?)?.toInt(),
          supportsDelivery: m['supports_delivery'] != false,
          supportsPickup: m['supports_pickup'] != false,
          lastSyncedMinutesAgo: 0,
          accentColorValue: 0xFF0A8754,
          isLivePos: true,
          phone: (m['phone'] ?? '').toString().trim().isEmpty
              ? null
              : (m['phone'] ?? '').toString().trim(),
          imageUrl: _cleanImageUrl(
            m['cover_url'] ?? m['image_url'] ?? m['logo_url'],
          ),
          latitude: (m['latitude'] as num?)?.toDouble() ?? -6.7685,
          longitude: (m['longitude'] as num?)?.toDouble() ?? 39.2570,
        ),
      );
    }

    final today = DateTime.now();
    final productsById = <String, CanonicalProduct>{};
    final listings = <ShopListing>[];
    for (final raw in rawListings.whereType<Map>()) {
      final m = raw.cast<String, dynamic>();
      final storeId = (m['store_id'] ?? '').toString().trim();
      final code = (m['code'] ?? '').toString().trim();
      if (storeId.isEmpty || code.isEmpty) continue;
      final name = (m['name'] ?? code).toString().trim();
      final sizeLabel = (m['size'] ?? 'Standard').toString().trim();
      final unit = (m['unit'] ?? 'Pcs').toString().trim();
      final cat = (m['category'] ?? 'General').toString().trim();
      final priceTzs = (m['price_tzs'] as num?)?.toInt() ?? 0;
      final stockCount = (m['stock_count'] as num?)?.toDouble() ?? 0;
      final shopName = shopNameById[storeId] ?? 'Aza POS Shop';
      final prodId = 'mkt-$storeId-$code';

      productsById.putIfAbsent(
        prodId,
        () => CanonicalProduct(
          id: prodId,
          skuKey: '${name.toLowerCase()}-${sizeLabel.toLowerCase()}',
          name: name,
          brand: shopName,
          sizeLabel: sizeLabel,
          unit: unit,
          category: cat,
          barcode: code,
          description: 'Live item from $shopName via Aza POS.',
          emoji: '🛒',
          imageUrl: _cleanImageUrl(
            m['image_url'] ?? m['imageUrl'] ?? m['photo_url'],
          ),
          priceHistory: <PriceObservation>[
            PriceObservation(
              date: DateTime(today.year, today.month, today.day),
              shopId: storeId,
              shopName: shopName,
              priceTzs: priceTzs,
            ),
          ],
        ),
      );

      listings.add(
        ShopListing(
          id: 'mkt-list-$storeId-$code',
          productId: prodId,
          shopId: storeId,
          itemCode: code,
          priceTzs: priceTzs,
          stockCount: stockCount,
          updatedMinutesAgo: 0,
          isLivePos: true,
        ),
      );
    }

    return PublicMarketplaceCatalog(
      shops: shops,
      products: productsById.values.toList(),
      listings: listings,
    );
  }

  /// Consumer Marketplace API calls (authenticated with customer token when signed in).
  Future<void> submitMarketplaceOrder({
    required MarketplaceOrder order,
    required String customerName,
    String? customerToken,
    String baseUrl = defaultApiBaseUrl,
  }) async {
    await _request(
      baseUrl,
      '/marketplace/orders',
      method: 'POST',
      token: customerToken,
      body: <String, dynamic>{
        'id': order.id,
        'store_id': order.shopId,
        'customer_phone': order.customerPhone,
        'customer_name': customerName,
        'fulfilment': order.fulfilment.name,
        'payment_method': order.paymentMethod.label,
        'delivery_address': order.deliveryAddress ?? '',
        'subtotal_tzs': order.subtotalTzs,
        'delivery_fee_tzs': order.deliveryFeeTzs,
        'total_tzs': order.totalTzs,
        'items': order.items
            .map(
              (i) => <String, dynamic>{
                'code': i.itemCode,
                'name': i.name,
                'size': i.sizeLabel,
                'unit': i.unit,
                'qty': i.quantity,
                'price_tzs': i.priceTzs,
              },
            )
            .toList(),
      },
    );
  }

  Future<void> submitReview({
    required ShopReview review,
    String? customerToken,
    String baseUrl = defaultApiBaseUrl,
  }) async {
    await _request(
      baseUrl,
      '/marketplace/reviews',
      method: 'POST',
      token: customerToken,
      body: <String, dynamic>{
        'store_id': review.shopId,
        'order_id': review.orderId ?? '',
        'customer_name': review.customerName,
        'rating': review.rating,
        'comment': review.comment,
      },
    );
  }

  Future<void> createPriceAlert({
    required String phone,
    required PriceAlert alert,
    String? customerToken,
    String baseUrl = defaultApiBaseUrl,
  }) async {
    await _request(
      baseUrl,
      '/marketplace/alerts',
      method: 'POST',
      token: customerToken,
      body: <String, dynamic>{
        'customer_phone': phone,
        'product_code': alert.productId,
        'product_name': alert.productName,
        'target_price_tzs': alert.targetPriceTzs,
      },
    );
  }
}
