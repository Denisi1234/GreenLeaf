import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:latlong2/latlong.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/marketplace_seed.dart';
import '../models/marketplace_models.dart';
import '../services/aza_pos_api_client.dart';
import '../services/mapbox_service.dart';
import '../theme/marketplace_theme.dart';

class BasketComparisonResult {
  const BasketComparisonResult({
    required this.shopOptions,
    required this.splitBestTotalTzs,
  });

  final List<BasketShopOption> shopOptions;
  final int splitBestTotalTzs;
}

class MarketplaceState extends ChangeNotifier {
  MarketplaceState({
    AzaPosApiClient? apiClient,
    bool initialWelcomeComplete = true,
  })  : _apiClient = apiClient ?? AzaPosApiClient(),
        _hasCompletedWelcome = initialWelcomeComplete;

  final AzaPosApiClient _apiClient;

  bool? _hydrated = false;
  bool? _hasCompletedWelcome;
  LanguageCode _language = LanguageCode.en;
  String _selectedArea = darEsSalaamAreas.first;
  String _searchQuery = '';
  String _selectedCategory = 'All';
  bool? _backendHealthy;
  AzaPosSession? _session;
  CustomerAccountSession? _customerSession;
  LiveStoreSnapshot? _liveSnapshot;
  PublicMarketplaceCatalog? _publicCatalog;

  final List<SavedAddress> _savedAddresses = <SavedAddress>[
    const SavedAddress(
      id: 'addr-home',
      label: 'Home',
      area: 'Mikocheni, Dar es Salaam',
      street: 'House 18, Mwai Kibaki Rd',
      instructions: 'Blue gate near Palm Village',
      latitude: -6.7748,
      longitude: 39.2485,
    ),
    const SavedAddress(
      id: 'addr-work',
      label: 'Office',
      area: 'Kinondoni, Dar es Salaam',
      street: 'Plot 7, Kawawa Rd',
      instructions: 'Call on arrival at reception',
      latitude: -6.7845,
      longitude: 39.2610,
    ),
  ];
  String _selectedAddressId = 'addr-home';

  String _customerName = 'Amina Hassan';
  String _customerPhone = '+255 712 000 111';
  PaymentMethod _defaultPaymentMethod = PaymentMethod.mpesa;

  final List<CartItem> _cart = <CartItem>[];
  final List<MarketplaceOrder> _orders = <MarketplaceOrder>[];
  final Set<String> _favoriteShopIds = <String>{'shop-mwenge-mart'};
  final Set<String> _favoriteProductIds = <String>{'prod-korie-1l'};
  final Map<String, PriceAlert> _priceAlerts = <String, PriceAlert>{};
  final List<ShopReview> _reviews = <ShopReview>[];

  bool get hydrated => _hydrated ?? false;
  bool get hasCompletedWelcome => _hasCompletedWelcome ?? true;
  LanguageCode get language => _language;
  CustomerAccountSession? get customerSession => _customerSession;
  bool get isSignedIn =>
      _customerSession != null && _customerSession!.token.isNotEmpty;
  String get customerName =>
      _customerSession?.name ?? _session?.userName ?? _customerName;
  String get customerPhone =>
      (_customerSession != null && _customerSession!.phone.isNotEmpty)
          ? _formatDisplayPhone(_customerSession!.phone)
          : _customerPhone;
  PaymentMethod get defaultPaymentMethod => _defaultPaymentMethod;

  static String _formatDisplayPhone(String raw) {
    final digits = raw.replaceAll(RegExp(r'\D'), '');
    if (digits.length == 12 && digits.startsWith('255')) {
      return '+255 ${digits.substring(3, 6)} ${digits.substring(6, 9)} ${digits.substring(9)}';
    }
    return raw;
  }
  int get savedCount => _favoriteShopIds.length + _favoriteProductIds.length;
  List<MarketplaceShop> get favoriteShops =>
      allShops.where((s) => _favoriteShopIds.contains(s.id)).toList();
  List<CanonicalProduct> get favoriteProducts =>
      allProducts.where((p) => _favoriteProductIds.contains(p.id)).toList();

  /// Safely hydrates persisted customer preferences without ever throwing.
  Future<void> hydrate() async {
    if (_hydrated == true) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      _hasCompletedWelcome = prefs.getBool('aza_welcome_done') ?? false;
      final savedArea = prefs.getString('aza_selected_area');
      final savedLat = prefs.getDouble('aza_user_lat');
      final savedLng = prefs.getDouble('aza_user_lng');
      final savedStreet = prefs.getString('aza_user_street');
      if (savedArea != null && savedArea.trim().isNotEmpty) {
        _selectedArea = savedArea.trim();
        if (savedLat != null && savedLng != null) {
          setLiveGpsLocation(
            latitude: savedLat,
            longitude: savedLng,
            area: _selectedArea,
            street: (savedStreet != null && savedStreet.trim().isNotEmpty)
                ? savedStreet.trim()
                : _selectedArea,
            persist: false,
          );
        }
      }
      final savedLang = prefs.getString('aza_lang');
      if (savedLang == 'sw') _language = LanguageCode.sw;
      final savedName = prefs.getString('aza_customer_name');
      if (savedName != null && savedName.trim().isNotEmpty) {
        _customerName = savedName.trim();
      }
      final savedPhone = prefs.getString('aza_customer_phone');
      if (savedPhone != null && savedPhone.trim().isNotEmpty) {
        _customerPhone = savedPhone.trim();
      }
      final savedPay = prefs.getString('aza_payment_method');
      if (savedPay != null) {
        for (final m in PaymentMethod.values) {
          if (m.name == savedPay) {
            _defaultPaymentMethod = m;
            break;
          }
        }
      }
      final favShops = prefs.getStringList('aza_fav_shops');
      if (favShops != null) {
        _favoriteShopIds
          ..clear()
          ..addAll(favShops);
      }
      final favProds = prefs.getStringList('aza_fav_products');
      if (favProds != null) {
        _favoriteProductIds
          ..clear()
          ..addAll(favProds);
      }
      final rawAlerts = prefs.getString('aza_price_alerts');
      if (rawAlerts != null && rawAlerts.isNotEmpty) {
        final list = jsonDecode(rawAlerts) as List<dynamic>;
        _priceAlerts.clear();
        for (final item in list.whereType<Map<String, dynamic>>()) {
          final alert = PriceAlert.fromJson(item);
          if (alert.productId.isNotEmpty) {
            _priceAlerts[alert.productId] = alert;
          }
        }
      }
      final rawReviews = prefs.getString('aza_shop_reviews');
      if (rawReviews != null && rawReviews.isNotEmpty) {
        final list = jsonDecode(rawReviews) as List<dynamic>;
        _reviews
          ..clear()
          ..addAll(
            list.whereType<Map<String, dynamic>>().map(ShopReview.fromJson),
          );
      }
      final rawAddrs = prefs.getString('aza_saved_addresses');
      if (rawAddrs != null && rawAddrs.isNotEmpty) {
        final list = jsonDecode(rawAddrs) as List<dynamic>;
        final parsed = list
            .whereType<Map<String, dynamic>>()
            .map(SavedAddress.fromJson)
            .where((a) => a.street.isNotEmpty || a.area.isNotEmpty)
            .toList();
        if (parsed.isNotEmpty) {
          _savedAddresses
            ..clear()
            ..addAll(parsed);
          if (!_savedAddresses.any((a) => a.id == _selectedAddressId)) {
            _selectedAddressId = _savedAddresses.first.id;
          }
        }
      }
      final rawCustSession = prefs.getString('aza_customer_session');
      if (rawCustSession != null && rawCustSession.isNotEmpty) {
        final decoded = jsonDecode(rawCustSession);
        if (decoded is Map<String, dynamic>) {
          final restored = CustomerAccountSession.fromJson(decoded);
          if (restored.token.isNotEmpty) {
            _customerSession = restored;
            _customerName = restored.name;
            _customerPhone = _formatDisplayPhone(restored.phone);
          }
        }
      }
    } catch (_) {
      // Fall back cleanly to defaults if storage is unavailable (e.g. unit tests)
    } finally {
      _hydrated = true;
      notifyListeners();
    }
    if (isSignedIn) {
      _refreshSignedInCustomer();
    }
  }

  Future<void> _persistPrefs() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('aza_welcome_done', hasCompletedWelcome);
      await prefs.setString('aza_selected_area', _selectedArea);
      await prefs.setDouble('aza_user_lat', activeAddress.latitude);
      await prefs.setDouble('aza_user_lng', activeAddress.longitude);
      await prefs.setString('aza_user_street', activeAddress.street);
      await prefs.setString('aza_lang', _language.name);
      await prefs.setString('aza_customer_name', _customerName);
      await prefs.setString('aza_customer_phone', _customerPhone);
      await prefs.setString('aza_payment_method', _defaultPaymentMethod.name);
      await prefs.setStringList('aza_fav_shops', _favoriteShopIds.toList());
      await prefs.setStringList(
        'aza_fav_products',
        _favoriteProductIds.toList(),
      );
      await prefs.setString(
        'aza_price_alerts',
        jsonEncode(_priceAlerts.values.map((a) => a.toJson()).toList()),
      );
      await prefs.setString(
        'aza_shop_reviews',
        jsonEncode(_reviews.map((r) => r.toJson()).toList()),
      );
      await prefs.setString(
        'aza_saved_addresses',
        jsonEncode(_savedAddresses.map((a) => a.toJson()).toList()),
      );
      if (_customerSession != null) {
        await prefs.setString(
          'aza_customer_session',
          jsonEncode(_customerSession!.toJson()),
        );
      } else {
        await prefs.remove('aza_customer_session');
      }
    } catch (_) {
      // Never crash UI on storage write error
    }
  }

  void completeWelcome() {
    _hasCompletedWelcome = true;
    notifyListeners();
    _persistPrefs();
  }

  /// Calm pull-to-refresh hook: syncs live participating shops & prices from the
  /// shared Aza POS backend (`GET /marketplace/catalog`) and active session.
  Future<void> refreshCatalog() async {
    if (_session != null) {
      try {
        _liveSnapshot = await _apiClient.fetchStoreSnapshot(_session!);
        _backendHealthy = true;
      } catch (_) {}
    }
    if (isSignedIn) {
      await _refreshSignedInCustomer();
    }
    try {
      final catalog = await _apiClient.fetchPublicCatalog(
        _customerSession?.apiBaseUrl ??
            _session?.apiBaseUrl ??
            AzaPosApiClient.defaultApiBaseUrl,
      );
      if (catalog.shops.isNotEmpty) {
        _publicCatalog = catalog;
      }
      _backendHealthy = true;
    } catch (_) {
      // Keep local seed & last synced snapshot smoothly when offline
    }
    notifyListeners();
  }

  void updateCustomerProfile({required String name, required String phone}) {
    if (name.trim().isNotEmpty) {
      _customerName = name.trim();
      if (_customerSession != null) {
        _customerSession = _customerSession!.copyWith(name: _customerName);
      }
    }
    if (phone.trim().isNotEmpty) _customerPhone = phone.trim();
    notifyListeners();
    _persistPrefs();
    _syncCustomerProfileToCloud();
  }

  void setDefaultPaymentMethod(PaymentMethod method) {
    _defaultPaymentMethod = method;
    notifyListeners();
    _persistPrefs();
    _syncCustomerProfileToCloud();
  }

  void reorder(MarketplaceOrder order) {
    for (final item in order.items) {
      final prod = productById(item.productId);
      final listing = allListings
          .where((l) => l.id == item.listingId && l.stockCount > 0)
          .firstOrNull;
      if (prod != null && listing != null) {
        addToCart(listing, prod, quantity: item.quantity);
      }
    }
  }

  bool isShopFavorite(String shopId) => _favoriteShopIds.contains(shopId);
  bool isProductFavorite(String productId) => _favoriteProductIds.contains(productId);

  void toggleShopFavorite(String shopId) {
    if (!_favoriteShopIds.remove(shopId)) {
      _favoriteShopIds.add(shopId);
    }
    notifyListeners();
    _persistPrefs();
    _syncCustomerProfileToCloud();
  }

  void toggleProductFavorite(String productId) {
    if (!_favoriteProductIds.remove(productId)) {
      _favoriteProductIds.add(productId);
    }
    notifyListeners();
    _persistPrefs();
    _syncCustomerProfileToCloud();
  }
  bool get isSwahili => _language == LanguageCode.sw;
  String get selectedArea => _selectedArea;
  String get searchQuery => _searchQuery;
  String get selectedCategory => _selectedCategory;
  bool? get backendHealthy => _backendHealthy;
  AzaPosSession? get session => _session;
  List<SavedAddress> get savedAddresses => List.unmodifiable(_savedAddresses);
  SavedAddress get activeAddress => _savedAddresses.firstWhere(
        (a) => a.id == _selectedAddressId,
        orElse: () => _savedAddresses.first,
      );
  List<CartItem> get cart => List.unmodifiable(_cart);
  List<MarketplaceOrder> get orders => List.unmodifiable(_orders);

  int get cartCount => _cart.fold<int>(0, (sum, i) => sum + i.quantity);
  int get cartSubtotalTzs => _cart.fold<int>(0, (sum, i) => sum + i.lineTotalTzs);

  MarketplaceShop? get primaryCartShop =>
      _cart.isEmpty ? null : shopById(_cart.first.shopId);

  int qtyInCartForListing(String listingId) {
    for (final item in _cart) {
      if (item.listingId == listingId) return item.quantity;
    }
    return 0;
  }

  List<MarketplaceShop> get allShops {
    final seen = <String>{};
    final out = <MarketplaceShop>[];
    void addUnique(MarketplaceShop s) {
      if (seen.add(s.id)) out.add(s);
    }

    if (_liveSnapshot != null) addUnique(_liveSnapshot!.shop);
    if (_publicCatalog != null) {
      for (final s in _publicCatalog!.shops) {
        addUnique(s);
      }
    }
    for (final s in seedShops) {
      addUnique(s);
    }
    return out;
  }

  List<MarketplaceShop> get shops {
    final list = [...allShops];
    final q = _searchQuery.trim().toLowerCase();
    final filtered = q.isEmpty
        ? list
        : list
            .where((s) =>
                s.name.toLowerCase().contains(q) ||
                s.area.toLowerCase().contains(q) ||
                s.category.toLowerCase().contains(q))
            .toList();
    final userPt = LatLng(activeAddress.latitude, activeAddress.longitude);
    filtered.sort((a, b) {
      if (a.isLivePos != b.isLivePos) return a.isLivePos ? -1 : 1;
      final distA = MapboxService.haversineKm(
        userPt,
        LatLng(a.latitude, a.longitude),
      );
      final distB = MapboxService.haversineKm(
        userPt,
        LatLng(b.latitude, b.longitude),
      );
      return distA.compareTo(distB);
    });
    return filtered;
  }

  List<CanonicalProduct> get allProducts => <CanonicalProduct>[
        if (_liveSnapshot != null) ..._liveSnapshot!.products,
        if (_publicCatalog != null) ..._publicCatalog!.products,
        ...seedProducts,
      ];

  List<ShopListing> get allListings => <ShopListing>[
        if (_liveSnapshot != null) ..._liveSnapshot!.listings,
        if (_publicCatalog != null) ..._publicCatalog!.listings,
        ...seedListings,
      ];

  List<String> get categories {
    final cats = <String>{'All'};
    for (final p in allProducts) {
      cats.add(p.category);
    }
    return cats.toList();
  }

  List<CanonicalProduct> get filteredProducts {
    final q = _searchQuery.trim().toLowerCase();
    return allProducts.where((p) {
      if (_selectedCategory != 'All' && p.category != _selectedCategory) {
        return false;
      }
      if (q.isEmpty) return true;
      return p.name.toLowerCase().contains(q) ||
          p.brand.toLowerCase().contains(q) ||
          p.sizeLabel.toLowerCase().contains(q) ||
          p.category.toLowerCase().contains(q);
    }).toList();
  }

  List<ShopListing> listingsForProduct(String productId) {
    final list = allListings.where((l) => l.productId == productId).toList()
      ..sort((a, b) => a.priceTzs.compareTo(b.priceTzs));
    return list;
  }

  List<ShopListing> listingsForShop(String shopId) {
    return allListings.where((l) => l.shopId == shopId).toList();
  }

  MarketplaceShop? shopById(String shopId) {
    for (final s in allShops) {
      if (s.id == shopId) return s;
    }
    return null;
  }

  CanonicalProduct? productById(String productId) {
    for (final p in allProducts) {
      if (p.id == productId) return p;
    }
    return null;
  }

  ShopListing? lowestInStockListing(String productId) {
    final inStock =
        listingsForProduct(productId).where((l) => l.stockCount > 0).toList();
    return inStock.isEmpty ? null : inStock.first;
  }

  int priceSpreadForProduct(String productId) {
    final inStock =
        listingsForProduct(productId).where((l) => l.stockCount > 0).toList();
    if (inStock.length < 2) return 0;
    return inStock.last.priceTzs - inStock.first.priceTzs;
  }

  /// Wolt-style micro-upsell suggestions inside Cart from the primary cart shop.
  List<(ShopListing, CanonicalProduct)> cartUpsellSuggestions() {
    if (_cart.isEmpty) return const [];
    final shopId = _cart.first.shopId;
    final inCartProductIds = _cart.map((e) => e.productId).toSet();
    final results = <(ShopListing, CanonicalProduct)>[];
    for (final listing in allListings) {
      if (listing.shopId != shopId || listing.stockCount <= 0) continue;
      if (inCartProductIds.contains(listing.productId)) continue;
      final prod = productById(listing.productId);
      if (prod != null) results.add((listing, prod));
      if (results.length >= 4) break;
    }
    return results;
  }

  void toggleLanguage() {
    _language = _language == LanguageCode.en ? LanguageCode.sw : LanguageCode.en;
    notifyListeners();
    _persistPrefs();
  }

  void setArea(String area) {
    _selectedArea = area;
    notifyListeners();
    _persistPrefs();
  }

  void selectAddress(SavedAddress address) {
    _selectedAddressId = address.id;
    _selectedArea = address.area;
    notifyListeners();
    _persistPrefs();
  }

  void addAddress({
    required String label,
    required String area,
    required String street,
    String instructions = '',
    double? latitude,
    double? longitude,
  }) {
    final id = 'addr-${DateTime.now().millisecondsSinceEpoch}';
    final addr = SavedAddress(
      id: id,
      label: label,
      area: area,
      street: street,
      instructions: instructions,
      latitude: latitude ?? activeAddress.latitude,
      longitude: longitude ?? activeAddress.longitude,
    );
    _savedAddresses.add(addr);
    _selectedAddressId = id;
    _selectedArea = area;
    notifyListeners();
    _persistPrefs();
    _syncCustomerProfileToCloud();
  }

  void setSearchQuery(String query) {
    _searchQuery = query;
    notifyListeners();
  }

  void setCategory(String category) {
    _selectedCategory = category;
    notifyListeners();
  }

  void addToCart(
    ShopListing listing,
    CanonicalProduct product, {
    int quantity = 1,
    SubstitutionPreference substitution = SubstitutionPreference.bestMatch,
    String note = '',
  }) {
    final idx = _cart.indexWhere((i) => i.listingId == listing.id);
    if (idx >= 0) {
      _cart[idx] = _cart[idx].copyWith(
        quantity: _cart[idx].quantity + quantity,
        substitution: substitution,
        note: note.isNotEmpty ? note : _cart[idx].note,
      );
    } else {
      _cart.add(CartItem(
        listingId: listing.id,
        productId: product.id,
        shopId: listing.shopId,
        itemCode: listing.itemCode,
        name: product.name,
        brand: product.brand,
        sizeLabel: product.sizeLabel,
        unit: product.unit,
        emoji: product.emoji,
        priceTzs: listing.priceTzs,
        quantity: quantity,
        substitution: substitution,
        note: note,
      ));
    }
    notifyListeners();
  }

  void clearCartAndAdd(
    ShopListing listing,
    CanonicalProduct product, {
    int quantity = 1,
    SubstitutionPreference substitution = SubstitutionPreference.bestMatch,
    String note = '',
  }) {
    _cart.clear();
    addToCart(
      listing,
      product,
      quantity: quantity,
      substitution: substitution,
      note: note,
    );
  }

  void updateCartQty(String listingId, int delta) {
    final idx = _cart.indexWhere((i) => i.listingId == listingId);
    if (idx < 0) return;
    final listing = allListings.where((l) => l.id == listingId).firstOrNull;
    final maxStock = listing != null ? listing.stockCount.floor() : 999;
    final nextQty = (_cart[idx].quantity + delta).clamp(0, maxStock);
    if (nextQty <= 0) {
      _cart.removeAt(idx);
    } else {
      _cart[idx] = _cart[idx].copyWith(quantity: nextQty);
    }
    notifyListeners();
  }

  void removeCartItem(String listingId) {
    _cart.removeWhere((i) => i.listingId == listingId);
    notifyListeners();
  }

  void clearCart() {
    if (_cart.isEmpty) return;
    _cart.clear();
    notifyListeners();
  }

  void switchBasketToShop(MarketplaceShop targetShop) {
    final updated = <CartItem>[];
    for (final item in _cart) {
      final match = allListings
          .where((l) =>
              l.shopId == targetShop.id &&
              l.productId == item.productId &&
              l.stockCount >= item.quantity)
          .firstOrNull;
      if (match == null) continue;
      final existingIdx = updated.indexWhere((u) => u.listingId == match.id);
      if (existingIdx >= 0) {
        updated[existingIdx] = updated[existingIdx].copyWith(
          quantity: updated[existingIdx].quantity + item.quantity,
        );
      } else {
        updated.add(item.copyWith(
          listingId: match.id,
          shopId: targetShop.id,
          itemCode: match.itemCode,
          priceTzs: match.priceTzs,
        ));
      }
    }
    _cart
      ..clear()
      ..addAll(updated);
    notifyListeners();
  }

  BasketComparisonResult compareBasket(FulfilmentType fulfilment) {
    if (_cart.isEmpty) {
      return const BasketComparisonResult(shopOptions: [], splitBestTotalTzs: 0);
    }

    final reqQtyByProduct = <String, int>{};
    for (final item in _cart) {
      reqQtyByProduct[item.productId] =
          (reqQtyByProduct[item.productId] ?? 0) + item.quantity;
    }

    final options = <BasketShopOption>[];
    for (final shop in allShops) {
      var subtotal = 0;
      var availableCount = 0;
      final missing = <String>[];

      for (final entry in reqQtyByProduct.entries) {
        final match = allListings
            .where((l) =>
                l.shopId == shop.id &&
                l.productId == entry.key &&
                l.stockCount >= entry.value)
            .firstOrNull;
        if (match != null) {
          availableCount++;
          subtotal += match.priceTzs * entry.value;
        } else {
          final p = productById(entry.key);
          missing.add(p != null ? '${p.brand} ${p.name}' : entry.key);
        }
      }

      final qualifiesFree =
          shop.freeDeliveryOverTzs != null && subtotal >= shop.freeDeliveryOverTzs!;
      final deliveryFee = fulfilment == FulfilmentType.pickup
          ? 0
          : (qualifiesFree ? 0 : shop.deliveryFeeTzs);

      options.add(BasketShopOption(
        shop: shop,
        availableCount: availableCount,
        totalRequestedCount: reqQtyByProduct.length,
        allItemsAvailable: availableCount == reqQtyByProduct.length,
        itemsSubtotalTzs: subtotal,
        deliveryFeeTzs: deliveryFee,
        estimatedTotalTzs: subtotal + deliveryFee,
        missingItems: missing,
      ));
    }

    options.sort((a, b) {
      if (a.allItemsAvailable != b.allItemsAvailable) {
        return a.allItemsAvailable ? -1 : 1;
      }
      if (a.availableCount != b.availableCount) {
        return b.availableCount.compareTo(a.availableCount);
      }
      return a.estimatedTotalTzs.compareTo(b.estimatedTotalTzs);
    });

    var splitSubtotal = 0;
    final splitShops = <String>{};
    for (final entry in reqQtyByProduct.entries) {
      final best = allListings
          .where((l) => l.productId == entry.key && l.stockCount >= entry.value)
          .toList()
        ..sort((a, b) => a.priceTzs.compareTo(b.priceTzs));
      if (best.isNotEmpty) {
        splitSubtotal += best.first.priceTzs * entry.value;
        splitShops.add(best.first.shopId);
      }
    }

    var splitDelivery = 0;
    if (fulfilment == FulfilmentType.delivery) {
      for (final sId in splitShops) {
        splitDelivery += shopById(sId)?.deliveryFeeTzs ?? 0;
      }
    }

    return BasketComparisonResult(
      shopOptions: options,
      splitBestTotalTzs: splitSubtotal + splitDelivery,
    );
  }

  Future<bool> checkHealth([String? baseUrl]) async {
    final ok = await _apiClient.checkHealth(
      baseUrl ?? _session?.apiBaseUrl ?? AzaPosApiClient.defaultApiBaseUrl,
    );
    _backendHealthy = ok;
    notifyListeners();
    return ok;
  }

  Future<void> connectAzaPos(
    String baseUrl,
    String phone,
    String password,
  ) async {
    final nextSession = await _apiClient.login(baseUrl, phone, password);
    final snapshot = await _apiClient.fetchStoreSnapshot(nextSession);
    _backendHealthy = true;
    _session = nextSession;
    _liveSnapshot = snapshot;
    notifyListeners();
  }

  Future<void> switchStoreBranch(String storeId) async {
    if (_session == null) return;
    final nextSession = _session!.copyWith(activeStoreId: storeId);
    final snapshot = await _apiClient.fetchStoreSnapshot(nextSession);
    _session = nextSession;
    _liveSnapshot = snapshot;
    notifyListeners();
  }

  void disconnectAzaPos() {
    _session = null;
    _liveSnapshot = null;
    notifyListeners();
  }

  // ---- Real Customer Account Authentication & Cloud Sync ----

  void _applyRemoteCustomerAccount(CustomerRemoteAccount remote) {
    _customerSession = remote.session;
    _customerName = remote.session.name;
    _customerPhone = _formatDisplayPhone(remote.session.phone);
    _defaultPaymentMethod = remote.defaultPaymentMethod;
    _backendHealthy = true;

    if (remote.addresses.isNotEmpty) {
      final existingIds = remote.addresses.map((a) => a.id).toSet();
      final merged = <SavedAddress>[
        ...remote.addresses,
        for (final local in _savedAddresses)
          if (!existingIds.contains(local.id)) local,
      ];
      _savedAddresses
        ..clear()
        ..addAll(merged);
      _selectedAddressId = _savedAddresses.first.id;
      _selectedArea = _savedAddresses.first.area;
    }

    if (remote.favoriteShopIds.isNotEmpty) {
      _favoriteShopIds.addAll(remote.favoriteShopIds);
    }
    if (remote.favoriteProductIds.isNotEmpty) {
      _favoriteProductIds.addAll(remote.favoriteProductIds);
    }
  }

  void _mergeRemoteOrders(List<MarketplaceOrder> remoteOrders) {
    if (remoteOrders.isEmpty) return;
    final byId = <String, MarketplaceOrder>{
      for (final o in _orders) o.id: o,
    };
    for (final ro in remoteOrders) {
      final local = byId[ro.id];
      if (local == null) {
        byId[ro.id] = ro;
      } else {
        byId[ro.id] = local.copyWith(stage: ro.stage);
      }
    }
    final merged = byId.values.toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    _orders
      ..clear()
      ..addAll(merged);
  }

  Future<void> _refreshSignedInCustomer() async {
    final active = _customerSession;
    if (active == null || active.token.isEmpty) return;
    try {
      final remote = await _apiClient.fetchCustomerMe(active);
      _applyRemoteCustomerAccount(remote);
      final remoteOrders = await _apiClient.fetchCustomerOrders(remote.session);
      _mergeRemoteOrders(remoteOrders);
      _persistPrefs();
      notifyListeners();
    } on AzaApiException catch (e) {
      if (e.statusCode == 401) {
        _customerSession = null;
        _persistPrefs();
        notifyListeners();
      }
    } catch (_) {
      // Keep cached customer session while offline
    }
  }

  void _syncCustomerProfileToCloud() {
    final active = _customerSession;
    if (active == null || active.token.isEmpty) return;
    _apiClient
        .updateCustomerProfileRemote(
          active,
          name: _customerName,
          defaultPaymentMethod: _defaultPaymentMethod,
          addresses: _savedAddresses,
          favoriteShopIds: _favoriteShopIds.toList(),
          favoriteProductIds: _favoriteProductIds.toList(),
        )
        .catchError((_) => CustomerRemoteAccount(
              session: active,
              defaultPaymentMethod: _defaultPaymentMethod,
              addresses: _savedAddresses,
              favoriteShopIds: _favoriteShopIds.toList(),
              favoriteProductIds: _favoriteProductIds.toList(),
            ));
  }

  Future<void> registerCustomerAccount({
    required String name,
    required String phone,
    required String password,
    String baseUrl = AzaPosApiClient.defaultApiBaseUrl,
  }) async {
    final remote = await _apiClient.registerCustomer(
      name: name,
      phone: phone,
      password: password,
      baseUrl: baseUrl,
      defaultPaymentMethod: _defaultPaymentMethod,
      addresses: _savedAddresses,
      favoriteShopIds: _favoriteShopIds.toList(),
      favoriteProductIds: _favoriteProductIds.toList(),
    );
    _applyRemoteCustomerAccount(remote);
    _persistPrefs();
    notifyListeners();
    _apiClient
        .fetchCustomerOrders(remote.session)
        .then((orders) {
          _mergeRemoteOrders(orders);
          notifyListeners();
        })
        .catchError((_) {});
  }

  Future<void> signInCustomerAccount({
    required String phone,
    required String password,
    String baseUrl = AzaPosApiClient.defaultApiBaseUrl,
  }) async {
    final remote = await _apiClient.loginCustomer(
      phone: phone,
      password: password,
      baseUrl: baseUrl,
    );
    _applyRemoteCustomerAccount(remote);
    _persistPrefs();
    notifyListeners();
    try {
      final orders = await _apiClient.fetchCustomerOrders(remote.session);
      _mergeRemoteOrders(orders);
      notifyListeners();
    } catch (_) {}
  }

  Future<void> signOutCustomerAccount() async {
    final prev = _customerSession;
    _customerSession = null;
    _session = null;
    _liveSnapshot = null;
    _persistPrefs();
    notifyListeners();
    if (prev != null && prev.token.isNotEmpty) {
      _apiClient.logoutCustomer(prev).catchError((_) {});
    }
  }

  Future<void> changeCustomerPassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    final active = _customerSession;
    if (active == null) {
      throw AzaApiException('Sign in to change your password.', 401);
    }
    await _apiClient.changeCustomerPassword(
      active,
      currentPassword: currentPassword,
      newPassword: newPassword,
    );
  }

  Future<void> sendCustomerPasswordResetOtp(String phone) async {
    await _apiClient.sendCustomerResetOtp(
      phone: phone,
      baseUrl: _customerSession?.apiBaseUrl ?? AzaPosApiClient.defaultApiBaseUrl,
    );
  }

  Future<String> verifyCustomerPasswordResetOtp(
    String phone,
    String code,
  ) async {
    return _apiClient.verifyCustomerResetOtp(
      phone: phone,
      code: code,
      baseUrl: _customerSession?.apiBaseUrl ?? AzaPosApiClient.defaultApiBaseUrl,
    );
  }

  Future<void> resetCustomerPassword({
    required String phone,
    required String resetToken,
    required String newPassword,
  }) async {
    await _apiClient.resetCustomerPassword(
      phone: phone,
      resetToken: resetToken,
      newPassword: newPassword,
      baseUrl: _customerSession?.apiBaseUrl ?? AzaPosApiClient.defaultApiBaseUrl,
    );
  }

  Future<MarketplaceOrder> submitOrder({
    required FulfilmentType fulfilment,
    required PaymentMethod paymentMethod,
    required String customerPhone,
    required String deliveryAddress,
  }) async {
    if (_cart.isEmpty) {
      throw StateError('Basket is empty');
    }

    final primaryShopId = _cart.first.shopId;
    final shop = shopById(primaryShopId) ?? seedShops.first;
    final shopItems = _cart.where((i) => i.shopId == primaryShopId).toList();
    final orderId = 'MKT-${DateTime.now().millisecondsSinceEpoch % 1000000}';

    var syncedToPos = false;
    if (_session != null && shop.isLivePos) {
      await _apiClient.submitCheckout(
        _session!,
        orderId,
        shopItems,
        paymentMethod,
      );
      syncedToPos = true;
    }

    final subtotal = shopItems.fold<int>(0, (sum, i) => sum + i.lineTotalTzs);
    final qualifiesFree =
        shop.freeDeliveryOverTzs != null && subtotal >= shop.freeDeliveryOverTzs!;
    final deliveryFee = fulfilment == FulfilmentType.pickup
        ? 0
        : (qualifiesFree ? 0 : shop.deliveryFeeTzs);

    final order = MarketplaceOrder(
      id: orderId,
      shopId: shop.id,
      shopName: shop.name,
      createdAt: DateTime.now(),
      stage: syncedToPos ? OrderStage.confirmed : OrderStage.placed,
      fulfilment: fulfilment,
      paymentMethod: paymentMethod,
      deliveryAddress:
          fulfilment == FulfilmentType.delivery ? deliveryAddress : null,
      customerPhone: customerPhone,
      items: shopItems,
      subtotalTzs: subtotal,
      deliveryFeeTzs: deliveryFee,
      platformFeeTzs: 0,
      totalTzs: subtotal + deliveryFee,
      boltStatusNote: fulfilment == FulfilmentType.delivery
          ? 'Delivery queued via Bolt partner-assisted / API workflow once shop confirms packing.'
          : 'Ready for counter collection once shop confirms stock.',
      syncedToAzaPos: syncedToPos,
      etaLabel: shop.etaMinutes,
      dropoffLatitude: activeAddress.latitude,
      dropoffLongitude: activeAddress.longitude,
    );

    _orders.insert(0, order);
    _cart.removeWhere((i) => i.shopId == primaryShopId);
    notifyListeners();
    if (!syncedToPos) {
      _apiClient
          .submitMarketplaceOrder(
            order: order,
            customerName: customerName,
            customerToken: _customerSession?.token,
            baseUrl: _customerSession?.apiBaseUrl ??
                AzaPosApiClient.defaultApiBaseUrl,
          )
          .catchError((_) {});
    }
    return order;
  }

  void advanceOrderStage(String orderId) {
    final idx = _orders.indexWhere((o) => o.id == orderId);
    if (idx < 0) return;
    final current = _orders[idx].stage;
    final nextIdx = (current.index + 1).clamp(0, OrderStage.values.length - 1);
    _orders[idx] = _orders[idx].copyWith(stage: OrderStage.values[nextIdx]);
    notifyListeners();
  }

  // ---- Real Price Intelligence, Alerts, Reviews, GPS, Barcode & List Match ----

  List<PriceAlert> get priceAlerts =>
      _priceAlerts.values.toList()
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));

  PriceAlert? alertForProduct(String productId) => _priceAlerts[productId];

  void setPriceAlert({
    required CanonicalProduct product,
    required int targetPriceTzs,
  }) {
    if (targetPriceTzs <= 0) return;
    final alert = PriceAlert(
      productId: product.id,
      productName: '${product.brand} ${product.name}',
      targetPriceTzs: targetPriceTzs,
      createdAt: DateTime.now(),
    );
    _priceAlerts[product.id] = alert;
    notifyListeners();
    _persistPrefs();
    _apiClient
        .createPriceAlert(
          phone: customerPhone,
          alert: alert,
          customerToken: _customerSession?.token,
          baseUrl: _customerSession?.apiBaseUrl ??
              AzaPosApiClient.defaultApiBaseUrl,
        )
        .catchError((_) {});
  }

  void removePriceAlert(String productId) {
    if (_priceAlerts.remove(productId) != null) {
      notifyListeners();
      _persistPrefs();
    }
  }

  List<ShopReview> reviewsForShop(String shopId) =>
      _reviews.where((r) => r.shopId == shopId).toList();

  ShopReview? reviewForOrder(String orderId) =>
      _reviews.where((r) => r.orderId == orderId).firstOrNull;

  void submitShopReview({
    required String shopId,
    required int rating,
    required String comment,
    String? orderId,
  }) {
    final review = ShopReview(
      id: 'REV-${DateTime.now().millisecondsSinceEpoch % 1000000}',
      shopId: shopId,
      orderId: orderId,
      customerName: customerName,
      rating: rating.clamp(1, 5),
      comment: comment.trim(),
      createdAt: DateTime.now(),
    );
    if (orderId != null) {
      _reviews.removeWhere((r) => r.orderId == orderId);
    }
    _reviews.insert(0, review);
    notifyListeners();
    _persistPrefs();
    _apiClient
        .submitReview(
          review: review,
          customerToken: _customerSession?.token,
          baseUrl: _customerSession?.apiBaseUrl ??
              AzaPosApiClient.defaultApiBaseUrl,
        )
        .catchError((_) {});
  }

  void setLiveGpsLocation({
    required double latitude,
    required double longitude,
    required String area,
    required String street,
    bool persist = true,
  }) {
    const gpsId = 'addr-gps-live';
    final gpsAddr = SavedAddress(
      id: gpsId,
      label: 'Current location',
      area: area,
      street: street,
      instructions: 'Map pin',
      latitude: latitude,
      longitude: longitude,
    );
    final idx = _savedAddresses.indexWhere((a) => a.id == gpsId);
    if (idx >= 0) {
      _savedAddresses[idx] = gpsAddr;
    } else {
      _savedAddresses.insert(0, gpsAddr);
    }
    _selectedAddressId = gpsId;
    _selectedArea = area;
    notifyListeners();
    if (persist) {
      _persistPrefs();
    }
  }

  ({int minTzs, int maxTzs, int avgTzs, int shopCount})? marketPriceStats(
    String productId,
  ) {
    final prices = listingsForProduct(productId)
        .where((l) => l.stockCount > 0)
        .map((l) => l.priceTzs)
        .toList();
    if (prices.isEmpty) return null;
    prices.sort();
    final sum = prices.fold<int>(0, (a, b) => a + b);
    return (
      minTzs: prices.first,
      maxTzs: prices.last,
      avgTzs: (sum / prices.length).round(),
      shopCount: prices.length,
    );
  }

  CanonicalProduct? findProductByBarcodeOrCode(String rawCode) {
    final normalized = rawCode.trim().toLowerCase();
    if (normalized.isEmpty) return null;
    for (final p in allProducts) {
      if (p.barcode != null && p.barcode!.toLowerCase() == normalized) {
        return p;
      }
      if (p.skuKey.toLowerCase() == normalized) return p;
    }
    for (final l in allListings) {
      if (l.itemCode.toLowerCase() == normalized) {
        return productById(l.productId);
      }
    }
    return null;
  }

  static const Map<String, String> _swahiliToEnglishKeywords = <String, String>{
    'mafuta': 'oil',
    'unga': 'sembe',
    'dona': 'sembe',
    'sukari': 'sugar',
    'maziwa': 'milk',
    'mchele': 'rice',
    'sabuni': 'omo',
    'juisi': 'mango',
    'embe': 'mango',
    'maji': 'water',
  };

  /// Parses an English or Swahili plain-text shopping list and compares totals
  /// across every participating shop vs. optimal multi-shop split.
  ShoppingListComparison compareShoppingList(
    String rawText,
    FulfilmentType fulfilment,
  ) {
    final lines = rawText
        .split(RegExp(r'[\n,;]+'))
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();

    final matched = <ShoppingListMatch>[];
    final unmatched = <String>[];
    final seenProductIds = <String, int>{};

    for (final line in lines) {
      var qty = 1;
      var cleaned = line.toLowerCase();
      final leadingQty = RegExp(r'^(\d+)\s*[x×]?\s+(.+)$').firstMatch(cleaned);
      if (leadingQty != null) {
        qty = int.tryParse(leadingQty.group(1)!)?.clamp(1, 99) ?? 1;
        cleaned = leadingQty.group(2)!.trim();
      } else {
        final trailingQty =
            RegExp(r'^(.+?)\s+[x×](\d+)$').firstMatch(cleaned);
        if (trailingQty != null) {
          cleaned = trailingQty.group(1)!.trim();
          qty = int.tryParse(trailingQty.group(2)!)?.clamp(1, 99) ?? 1;
        }
      }

      // Normalize common Swahili grocery words
      final expandedWords = cleaned.split(RegExp(r'\s+')).map((w) {
        return _swahiliToEnglishKeywords[w] ?? w;
      }).toList();

      CanonicalProduct? bestMatch;
      var bestScore = 0;
      for (final p in allProducts) {
        final hay =
            '${p.brand} ${p.name} ${p.sizeLabel} ${p.category} ${p.skuKey}'
                .toLowerCase();
        var score = 0;
        for (final w in expandedWords) {
          if (w.length < 2) continue;
          if (hay.contains(w)) score += w.length >= 3 ? 3 : 1;
        }
        if (score > bestScore) {
          bestScore = score;
          bestMatch = p;
        }
      }

      if (bestMatch != null && bestScore >= 2) {
        final existingIdx = seenProductIds[bestMatch.id];
        if (existingIdx != null) {
          final prev = matched[existingIdx];
          matched[existingIdx] = ShoppingListMatch(
            rawLine: prev.rawLine,
            product: prev.product,
            quantity: (prev.quantity + qty).clamp(1, 99),
          );
        } else {
          seenProductIds[bestMatch.id] = matched.length;
          matched.add(ShoppingListMatch(
            rawLine: line,
            product: bestMatch,
            quantity: qty,
          ));
        }
      } else {
        unmatched.add(line);
      }
    }

    if (matched.isEmpty) {
      return ShoppingListComparison(
        matched: const [],
        unmatched: unmatched,
        shopOptions: const [],
        splitBestTotalTzs: 0,
      );
    }

    final options = <BasketShopOption>[];
    for (final shop in allShops) {
      var availableCount = 0;
      var subtotal = 0;
      final missing = <String>[];

      for (final m in matched) {
        final listing = allListings
            .where((l) =>
                l.shopId == shop.id &&
                l.productId == m.product.id &&
                l.stockCount >= m.quantity)
            .firstOrNull;
        if (listing != null) {
          availableCount++;
          subtotal += listing.priceTzs * m.quantity;
        } else {
          missing.add('${m.product.brand} ${m.product.name}');
        }
      }

      final qualifiesFree = shop.freeDeliveryOverTzs != null &&
          subtotal >= shop.freeDeliveryOverTzs!;
      final deliveryFee = fulfilment == FulfilmentType.pickup
          ? 0
          : (qualifiesFree ? 0 : shop.deliveryFeeTzs);

      options.add(BasketShopOption(
        shop: shop,
        availableCount: availableCount,
        totalRequestedCount: matched.length,
        allItemsAvailable: availableCount == matched.length,
        itemsSubtotalTzs: subtotal,
        deliveryFeeTzs: deliveryFee,
        estimatedTotalTzs: subtotal + deliveryFee,
        missingItems: missing,
      ));
    }

    options.sort((a, b) {
      if (a.allItemsAvailable != b.allItemsAvailable) {
        return a.allItemsAvailable ? -1 : 1;
      }
      if (a.availableCount != b.availableCount) {
        return b.availableCount.compareTo(a.availableCount);
      }
      return a.estimatedTotalTzs.compareTo(b.estimatedTotalTzs);
    });

    var splitSubtotal = 0;
    final splitShops = <String>{};
    for (final m in matched) {
      final best = allListings
          .where((l) => l.productId == m.product.id && l.stockCount >= m.quantity)
          .toList()
        ..sort((a, b) => a.priceTzs.compareTo(b.priceTzs));
      if (best.isNotEmpty) {
        splitSubtotal += best.first.priceTzs * m.quantity;
        splitShops.add(best.first.shopId);
      }
    }

    var splitDelivery = 0;
    if (fulfilment == FulfilmentType.delivery) {
      for (final sid in splitShops) {
        splitDelivery += shopById(sid)?.deliveryFeeTzs ?? 0;
      }
    }

    return ShoppingListComparison(
      matched: matched,
      unmatched: unmatched,
      shopOptions: options,
      splitBestTotalTzs: splitSubtotal + splitDelivery,
    );
  }

  int addMatchedListFromShop(
    MarketplaceShop shop,
    List<ShoppingListMatch> items,
  ) {
    var added = 0;
    for (final m in items) {
      final listing = allListings
          .where((l) =>
              l.shopId == shop.id &&
              l.productId == m.product.id &&
              l.stockCount >= m.quantity)
          .firstOrNull;
      if (listing != null) {
        addToCart(listing, m.product, quantity: m.quantity);
        added++;
      }
    }
    return added;
  }

  String formatBasketShareText(FulfilmentType fulfilment) {
    if (_cart.isEmpty) return '';
    final shop = primaryCartShop;
    final addr = activeAddress;
    final subtotal = cartSubtotalTzs;
    final qualifiesFree =
        shop?.freeDeliveryOverTzs != null && subtotal >= shop!.freeDeliveryOverTzs!;
    final delivery = fulfilment == FulfilmentType.pickup
        ? 0
        : (qualifiesFree ? 0 : (shop?.deliveryFeeTzs ?? 2500));
    final total = subtotal + delivery;

    final buf = StringBuffer()
      ..writeln('Aza Market Basket')
      ..writeln('Shop: ${shop?.name ?? 'Local shop'}')
      ..writeln('Delivery: ${fulfilment == FulfilmentType.delivery ? '${addr.street}, ${addr.area}' : 'Shop pickup'}')
      ..writeln('');
    for (final item in _cart) {
      buf.writeln(
        '${item.quantity}x ${item.brand} ${item.name} (${item.sizeLabel}) — ${formatTzs(item.lineTotalTzs)}',
      );
    }
    buf
      ..writeln('')
      ..writeln('Subtotal: ${formatTzs(subtotal)}')
      ..writeln(
        'Delivery: ${delivery == 0 ? 'Free' : formatTzs(delivery)}',
      )
      ..writeln('Total: ${formatTzs(total)}');
    return buf.toString().trim();
  }

  String formatOrderReceiptText(MarketplaceOrder order) {
    final buf = StringBuffer()
      ..writeln('Aza Market Receipt · ${order.id}')
      ..writeln('Shop: ${order.shopName}')
      ..writeln('Payment: ${order.paymentMethod.label}')
      ..writeln(
        'Fulfilment: ${order.fulfilment == FulfilmentType.delivery ? 'Bolt Delivery (${order.deliveryAddress ?? ''})' : 'Shop Pickup'}',
      )
      ..writeln('');
    for (final item in order.items) {
      buf.writeln(
        '${item.quantity}x ${item.brand} ${item.name} (${item.sizeLabel}) — ${formatTzs(item.lineTotalTzs)}',
      );
    }
    buf
      ..writeln('')
      ..writeln('Subtotal: ${formatTzs(order.subtotalTzs)}')
      ..writeln(
        'Delivery: ${order.deliveryFeeTzs == 0 ? 'Free' : formatTzs(order.deliveryFeeTzs)}',
      )
      ..writeln('Total: ${formatTzs(order.totalTzs)}');
    return buf.toString().trim();
  }
}
