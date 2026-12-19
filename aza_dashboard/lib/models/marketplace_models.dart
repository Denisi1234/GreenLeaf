enum LanguageCode { en, sw }

enum FulfilmentType { delivery, pickup }

enum SubstitutionPreference {
  bestMatch('Best match', 'Replace with closest brand/size'),
  contactMe('Call / message me', 'Shop asks before substituting'),
  refund('Refund item', 'Remove if out of stock');

  const SubstitutionPreference(this.label, this.subtitle);
  final String label;
  final String subtitle;
}

enum PaymentMethod {
  mpesa('M-Pesa', 'Vodacom M-Pesa', 'STK Push to phone'),
  mobileMoney('Mobile Money', 'Mixx / Airtel Money', 'USSD mobile prompt'),
  card('Card', 'Visa / Mastercard', 'Gateway checkout'),
  cash('Cash', 'Cash on Collection', 'Pay shop directly');

  const PaymentMethod(this.wireValue, this.label, this.hint);
  final String wireValue;
  final String label;
  final String hint;
}

enum OrderStage {
  placed('Order placed', 'Sent to the shop'),
  confirmed('Shop preparing', 'Stock verified & being packed'),
  paid('Payment verified', 'Payment confirmed'),
  fulfilling('Bolt / Ready', 'Courier en route or ready for pickup'),
  completed('Delivered', 'Order completed');

  const OrderStage(this.label, this.subtitle);
  final String label;
  final String subtitle;
}

enum StockState { inStock, lowStock, outOfStock }

class SavedAddress {
  const SavedAddress({
    required this.id,
    required this.label,
    required this.area,
    required this.street,
    this.instructions = '',
    this.latitude = -6.7748,
    this.longitude = 39.2485,
  });

  final String id;
  final String label;
  final String area;
  final String street;
  final String instructions;
  final double latitude;
  final double longitude;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'label': label,
        'area': area,
        'street': street,
        'instructions': instructions,
        'latitude': latitude,
        'longitude': longitude,
      };

  factory SavedAddress.fromJson(Map<String, dynamic> json) => SavedAddress(
        id: (json['id'] ?? 'addr-${DateTime.now().millisecondsSinceEpoch}')
            .toString(),
        label: (json['label'] ?? 'Home').toString(),
        area: (json['area'] ?? '').toString(),
        street: (json['street'] ?? '').toString(),
        instructions: (json['instructions'] ?? '').toString(),
        latitude: (json['latitude'] as num?)?.toDouble() ?? -6.7748,
        longitude: (json['longitude'] as num?)?.toDouble() ?? 39.2485,
      );
}

class MarketplaceShop {
  const MarketplaceShop({
    required this.id,
    required this.name,
    required this.area,
    required this.address,
    required this.category,
    required this.distanceKm,
    required this.etaMinutes,
    required this.rating,
    required this.reviewCount,
    required this.isOpen,
    required this.openHours,
    required this.deliveryFeeTzs,
    this.freeDeliveryOverTzs,
    required this.supportsDelivery,
    required this.supportsPickup,
    required this.lastSyncedMinutesAgo,
    required this.accentColorValue,
    this.isLivePos = false,
    this.phone,
    this.imageUrl,
    this.latitude = -6.7685,
    this.longitude = 39.2570,
  });

  final String id;
  final String name;
  final String area;
  final String address;
  final String category;
  final double distanceKm;
  final String etaMinutes;
  final double rating;
  final int reviewCount;
  final bool isOpen;
  final String openHours;
  final int deliveryFeeTzs;
  final int? freeDeliveryOverTzs;
  final bool supportsDelivery;
  final bool supportsPickup;
  final int lastSyncedMinutesAgo;
  final int accentColorValue;
  final bool isLivePos;
  final String? phone;
  final String? imageUrl;
  final double latitude;
  final double longitude;
}

class PriceObservation {
  const PriceObservation({
    required this.date,
    required this.shopId,
    required this.shopName,
    required this.priceTzs,
  });

  final DateTime date;
  final String shopId;
  final String shopName;
  final int priceTzs;
}

class CanonicalProduct {
  const CanonicalProduct({
    required this.id,
    required this.skuKey,
    required this.name,
    required this.brand,
    required this.sizeLabel,
    required this.unit,
    required this.category,
    this.barcode,
    required this.description,
    required this.emoji,
    this.imageUrl,
    required this.priceHistory,
  });

  final String id;
  final String skuKey;
  final String name;
  final String brand;
  final String sizeLabel;
  final String unit;
  final String category;
  final String? barcode;
  final String description;
  final String emoji;
  final String? imageUrl;
  final List<PriceObservation> priceHistory;
}

class ShopListing {
  const ShopListing({
    required this.id,
    required this.productId,
    required this.shopId,
    required this.itemCode,
    required this.priceTzs,
    required this.stockCount,
    required this.updatedMinutesAgo,
    this.isLivePos = false,
  });

  final String id;
  final String productId;
  final String shopId;
  final String itemCode;
  final int priceTzs;
  final double stockCount;
  final int updatedMinutesAgo;
  final bool isLivePos;

  StockState get stockState {
    if (stockCount <= 0) return StockState.outOfStock;
    if (stockCount <= 5) return StockState.lowStock;
    return StockState.inStock;
  }
}

class CartItem {
  const CartItem({
    required this.listingId,
    required this.productId,
    required this.shopId,
    required this.itemCode,
    required this.name,
    required this.brand,
    required this.sizeLabel,
    required this.unit,
    required this.emoji,
    required this.priceTzs,
    required this.quantity,
    this.substitution = SubstitutionPreference.bestMatch,
    this.note = '',
  });

  final String listingId;
  final String productId;
  final String shopId;
  final String itemCode;
  final String name;
  final String brand;
  final String sizeLabel;
  final String unit;
  final String emoji;
  final int priceTzs;
  final int quantity;
  final SubstitutionPreference substitution;
  final String note;

  int get lineTotalTzs => priceTzs * quantity;

  CartItem copyWith({
    String? listingId,
    String? shopId,
    String? itemCode,
    int? priceTzs,
    int? quantity,
    SubstitutionPreference? substitution,
    String? note,
  }) {
    return CartItem(
      listingId: listingId ?? this.listingId,
      productId: productId,
      shopId: shopId ?? this.shopId,
      itemCode: itemCode ?? this.itemCode,
      name: name,
      brand: brand,
      sizeLabel: sizeLabel,
      unit: unit,
      emoji: emoji,
      priceTzs: priceTzs ?? this.priceTzs,
      quantity: quantity ?? this.quantity,
      substitution: substitution ?? this.substitution,
      note: note ?? this.note,
    );
  }
}

class MarketplaceOrder {
  const MarketplaceOrder({
    required this.id,
    required this.shopId,
    required this.shopName,
    required this.createdAt,
    required this.stage,
    required this.fulfilment,
    required this.paymentMethod,
    this.deliveryAddress,
    required this.customerPhone,
    required this.items,
    required this.subtotalTzs,
    required this.deliveryFeeTzs,
    required this.platformFeeTzs,
    required this.totalTzs,
    this.boltStatusNote,
    required this.syncedToAzaPos,
    this.courierName = 'Juma M. · Bolt Partner',
    this.etaLabel = '~22 min',
    this.dropoffLatitude = -6.7748,
    this.dropoffLongitude = 39.2485,
  });

  final String id;
  final String shopId;
  final String shopName;
  final DateTime createdAt;
  final OrderStage stage;
  final FulfilmentType fulfilment;
  final PaymentMethod paymentMethod;
  final String? deliveryAddress;
  final String customerPhone;
  final List<CartItem> items;
  final int subtotalTzs;
  final int deliveryFeeTzs;
  final int platformFeeTzs;
  final int totalTzs;
  final String? boltStatusNote;
  final bool syncedToAzaPos;
  final String courierName;
  final String etaLabel;
  final double dropoffLatitude;
  final double dropoffLongitude;

  MarketplaceOrder copyWith({OrderStage? stage}) {
    return MarketplaceOrder(
      id: id,
      shopId: shopId,
      shopName: shopName,
      createdAt: createdAt,
      stage: stage ?? this.stage,
      fulfilment: fulfilment,
      paymentMethod: paymentMethod,
      deliveryAddress: deliveryAddress,
      customerPhone: customerPhone,
      items: items,
      subtotalTzs: subtotalTzs,
      deliveryFeeTzs: deliveryFeeTzs,
      platformFeeTzs: platformFeeTzs,
      totalTzs: totalTzs,
      boltStatusNote: boltStatusNote,
      syncedToAzaPos: syncedToAzaPos,
      courierName: courierName,
      etaLabel: etaLabel,
      dropoffLatitude: dropoffLatitude,
      dropoffLongitude: dropoffLongitude,
    );
  }
}

class BasketShopOption {
  const BasketShopOption({
    required this.shop,
    required this.availableCount,
    required this.totalRequestedCount,
    required this.allItemsAvailable,
    required this.itemsSubtotalTzs,
    required this.deliveryFeeTzs,
    required this.estimatedTotalTzs,
    required this.missingItems,
  });

  final MarketplaceShop shop;
  final int availableCount;
  final int totalRequestedCount;
  final bool allItemsAvailable;
  final int itemsSubtotalTzs;
  final int deliveryFeeTzs;
  final int estimatedTotalTzs;
  final List<String> missingItems;
}

class AzaStoreBranch {
  const AzaStoreBranch({
    required this.id,
    required this.name,
    this.address = '',
    this.isPrimary = false,
  });

  final String id;
  final String name;
  final String address;
  final bool isPrimary;
}

class AzaPosSession {
  const AzaPosSession({
    required this.apiBaseUrl,
    required this.token,
    required this.userId,
    required this.userName,
    required this.userRole,
    required this.stores,
    required this.activeStoreId,
  });

  final String apiBaseUrl;
  final String token;
  final String userId;
  final String userName;
  final String userRole;
  final List<AzaStoreBranch> stores;
  final String activeStoreId;

  AzaPosSession copyWith({String? activeStoreId}) {
    return AzaPosSession(
      apiBaseUrl: apiBaseUrl,
      token: token,
      userId: userId,
      userName: userName,
      userRole: userRole,
      stores: stores,
      activeStoreId: activeStoreId ?? this.activeStoreId,
    );
  }
}

class PriceAlert {
  const PriceAlert({
    required this.productId,
    required this.productName,
    required this.targetPriceTzs,
    required this.createdAt,
  });

  final String productId;
  final String productName;
  final int targetPriceTzs;
  final DateTime createdAt;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'productId': productId,
        'productName': productName,
        'targetPriceTzs': targetPriceTzs,
        'createdAt': createdAt.toIso8601String(),
      };

  factory PriceAlert.fromJson(Map<String, dynamic> json) => PriceAlert(
        productId: (json['productId'] ?? '').toString(),
        productName: (json['productName'] ?? '').toString(),
        targetPriceTzs: (json['targetPriceTzs'] as num?)?.toInt() ?? 0,
        createdAt: DateTime.tryParse((json['createdAt'] ?? '').toString()) ??
            DateTime.now(),
      );
}

class ShopReview {
  const ShopReview({
    required this.id,
    required this.shopId,
    required this.customerName,
    required this.rating,
    required this.comment,
    required this.createdAt,
    this.orderId,
    this.verifiedPurchase = true,
  });

  final String id;
  final String shopId;
  final String? orderId;
  final String customerName;
  final int rating;
  final String comment;
  final bool verifiedPurchase;
  final DateTime createdAt;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'shopId': shopId,
        'orderId': orderId,
        'customerName': customerName,
        'rating': rating,
        'comment': comment,
        'verifiedPurchase': verifiedPurchase,
        'createdAt': createdAt.toIso8601String(),
      };

  factory ShopReview.fromJson(Map<String, dynamic> json) => ShopReview(
        id: (json['id'] ?? '').toString(),
        shopId: (json['shopId'] ?? '').toString(),
        orderId: json['orderId']?.toString(),
        customerName: (json['customerName'] ?? 'Shopper').toString(),
        rating: ((json['rating'] as num?)?.toInt() ?? 5).clamp(1, 5),
        comment: (json['comment'] ?? '').toString(),
        verifiedPurchase: json['verifiedPurchase'] != false,
        createdAt: DateTime.tryParse((json['createdAt'] ?? '').toString()) ??
            DateTime.now(),
      );
}

class ShoppingListMatch {
  const ShoppingListMatch({
    required this.rawLine,
    required this.product,
    required this.quantity,
  });

  final String rawLine;
  final CanonicalProduct product;
  final int quantity;
}

class ShoppingListComparison {
  const ShoppingListComparison({
    required this.matched,
    required this.unmatched,
    required this.shopOptions,
    required this.splitBestTotalTzs,
  });

  final List<ShoppingListMatch> matched;
  final List<String> unmatched;
  final List<BasketShopOption> shopOptions;
  final int splitBestTotalTzs;
}

class CustomerAccountSession {
  const CustomerAccountSession({
    required this.apiBaseUrl,
    required this.token,
    required this.customerId,
    required this.name,
    required this.phone,
    this.expiresAt = 0,
  });

  final String apiBaseUrl;
  final String token;
  final String customerId;
  final String name;
  final String phone;
  final int expiresAt;

  CustomerAccountSession copyWith({
    String? name,
    String? phone,
    int? expiresAt,
  }) {
    return CustomerAccountSession(
      apiBaseUrl: apiBaseUrl,
      token: token,
      customerId: customerId,
      name: name ?? this.name,
      phone: phone ?? this.phone,
      expiresAt: expiresAt ?? this.expiresAt,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'apiBaseUrl': apiBaseUrl,
        'token': token,
        'customerId': customerId,
        'name': name,
        'phone': phone,
        'expiresAt': expiresAt,
      };

  factory CustomerAccountSession.fromJson(Map<String, dynamic> json) =>
      CustomerAccountSession(
        apiBaseUrl: (json['apiBaseUrl'] ?? '').toString(),
        token: (json['token'] ?? '').toString(),
        customerId: (json['customerId'] ?? '').toString(),
        name: (json['name'] ?? '').toString(),
        phone: (json['phone'] ?? '').toString(),
        expiresAt: (json['expiresAt'] as num?)?.toInt() ?? 0,
      );
}

class CustomerRemoteAccount {
  const CustomerRemoteAccount({
    required this.session,
    required this.defaultPaymentMethod,
    required this.addresses,
    required this.favoriteShopIds,
    required this.favoriteProductIds,
  });

  final CustomerAccountSession session;
  final PaymentMethod defaultPaymentMethod;
  final List<SavedAddress> addresses;
  final List<String> favoriteShopIds;
  final List<String> favoriteProductIds;
}
