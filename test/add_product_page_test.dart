import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:aza_pos/service/pos_local_store.dart';
import 'package:aza_pos/square_pos/core/square_core.dart';
import 'package:aza_pos/square_pos/items/square_item_editor_screen.dart';
import 'package:aza_pos/ui/models/product_item.dart';
import 'package:aza_pos/ui/products/inventory_product_item.dart';
import 'support/memory_pos_database.dart';
import 'support/ui_test_fonts.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() => configureUiTestFonts());

  testWidgets('Create item stays ultra-minimal for small dukas with zero advanced clutter',
      (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final store = PosLocalStore();
    addTearDown(store.dispose);

    InventoryProductItem? savedItem;
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: store,
        child: MaterialApp(
          theme: buildSquareTheme(),
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: ElevatedButton(
                  onPressed: () async {
                    savedItem =
                        await Navigator.of(context).push<InventoryProductItem>(
                      MaterialPageRoute<InventoryProductItem>(
                        builder: (_) =>
                            const SquareItemEditorScreen(nextCode: 'P001'),
                      ),
                    );
                  },
                  child: const Text('Open'),
                ),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();

    // Small duka sees only clean essentials — no intimidating advanced switches
    expect(find.text('Create item'), findsOneWidget);
    expect(find.text('Item name *'), findsOneWidget);
    expect(find.text('Selling price *'), findsOneWidget);
    expect(find.text('Stock on hand'), findsOneWidget);
    expect(find.text('More options'), findsOneWidget);
    expect(find.text('Bought in bulk pack?'), findsNothing);
    expect(find.text('Track expiry date'), findsNothing);
    expect(find.text('Allow fractional quantities'), findsNothing);

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Item name *'),
      'Coca-Cola 500ml',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Selling price *'),
      '1000',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Stock on hand'),
      '24',
    );
    await tester.tap(find.text('Save item'));
    await tester.pumpAndSettle();

    expect(savedItem, isNotNull);
    expect(savedItem!.name, 'Coca-Cola 500ml');
    expect(savedItem!.sellingPrice, 1000);
    expect(savedItem!.stockCount, 24);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'Supporting Item Options screen handles measured units and bulk pack stock sync cleanly',
      (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final store = PosLocalStore();
    addTearDown(store.dispose);

    InventoryProductItem? savedItem;
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: store,
        child: MaterialApp(
          theme: buildSquareTheme(),
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: ElevatedButton(
                  onPressed: () async {
                    savedItem =
                        await Navigator.of(context).push<InventoryProductItem>(
                      MaterialPageRoute<InventoryProductItem>(
                        builder: (_) =>
                            const SquareItemEditorScreen(nextCode: 'P001'),
                      ),
                    );
                  },
                  child: const Text('Open'),
                ),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Item name *'),
      'Cooking Oil',
    );

    // Unit is directly pickable right on the main screen for normal dukas
    await tester.scrollUntilVisible(
      find.text('Unit'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Unit'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('L').last);
    await tester.pumpAndSettle();

    // Supporting More options screen stays clean and handles bulk pack sync
    await tester.tap(find.text('More options'));
    await tester.pumpAndSettle();
    expect(find.text('Barcode (optional)'), findsOneWidget);
    expect(find.text('Show on Aza Market (Online Store)'), findsNothing);
    expect(find.text('Pin to Checkout Favorites'), findsNothing);

    await tester.tap(find.text('Bought in bulk pack?'));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.widgetWithText(TextField, 'Units inside'),
      '10',
    );
    await tester.pumpAndSettle();

    // Return to main Create item screen
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Price per L *'),
      '5000',
    );
    final stockField = tester.widget<TextFormField>(
      find.widgetWithText(TextFormField, 'Stock on hand'),
    );
    expect(stockField.controller?.text, '10');

    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(savedItem, isNotNull);
    expect(savedItem!.name, 'Cooking Oil');
    expect(savedItem!.unit, 'L');
    expect(savedItem!.stockCount, 10.0);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Create item adapts fields cleanly by business type',
      (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    // Pharmacy shows Expiry date inline without cluttering small dukas
    final pharmacyDb = MemoryPosLocalDatabase();
    final pharmacyStore = PosLocalStore(database: pharmacyDb);
    addTearDown(() async {
      pharmacyStore.dispose();
      await pharmacyDb.close();
    });
    await tester.runAsync(() => pharmacyStore.applyBusinessType('pharmacy'));

    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: pharmacyStore,
        child: MaterialApp(
          theme: buildSquareTheme(),
          home: const SquareItemEditorScreen(
            key: ValueKey('pharmacy-item'),
            nextCode: 'P002',
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Expiry date'), findsOneWidget);
    expect(find.text('Stock on hand'), findsOneWidget);

    // Salon hides stock on hand by default for service items
    final salonDb = MemoryPosLocalDatabase();
    final salonStore = PosLocalStore(database: salonDb);
    addTearDown(() async {
      salonStore.dispose();
      await salonDb.close();
    });
    await tester.runAsync(() => salonStore.applyBusinessType('salon'));

    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: salonStore,
        child: MaterialApp(
          theme: buildSquareTheme(),
          home: const SquareItemEditorScreen(
            key: ValueKey('salon-item'),
            nextCode: 'P003',
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Stock on hand'), findsNothing);
    expect(find.text('Expiry date'), findsNothing);
    expect(find.text('More options'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Duplicate item names are blocked in editor and store',
      (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final db = MemoryPosLocalDatabase();
    final store = PosLocalStore(database: db);
    addTearDown(() async {
      store.dispose();
      await db.close();
    });

    await tester.runAsync(() async {
      await store.addProduct(
        const InventoryProductItem(
          code: 'P001',
          name: 'Coca-Cola 500ml',
          category: 'Drinks',
          purchasePrice: 800,
          sellingPrice: 1000,
          stockCount: 12,
          stockState: InventoryStockState.inStock,
          artType: ProductArtType.coke,
        ),
      );
      await store.addProduct(
        const InventoryProductItem(
          code: 'P002',
          name: 'Sugar 1Kg',
          category: 'Food',
          purchasePrice: 2500,
          sellingPrice: 3200,
          stockCount: 10,
          stockState: InventoryStockState.inStock,
          artType: ProductArtType.coke,
        ),
      );
    });

    // Store rejects duplicate name on addProduct & renaming to another product's name
    await expectLater(
      store.addProduct(
        const InventoryProductItem(
          code: 'P003',
          name: '  coca-cola   500ml ',
          category: 'Drinks',
          purchasePrice: 800,
          sellingPrice: 1000,
          stockCount: 5,
          stockState: InventoryStockState.inStock,
          artType: ProductArtType.coke,
        ),
      ),
      throwsStateError,
    );
    await expectLater(
      store.updateProduct(
        store.inventory
            .firstWhere((i) => i.code == 'P002')
            .copyWith(name: 'coca-cola 500ml'),
      ),
      throwsStateError,
    );

    // Editor form blocks duplicate name with inline validation message
    InventoryProductItem? saved;
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: store,
        child: MaterialApp(
          theme: buildSquareTheme(),
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: ElevatedButton(
                  onPressed: () async {
                    saved =
                        await Navigator.of(context).push<InventoryProductItem>(
                      MaterialPageRoute<InventoryProductItem>(
                        builder: (_) =>
                            const SquareItemEditorScreen(nextCode: 'P003'),
                      ),
                    );
                  },
                  child: const Text('Open'),
                ),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Item name *'),
      'coca-cola 500ml',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Selling price *'),
      '1200',
    );
    await tester.tap(find.text('Save item'));
    await tester.pumpAndSettle();

    expect(find.text('"Coca-Cola 500ml" already exists'), findsOneWidget);
    expect(saved, isNull);
    expect(tester.takeException(), isNull);
  });
}
