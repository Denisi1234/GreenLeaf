import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:aza_pos/service/pos_local_store.dart';
import 'package:aza_pos/service/pos_order_models.dart';
import 'package:aza_pos/service/supplier_model.dart';
import 'package:aza_pos/square_pos/checkout/square_checkout_screen.dart';
import 'package:aza_pos/square_pos/checkout/square_measurement_sheet.dart';
import 'package:aza_pos/square_pos/core/square_core.dart';
import 'package:aza_pos/ui/models/product_item.dart';
import 'package:aza_pos/ui/products/inventory_product_item.dart';
import 'package:aza_pos/ui/receipt/receipt_document.dart';
import 'package:aza_pos/utils/quantity_formatter.dart';

import 'support/memory_pos_database.dart';
import 'support/ui_test_fonts.dart';

class _TestSalesStore extends PosLocalStore {
  _TestSalesStore({required super.database});

  @override
  bool get isInitialized => true;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() {
    sqfliteFfiInit();
    return configureUiTestFonts();
  });

  late MemoryPosLocalDatabase database;
  late PosLocalStore store;

  setUp(() {
    database = MemoryPosLocalDatabase();
    store = PosLocalStore(database: database);
  });

  tearDown(() async {
    store.dispose();
    await database.close();
  });

  Future<InventoryProductItem> addSukari({
    double stockCount = 100,
    double purchasePrice = 2800,
    double sellingPrice = 3200,
  }) {
    return store.addProduct(
      InventoryProductItem(
        code: 'SUK01',
        name: 'Sukari',
        category: 'Groceries',
        purchasePrice: purchasePrice,
        sellingPrice: sellingPrice,
        stockCount: stockCount,
        stockState: stockCount <= 0
            ? InventoryStockState.outOfStock
            : stockCount <= 20
                ? InventoryStockState.lowStock
                : InventoryStockState.inStock,
        artType: ProductArtType.aquafina,
        unit: 'kg',
        allowFractional: true,
        packName: 'Mfuko',
        packSize: 100,
      ),
    );
  }

  Future<InventoryProductItem> addLaptop({double stockCount = 5}) {
    return store.addProduct(
      InventoryProductItem(
        code: 'LAP01',
        name: 'Laptop',
        category: 'Electronics',
        purchasePrice: 800000,
        sellingPrice: 1000000,
        stockCount: stockCount,
        stockState: stockCount <= 0
            ? InventoryStockState.outOfStock
            : stockCount <= 5
                ? InventoryStockState.lowStock
                : InventoryStockState.inStock,
        artType: ProductArtType.aquafina,
        unit: 'Pcs',
        allowFractional: false,
      ),
    );
  }

  test('persists measured unit, bulk pack metadata, decimal stock and cart',
      () async {
    await addSukari(stockCount: 99.75);
    await addLaptop(stockCount: 5);

    final sukariProduct =
        store.products.firstWhere((item) => item.code == 'SUK01');
    final added = store.addToCartQuantity(
      sukariProduct,
      0.313,
      customPrice: 1000 / 0.313,
    );
    expect(added, isTrue);

    // Wait briefly so async cart persistence completes on the in-memory DB.
    await Future<void>.delayed(const Duration(milliseconds: 50));

    final storedInventory = await database.loadInventory(store.activeStoreId);
    final sukariRow =
        storedInventory.firstWhere((item) => item.code == 'SUK01');
    final laptopRow =
        storedInventory.firstWhere((item) => item.code == 'LAP01');

    expect(sukariRow.unit, 'kg');
    expect(sukariRow.allowFractional, isTrue);
    expect(sukariRow.packName, 'Mfuko');
    expect(sukariRow.packSize, 100);
    expect(sukariRow.stockCount, closeTo(99.75, 0.0001));
    expect(formatPackEquivalent(150, sukariRow.unit,
        packName: sukariRow.packName, packSize: sukariRow.packSize), '1.5 Mfuko');

    expect(laptopRow.unit, 'Pcs');
    expect(laptopRow.allowFractional, isFalse);
    expect(laptopRow.hasBulkPack, isFalse);
    expect(laptopRow.stockCount, 5);

    final storedCart = await database.loadCart(store.activeStoreId);
    expect(storedCart, hasLength(1));
    expect(storedCart.single.code, 'SUK01');
    expect(storedCart.single.quantity, closeTo(0.313, 0.0001));
    expect(storedCart.single.unit, 'kg');
    expect(storedCart.single.allowFractional, isTrue);
    expect(storedCart.single.lineTotal, closeTo(1000, 1));
  });

  test('handles robo, nusu, amount-based sales and void stock restoration',
      () async {
    await addSukari(stockCount: 100, sellingPrice: 3200);
    final sukari = store.products.firstWhere((item) => item.code == 'SUK01');

    // 1. Robo (0.25 kg) at 3,200 / kg = TSh 800
    final roboOrder = await store.completeCashSale(
      items: [OrderLineItem(product: sukari, quantity: 0.25)],
      cashTendered: 800,
      cashierName: 'Owner',
      registerName: 'Till 1',
    );
    expect(roboOrder.total, 800);
    expect(
      store.inventory.firstWhere((i) => i.code == 'SUK01').stockCount,
      closeTo(99.75, 0.0001),
    );

    // 2. Nusu (0.5 kg) at 3,200 / kg = TSh 1,600
    final nusuOrder = await store.completeCashSale(
      items: [OrderLineItem(product: sukari, quantity: 0.5)],
      cashTendered: 1600,
      cashierName: 'Owner',
      registerName: 'Till 1',
    );
    expect(nusuOrder.total, 1600);
    expect(
      store.inventory.firstWhere((i) => i.code == 'SUK01').stockCount,
      closeTo(99.25, 0.0001),
    );

    // 3. By amount: Sukari ya TSh 1,000 (~0.313 kg)
    final amountOrder = await store.completeCashSale(
      items: [
        OrderLineItem(
          product: sukari,
          quantity: 0.313,
          customPrice: 1000 / 0.313,
        ),
      ],
      cashTendered: 1000,
      cashierName: 'Owner',
      registerName: 'Till 1',
    );
    expect(amountOrder.total, 1000);
    expect(
      store.inventory.firstWhere((i) => i.code == 'SUK01').stockCount,
      closeTo(98.937, 0.0001),
    );

    // 4. Void the nusu order -> restores +0.5 kg back to 99.437 kg
    await store.voidOrder(nusuOrder.id);
    expect(
      store.inventory.firstWhere((i) => i.code == 'SUK01').stockCount,
      closeTo(99.437, 0.0001),
    );
  });

  test('receiving bulk pack updates base stock and weighted average cost',
      () async {
    await addSukari(
      stockCount: 100,
      purchasePrice: 2800,
      sellingPrice: 3200,
    );
    final supplier = await store.saveSupplier(
      Supplier(name: 'Jumla Traders', phone: '0712000111'),
    );

    await store.saveReceiving(
      Receiving(
        supplierId: supplier.id,
        supplierName: supplier.name,
        date: DateTime(2026, 11, 21),
        invoiceNo: 'INV-100KG',
        total: 290000,
        receivedBy: 'Owner',
        lines: const [
          ReceivingLine(
            productName: 'Sukari',
            quantity: 100,
            unitCost: 2900,
            sellingPrice: 3200,
          ),
        ],
      ),
    );

    final updated = store.inventory.firstWhere((item) => item.code == 'SUK01');
    expect(updated.stockCount, closeTo(200, 0.0001));
    expect(updated.purchasePrice, closeTo(2850, 0.01));
  });

  test('receipt formats whole Pcs cleanly and includes units for weighed goods',
      () {
    const doc = ReceiptDocument(
      storeName: 'Duka Letu',
      order: CompletedOrder(
        id: 'ORD-101',
        dateTime: '2026-11-21T10:00:00',
        date: '2026-11-21',
        time: '10:00',
        total: 100800,
        status: 'Completed',
        cashierName: 'Asha',
        register: 'POS-01',
        paymentMethod: 'Cash',
        cashTendered: 101000,
        changeDue: 200,
        lines: [
          OrderLine(
            itemCode: 'LAP01',
            itemCategory: 'Electronics',
            itemName: 'Laptop Bag',
            itemSize: 'Pcs',
            quantity: 2,
            unitPrice: '50000',
            unitPriceValue: 50000,
            artType: ProductArtType.aquafina,
            imagePath: null,
            unit: 'Pcs',
          ),
          OrderLine(
            itemCode: 'SUK01',
            itemCategory: 'Groceries',
            itemName: 'Sukari',
            itemSize: 'kg',
            quantity: 0.25,
            unitPrice: '3200',
            unitPriceValue: 3200,
            artType: ProductArtType.aquafina,
            imagePath: null,
            unit: 'kg',
          ),
        ],
      ),
    );

    final text = doc.toText();
    expect(text, contains('Laptop Bag | 2 x TSh 50,000.00 | TSh 100,000.00'));
    expect(text, contains('Sukari | 0.25 kg x TSh 3,200.00 | TSh 800.00'));
    expect(text, contains('Items: 2.25 units'));
  });

  testWidgets(
      'SquareCheckoutScreen keeps single-tap for Pcs and opens SquareMeasurementSheet for measured items',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final testDb = MemoryPosLocalDatabase();
    final testStore = _TestSalesStore(database: testDb);
    addTearDown(() async {
      testStore.dispose();
      await testDb.close();
    });

    await testStore.addProduct(
      const InventoryProductItem(
        code: 'LAP01',
        name: 'Laptop',
        category: 'Electronics',
        purchasePrice: 800000,
        sellingPrice: 1000000,
        stockCount: 5,
        stockState: InventoryStockState.inStock,
        artType: ProductArtType.aquafina,
        unit: 'Pcs',
        allowFractional: false,
      ),
    );
    await testStore.addProduct(
      const InventoryProductItem(
        code: 'SUK01',
        name: 'Sukari',
        category: 'Groceries',
        purchasePrice: 2800,
        sellingPrice: 3200,
        stockCount: 100,
        stockState: InventoryStockState.inStock,
        artType: ProductArtType.aquafina,
        unit: 'kg',
        allowFractional: true,
        packName: 'Mfuko',
        packSize: 100,
      ),
    );

    await tester.pumpWidget(
      ChangeNotifierProvider<PosLocalStore>.value(
        value: testStore,
        child: MaterialApp(
          theme: buildSquareTheme(),
          home: const SquareCheckoutScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Switch from Keypad to Library tab
    await tester.tap(find.text('Library'));
    await tester.pumpAndSettle();

    // Tapping a standard Pcs item adds 1 directly with no sheet popup.
    await tester.tap(find.text('Laptop'));
    await tester.pumpAndSettle();
    expect(find.byType(SquareMeasurementSheet), findsNothing);
    final laptop = testStore.products.firstWhere((item) => item.code == 'LAP01');
    expect(testStore.cartQuantityForProduct(laptop), 1);

    // Tapping a fractional item opens SquareMeasurementSheet and lets us pick 0.25 kg.
    await tester.tap(find.text('Sukari'));
    await tester.pumpAndSettle();
    expect(find.byType(SquareMeasurementSheet), findsOneWidget);

    await tester.tap(find.widgetWithText(SqFilterChip, '0.25 kg'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add to sale'));
    await tester.pumpAndSettle();

    expect(find.byType(SquareMeasurementSheet), findsNothing);
    final sukari = testStore.products.firstWhere((item) => item.code == 'SUK01');
    expect(testStore.cartQuantityForProduct(sukari), closeTo(0.25, 0.0001));
    expect(tester.takeException(), isNull);
  });

  test('value-pool amount mode, pack pricing, and expiry tracking round-trip',
      () async {
    final now = DateTime.now();
    final yesterday = DateTime(now.year, now.month, now.day - 1);
    final inTenDays = DateTime(now.year, now.month, now.day + 10);

    // 1. Mafuta ya ndoo: bought 25,000, expected sales 32,000 (costRatio = 0.78125)
    await store.addProduct(
      InventoryProductItem(
        code: 'OIL01',
        name: 'Mafuta ya Kupima',
        category: 'Cooking',
        purchasePrice: 25000,
        sellingPrice: 32000,
        stockCount: 32000,
        stockState: InventoryStockState.inStock,
        artType: ProductArtType.aquafina,
        unit: 'TSh',
        sellingMode: ProductSellingMode.amount,
        costRatio: 25000 / 32000,
        trackStock: true,
        amountPresets: const [200, 300, 500, 1000],
        expiryDate: inTenDays,
        expiryAlertDays: 14,
      ),
    );

    // 2. Pipi: uncounted open stock, no cost ratio set
    await store.addProduct(
      const InventoryProductItem(
        code: 'PIPI01',
        name: 'Pipi',
        category: 'Sweets',
        purchasePrice: 3000,
        sellingPrice: 0,
        stockCount: 0,
        stockState: InventoryStockState.inStock,
        artType: ProductArtType.coke,
        unit: 'TSh',
        sellingMode: ProductSellingMode.amount,
        trackStock: false,
        amountPresets: [50, 100, 200],
      ),
    );

    // 3. Kibiriti: single 200, pack of 10 = 1,800, expired yesterday
    await store.addProduct(
      InventoryProductItem(
        code: 'KIB01',
        name: 'Kibiriti',
        category: 'General',
        purchasePrice: 150,
        sellingPrice: 200,
        stockCount: 20,
        stockState: InventoryStockState.inStock,
        artType: ProductArtType.coke,
        unit: 'Pcs',
        packName: 'Pakiti',
        packSize: 10,
        packPrice: 1800,
        expiryDate: yesterday,
      ),
    );

    // Verify SQLite persistence
    final loaded = await database.loadInventory(store.activeStoreId);
    final oilInv = loaded.firstWhere((i) => i.code == 'OIL01');
    final kibInv = loaded.firstWhere((i) => i.code == 'KIB01');
    expect(oilInv.isAmountOnly, isTrue);
    expect(oilInv.effectiveCostRatio, closeTo(0.78125, 0.00001));
    expect(oilInv.inventoryCostValue, closeTo(25000, 0.01));
    expect(oilInv.isExpiringSoon, isTrue);
    expect(kibInv.packPrice, 1800);
    expect(kibInv.isExpired, isTrue);
    expect(store.expiredProducts.map((e) => e.code), contains('KIB01'));
    expect(store.expiringSoonProducts.map((e) => e.code), contains('OIL01'));

    // Sell Mafuta ya 200 + Mafuta ya 300 + Pipi za 100 + 1 Pakiti Kibiriti (1,800)
    final oilProd = store.products.firstWhere((p) => p.code == 'OIL01');
    final pipiProd = store.products.firstWhere((p) => p.code == 'PIPI01');
    final kibProd = store.products.firstWhere((p) => p.code == 'KIB01');

    expect(store.addToCartQuantity(oilProd, 1, customPrice: 200), isTrue);
    expect(store.addToCartQuantity(oilProd, 1, customPrice: 300), isTrue);
    expect(store.addToCartQuantity(pipiProd, 1, customPrice: 100), isTrue);
    expect(
      store.addToCartQuantity(
        kibProd,
        kibProd.packSize!,
        customPrice: kibProd.effectivePackUnitPrice,
      ),
      isTrue,
    );

    final order = await store.completeCashSale(
      items: [
        OrderLineItem(product: oilProd, quantity: 1, customPrice: 200),
        OrderLineItem(product: oilProd, quantity: 1, customPrice: 300),
        OrderLineItem(product: pipiProd, quantity: 1, customPrice: 100),
        OrderLineItem(
          product: kibProd,
          quantity: 10,
          customPrice: kibProd.effectivePackUnitPrice,
        ),
      ],
      cashTendered: 2400,
      cashierName: 'Owner',
      registerName: 'Till 1',
    );

    expect(order.total, closeTo(2400, 0.01));
    final oilAfter = store.inventory.firstWhere((i) => i.code == 'OIL01');
    expect(oilAfter.stockCount, closeTo(31500, 0.01));
    expect(oilAfter.inventoryCostValue, closeTo(24609.375, 0.01));

    final oilLine200 = order.lines.firstWhere(
      (l) => l.itemCode == 'OIL01' && l.unitPriceValue == 200,
    );
    expect(oilLine200.unitCost, closeTo(156.25, 0.01));
    final pipiLine = order.lines.firstWhere((l) => l.itemCode == 'PIPI01');
    expect(pipiLine.unitCost, isNull);
    final kibAfter = store.inventory.firstWhere((i) => i.code == 'KIB01');
    expect(kibAfter.stockCount, closeTo(10, 0.001));

    // Voiding restores 500 back to OIL01 pool and 10 Pcs back to KIB01
    await store.voidOrder(order.id, restock: true);
    expect(
      store.inventory.firstWhere((i) => i.code == 'OIL01').stockCount,
      closeTo(32000, 0.01),
    );
    expect(
      store.inventory.firstWhere((i) => i.code == 'KIB01').stockCount,
      closeTo(20, 0.001),
    );
  });

  testWidgets('SquareCheckoutScreen opens SquareAmountSaleSheet for amount items',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final testDb = MemoryPosLocalDatabase();
    final testStore = _TestSalesStore(database: testDb);
    addTearDown(() async {
      testStore.dispose();
      await testDb.close();
    });

    await testStore.addProduct(
      const InventoryProductItem(
        code: 'PIPI01',
        name: 'Pipi',
        category: 'Sweets',
        purchasePrice: 3000,
        sellingPrice: 5000,
        stockCount: 5000,
        stockState: InventoryStockState.inStock,
        artType: ProductArtType.coke,
        unit: 'TSh',
        sellingMode: ProductSellingMode.amount,
        costRatio: 0.6,
        trackStock: true,
        amountPresets: [50, 100, 200, 500],
      ),
    );

    await tester.pumpWidget(
      ChangeNotifierProvider<PosLocalStore>.value(
        value: testStore,
        child: MaterialApp(
          theme: buildSquareTheme(),
          home: const SquareCheckoutScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Library'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Pipi'));
    await tester.pumpAndSettle();
    expect(find.byType(SquareAmountSaleSheet), findsOneWidget);

    await tester.tap(find.widgetWithText(SqFilterChip, 'TSh 200'));
    await tester.pumpAndSettle();

    expect(find.byType(SquareAmountSaleSheet), findsNothing);
    expect(testStore.cartTotal, closeTo(200, 0.01));
    expect(tester.takeException(), isNull);
  });
}
