import 'package:flutter/material.dart';

/// Live storefront availability state controlled directly from Aza POS.
enum StoreAvailabilityStatus {
  open('open', 'Open', 'Wazi', 'Accepting walk-in & online orders',
      'Inapokea wateja dukani na mtandaoni'),
  busy('busy', 'Paused', 'Imesimama', 'Walk-in open · online orders paused',
      'Duka liko wazi · oda za mtandaoni zimesimamishwa'),
  closed('closed', 'Closed', 'Imefungwa', 'Store marked closed online',
      'Duka linaonekana limefungwa mtandaoni');

  const StoreAvailabilityStatus(
    this.wireValue,
    this.labelEn,
    this.labelSw,
    this.subtitleEn,
    this.subtitleSw,
  );

  final String wireValue;
  final String labelEn;
  final String labelSw;
  final String subtitleEn;
  final String subtitleSw;

  String label(bool sw) => sw ? labelSw : labelEn;
  String subtitle(bool sw) => sw ? subtitleSw : subtitleEn;

  static StoreAvailabilityStatus fromWire(String? value) {
    final normalized = (value ?? '').trim().toLowerCase();
    for (final s in StoreAvailabilityStatus.values) {
      if (s.wireValue == normalized) return s;
    }
    return StoreAvailabilityStatus.open;
  }
}

/// Tailors Aza POS cleanly for any type of business (retail, food, pharmacy,
/// boutique, electronics, salon/services, wholesale, or custom) without
/// complicating checkout or adding clutter.
class BusinessTypePreset {
  const BusinessTypePreset({
    required this.id,
    required this.labelEn,
    required this.labelSw,
    required this.subtitleEn,
    required this.subtitleSw,
    required this.icon,
    required this.categoriesEn,
    required this.categoriesSw,
    required this.preferredUnits,
    required this.defaultTrackStock,
    required this.suggestExpiryTracking,
    required this.supportsDeliveryDefault,
    required this.supportsPickupDefault,
    required this.supportsDineInOrBooking,
    required this.itemSingularEn,
    required this.itemSingularSw,
    required this.itemPluralEn,
    required this.itemPluralSw,
    required this.defaultPrepMinutes,
  });

  final String id;
  final String labelEn;
  final String labelSw;
  final String subtitleEn;
  final String subtitleSw;
  final IconData icon;
  final List<String> categoriesEn;
  final List<String> categoriesSw;
  final List<String> preferredUnits;
  final bool defaultTrackStock;
  final bool suggestExpiryTracking;
  final bool supportsDeliveryDefault;
  final bool supportsPickupDefault;
  final bool supportsDineInOrBooking;
  final String itemSingularEn;
  final String itemSingularSw;
  final String itemPluralEn;
  final String itemPluralSw;
  final int defaultPrepMinutes;

  String label(bool sw) => sw ? labelSw : labelEn;
  String subtitle(bool sw) => sw ? subtitleSw : subtitleEn;
  List<String> categories(bool sw) => sw ? categoriesSw : categoriesEn;
  String itemSingular(bool sw) => sw ? itemSingularSw : itemSingularEn;
  String itemPlural(bool sw) => sw ? itemPluralSw : itemPluralEn;
}

class BusinessTypeCatalog {
  BusinessTypeCatalog._();

  static const String defaultId = 'retail';

  static const List<BusinessTypePreset> all = <BusinessTypePreset>[
    BusinessTypePreset(
      id: 'retail',
      labelEn: 'Retail & Mini-Mart',
      labelSw: 'Duka la Rejareja & Mini-Mart',
      subtitleEn: 'Groceries, snacks, drinks & daily essentials',
      subtitleSw: 'Vyakula, vinywaji na mahitaji ya kila siku',
      icon: Icons.local_mall_outlined,
      categoriesEn: <String>[
        'Groceries',
        'Beverages',
        'Cooking Essentials',
        'Household',
        'Personal Care',
        'Snacks',
      ],
      categoriesSw: <String>[
        'Vyakula',
        'Vinywaji',
        'Mafuta & Nafaka',
        'Nyumbani',
        'Usafi',
        'Vitafunwa',
      ],
      preferredUnits: <String>['Pcs', 'Kg', 'g', 'L', 'mL', 'Pack', 'Box'],
      defaultTrackStock: true,
      suggestExpiryTracking: false,
      supportsDeliveryDefault: true,
      supportsPickupDefault: true,
      supportsDineInOrBooking: false,
      itemSingularEn: 'Product',
      itemSingularSw: 'Bidhaa',
      itemPluralEn: 'Products',
      itemPluralSw: 'Bidhaa',
      defaultPrepMinutes: 15,
    ),
    BusinessTypePreset(
      id: 'restaurant',
      labelEn: 'Restaurant, Cafe & Bakery',
      labelSw: 'Mgahawa, Kahawa & Bakery',
      subtitleEn: 'Meals, fresh drinks, bakery & quick takeaway',
      subtitleSw: 'Chakula, vinywaji, mikate na takeaway',
      icon: Icons.restaurant_outlined,
      categoriesEn: <String>[
        'Main Dishes',
        'Drinks & Juices',
        'Bakery & Pastries',
        'Snacks & Sides',
        'Combos',
      ],
      categoriesSw: <String>[
        'Chakula Kikuu',
        'Vinywaji & Juisi',
        'Mikate & Keki',
        'Vitafunwa',
        'Vifurushi',
      ],
      preferredUnits: <String>['Portion', 'Plate', 'Cup', 'Pcs', 'Box', 'L'],
      defaultTrackStock: false,
      suggestExpiryTracking: false,
      supportsDeliveryDefault: true,
      supportsPickupDefault: true,
      supportsDineInOrBooking: true,
      itemSingularEn: 'Menu item',
      itemSingularSw: 'Chakula',
      itemPluralEn: 'Menu items',
      itemPluralSw: 'Menyu',
      defaultPrepMinutes: 25,
    ),
    BusinessTypePreset(
      id: 'pharmacy',
      labelEn: 'Pharmacy & Health',
      labelSw: 'Duka la Dawa & Afya',
      subtitleEn: 'Medicine, supplements & expiry batch alerts',
      subtitleSw: 'Dawa, virutubisho na tahadhari za muda wa matumizi',
      icon: Icons.local_pharmacy_outlined,
      categoriesEn: <String>[
        'OTC Medicine',
        'Prescription',
        'Supplements',
        'Baby & Mother',
        'First Aid',
        'Personal Care',
      ],
      categoriesSw: <String>[
        'Dawa za Kawaida',
        'Dawa za Cheti',
        'Virutubisho',
        'Mama & Mtoto',
        'Huduma ya Kwanza',
        'Usafi',
      ],
      preferredUnits: <String>['Pack', 'Strip', 'Bottle', 'Tube', 'Box', 'Pcs'],
      defaultTrackStock: true,
      suggestExpiryTracking: true,
      supportsDeliveryDefault: true,
      supportsPickupDefault: true,
      supportsDineInOrBooking: false,
      itemSingularEn: 'Medicine',
      itemSingularSw: 'Dawa',
      itemPluralEn: 'Medicines',
      itemPluralSw: 'Dawa',
      defaultPrepMinutes: 10,
    ),
    BusinessTypePreset(
      id: 'fashion',
      labelEn: 'Fashion, Boutique & Beauty',
      labelSw: 'Nguo, Boutique & Urembo',
      subtitleEn: 'Clothing, shoes, bags & cosmetics',
      subtitleSw: 'Nguo, viatu, mikoba na vipodozi',
      icon: Icons.checkroom_outlined,
      categoriesEn: <String>[
        'Clothing',
        'Footwear',
        'Bags',
        'Accessories',
        'Cosmetics',
        'Fragrances',
      ],
      categoriesSw: <String>[
        'Nguo',
        'Viatu',
        'Mikoba',
        'Mapambo',
        'Vipodozi',
        'Manukato',
      ],
      preferredUnits: <String>['Pcs', 'Pair', 'Set', 'Box', 'Pack'],
      defaultTrackStock: true,
      suggestExpiryTracking: false,
      supportsDeliveryDefault: true,
      supportsPickupDefault: true,
      supportsDineInOrBooking: false,
      itemSingularEn: 'Item',
      itemSingularSw: 'Bidhaa',
      itemPluralEn: 'Items',
      itemPluralSw: 'Bidhaa',
      defaultPrepMinutes: 20,
    ),
    BusinessTypePreset(
      id: 'electronics',
      labelEn: 'Electronics & Hardware',
      labelSw: 'Elektroniki & Vifaa vya Ujenzi',
      subtitleEn: 'Phones, gadgets, cables, tools & spare parts',
      subtitleSw: 'Simu, vifaa, waya, zana na vipuri',
      icon: Icons.devices_other_outlined,
      categoriesEn: <String>[
        'Phones & Accessories',
        'Cables & Chargers',
        'Tools & Hardware',
        'Electrical',
        'Spare Parts',
        'Plumbing',
      ],
      categoriesSw: <String>[
        'Simu & Vifaa',
        'Waya & Chaja',
        'Zana & Vifaa',
        'Umeme',
        'Vipuri',
        'Bomba',
      ],
      preferredUnits: <String>['Pcs', 'Set', 'Box', 'm', 'Roll', 'Kg'],
      defaultTrackStock: true,
      suggestExpiryTracking: false,
      supportsDeliveryDefault: true,
      supportsPickupDefault: true,
      supportsDineInOrBooking: false,
      itemSingularEn: 'Item',
      itemSingularSw: 'Kifaa',
      itemPluralEn: 'Items',
      itemPluralSw: 'Vifaa',
      defaultPrepMinutes: 20,
    ),
    BusinessTypePreset(
      id: 'salon',
      labelEn: 'Salon, Barber & Services',
      labelSw: 'Saluni, Kinyozi & Huduma',
      subtitleEn: 'Services, bookings, treatments & retail care',
      subtitleSw: 'Huduma, miadi, matunzo na bidhaa za urembo',
      icon: Icons.content_cut_rounded,
      categoriesEn: <String>[
        'Haircuts & Styling',
        'Treatments',
        'Nails & Spa',
        'Packages',
        'Retail Products',
      ],
      categoriesSw: <String>[
        'Kunyoa & Mitindo',
        'Matunzo',
        'Kucha & Spa',
        'Vifurushi',
        'Bidhaa za Kuuza',
      ],
      preferredUnits: <String>['Session', 'Service', 'Hr', 'Pcs', 'Bottle'],
      defaultTrackStock: false,
      suggestExpiryTracking: false,
      supportsDeliveryDefault: false,
      supportsPickupDefault: true,
      supportsDineInOrBooking: true,
      itemSingularEn: 'Service',
      itemSingularSw: 'Huduma',
      itemPluralEn: 'Services',
      itemPluralSw: 'Huduma',
      defaultPrepMinutes: 30,
    ),
    BusinessTypePreset(
      id: 'wholesale',
      labelEn: 'Wholesale & Distribution',
      labelSw: 'Biashara ya Jumla & Usambazaji',
      subtitleEn: 'Cartons, crates, sacks & bulk B2B orders',
      subtitleSw: 'Katoni, kreti, magunia na oda za jumla',
      icon: Icons.inventory_2_outlined,
      categoriesEn: <String>[
        'Grains & Sacks',
        'Cooking Oils',
        'Beverage Crates',
        'Household Cartons',
        'Dry Staples',
      ],
      categoriesSw: <String>[
        'Nafaka & Magunia',
        'Mafuta ya Kupikia',
        'Kreti za Vinywaji',
        'Katoni za Nyumbani',
        'Vyakula Vikavu',
      ],
      preferredUnits: <String>['Carton', 'Bag', 'Crate', 'Pack', 'Kg', 'Pcs'],
      defaultTrackStock: true,
      suggestExpiryTracking: false,
      supportsDeliveryDefault: true,
      supportsPickupDefault: true,
      supportsDineInOrBooking: false,
      itemSingularEn: 'Wholesale item',
      itemSingularSw: 'Bidhaa ya jumla',
      itemPluralEn: 'Wholesale items',
      itemPluralSw: 'Bidhaa za jumla',
      defaultPrepMinutes: 35,
    ),
    BusinessTypePreset(
      id: 'general',
      labelEn: 'General Business',
      labelSw: 'Biashara ya Kawaida',
      subtitleEn: 'Flexible setup for any shop or mixed business',
      subtitleSw: 'Mpangilio rahisi kwa biashara yoyote',
      icon: Icons.shopping_bag_outlined,
      categoriesEn: <String>['General', 'Products', 'Services', 'Bundles'],
      categoriesSw: <String>['Jumla', 'Bidhaa', 'Huduma', 'Vifurushi'],
      preferredUnits: <String>['Pcs', 'Kg', 'L', 'm', 'Box', 'Pack', 'Service'],
      defaultTrackStock: true,
      suggestExpiryTracking: false,
      supportsDeliveryDefault: true,
      supportsPickupDefault: true,
      supportsDineInOrBooking: false,
      itemSingularEn: 'Item',
      itemSingularSw: 'Bidhaa',
      itemPluralEn: 'Items',
      itemPluralSw: 'Bidhaa',
      defaultPrepMinutes: 20,
    ),
  ];

  static BusinessTypePreset byId(String? id) {
    final normalized = (id ?? '').trim().toLowerCase();
    for (final preset in all) {
      if (preset.id == normalized) return preset;
    }
    return all.first;
  }

  /// Resolves a preset id even when only a legacy free-text category string exists.
  static BusinessTypePreset inferFromCategory(String? category) {
    final c = (category ?? '').trim().toLowerCase();
    if (c.isEmpty) return all.first;
    for (final preset in all) {
      if (preset.id == c ||
          preset.labelEn.toLowerCase() == c ||
          preset.labelSw.toLowerCase() == c) {
        return preset;
      }
    }
    if (c.contains('pharm') || c.contains('dawa') || c.contains('health')) {
      return byId('pharmacy');
    }
    if (c.contains('restaur') ||
        c.contains('cafe') ||
        c.contains('food') ||
        c.contains('bakery') ||
        c.contains('mgahawa')) {
      return byId('restaurant');
    }
    if (c.contains('salon') ||
        c.contains('barber') ||
        c.contains('service') ||
        c.contains('huduma')) {
      return byId('salon');
    }
    if (c.contains('fashion') || c.contains('boutique') || c.contains('nguo')) {
      return byId('fashion');
    }
    if (c.contains('electr') || c.contains('hardware') || c.contains('phone')) {
      return byId('electronics');
    }
    if (c.contains('wholesale') || c.contains('jumla')) {
      return byId('wholesale');
    }
    return all.first;
  }
}
