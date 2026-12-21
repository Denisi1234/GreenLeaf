import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:aza_pos/service/pos_local_store.dart';
import 'package:aza_pos/service/store_preferences.dart';
import 'package:aza_pos/square_pos/auth/square_onboarding_wizard.dart';
import 'package:aza_pos/square_pos/settings/square_business_profile_screen.dart';
import 'package:aza_pos/ui/models/product_item.dart';
import 'package:aza_pos/ui/products/inventory_product_item.dart';
import 'support/memory_pos_database.dart';

void main() {
  test('BusinessTypeCatalog covers all major business categories with clean defaults', () {
    expect(BusinessTypeCatalog.all.length, 8);

    final pharmacy = BusinessTypeCatalog.byId('pharmacy');
    expect(pharmacy.suggestExpiryTracking, isTrue);
    expect(pharmacy.preferredUnits, contains('Strip'));

    final salon = BusinessTypeCatalog.byId('salon');
    expect(salon.defaultTrackStock, isFalse);
    expect(salon.supportsDineInOrBooking, isTrue);
    expect(salon.preferredUnits, contains('Session'));

    final restaurant = BusinessTypeCatalog.byId('restaurant');
    expect(restaurant.preferredUnits, contains('Portion'));

    final wholesale = BusinessTypeCatalog.byId('wholesale');
    expect(wholesale.preferredUnits, contains('Carton'));

    expect(BusinessTypeCatalog.inferFromCategory('Duka la Dawa').id, 'pharmacy');
    expect(BusinessTypeCatalog.inferFromCategory('Barber Salon').id, 'salon');
  });

  test('StorePreferences & InventoryProductItem persist online availability cleanly', () {
    const prefs = StorePreferences(
      businessType: 'restaurant',
      marketplaceEnabled: true,
      storeAvailability: 'busy',
      supportsDelivery: true,
      supportsPickup: true,
      supportsDineInOrBooking: true,
      deliveryFeeTzs: 3000,
      freeDeliveryOverTzs: 30000,
      prepTimeMinutes: 25,
      serviceArea: 'Sinza, Dar es Salaam',
      storeTagline: 'Fresh grill & cold drinks',
    );
    final restored = StorePreferences.fromJson(prefs.toJson());
    expect(restored.businessType, 'restaurant');
    expect(restored.marketplaceEnabled, isTrue);
    expect(restored.storeAvailability, 'busy');
    expect(restored.isOnlinePaused, isTrue);
    expect(restored.deliveryFeeTzs, 3000);
    expect(restored.freeDeliveryOverTzs, 30000);
    expect(restored.prepTimeMinutes, 25);
    expect(restored.serviceArea, 'Sinza, Dar es Salaam');

    const item = InventoryProductItem(
      code: 'P001',
      name: 'Korie Oil 1L',
      category: 'Cooking Essentials',
      purchasePrice: 3800,
      sellingPrice: 4500,
      stockCount: 12,
      stockState: InventoryStockState.inStock,
      artType: ProductArtType.coke,
    );
    expect(item.isListedOnline, isTrue);

    final hidden = item.copyWith(
      categoryData: const <String, Object?>{'marketplace_listed': false},
    );
    expect(hidden.isListedOnline, isFalse);
  });

  testWidgets('SquareBusinessProfileScreen picks Business type cleanly',
      (WidgetTester tester) async {
    final db = MemoryPosLocalDatabase();
    final store = PosLocalStore(database: db);
    addTearDown(() async {
      store.dispose();
      await db.close();
    });

    await tester.pumpWidget(
      ChangeNotifierProvider<PosLocalStore>.value(
        value: store,
        child: const MaterialApp(home: SquareBusinessProfileScreen()),
      ),
    );
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).first, 'Afya Duka');
    await tester.pumpAndSettle();

    final list = find.byType(Scrollable).first;
    await tester.scrollUntilVisible(find.text('Business type'), 150, scrollable: list);
    await tester.tap(find.text('Business type'));
    await tester.pumpAndSettle();

    final sheet = find.byType(BottomSheet);
    expect(
      find.descendant(of: sheet, matching: find.text('Retail & Mini-Mart')),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: sheet,
        matching: find.text('Pharmacy & Health'),
      ),
      findsOneWidget,
    );
    await tester.tap(
      find.descendant(
        of: sheet,
        matching: find.text('Pharmacy & Health'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Pharmacy & Health'), findsOneWidget);

    await tester.runAsync(() async {
      await tester.tap(find.text('Save'));
      await Future<void>.delayed(const Duration(milliseconds: 80));
    });
    await tester.pumpAndSettle();
    expect(store.businessPreset.id, 'pharmacy');
  });

  testWidgets('First-time store creation is a single fast screen with zero 4-step wizard',
      (WidgetTester tester) async {
    final store = PosLocalStore();

    await tester.pumpWidget(
      ChangeNotifierProvider<PosLocalStore>.value(
        value: store,
        child: MaterialApp(
          home: SquareOnboardingWizard(
            onFinished: () {},
            onBackToWelcome: () {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Create your store'), findsOneWidget);
    expect(find.text('Create store & start selling'), findsOneWidget);
    expect(find.textContaining('Step 1 of 4'), findsNothing);
    expect(find.text('BUSINESS TYPE'), findsNothing);
    expect(find.byKey(const ValueKey('quick-store-name')), findsOneWidget);
    expect(find.byKey(const ValueKey('quick-owner-name')), findsOneWidget);
    expect(find.byKey(const ValueKey('quick-phone')), findsOneWidget);
    expect(find.byKey(const ValueKey('wizard-password')), findsOneWidget);
    expect(find.byKey(const ValueKey('wizard-confirm-password')), findsOneWidget);

    // Live password strength indicator responds as user types and deletes
    await tester.enterText(
      find.byKey(const ValueKey('wizard-password')),
      'Aza2026!Pos',
    );
    await tester.pump();
    expect(find.text('Strong'), findsOneWidget);
    expect(find.text('At least 6 characters'), findsOneWidget);
    expect(find.text('Passwords match'), findsOneWidget);

    await tester.enterText(
      find.byKey(const ValueKey('wizard-password')),
      'ab',
    );
    await tester.pump();
    expect(find.text('Weak'), findsOneWidget);
  });
}
