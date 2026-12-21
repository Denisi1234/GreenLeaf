import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:aza_pos/service/pos_local_store.dart';
import 'package:aza_pos/square_pos/checkout/square_review_sale_sheet.dart';
import 'package:aza_pos/square_pos/checkout/square_saved_baskets_sheet.dart';
import 'package:aza_pos/square_pos/core/square_core.dart';
import 'package:aza_pos/square_pos/items/square_item_editor_screen.dart';
import 'package:aza_pos/square_pos/more/square_more_screen.dart';
import 'package:aza_pos/square_pos/payment/square_tender_screen.dart';
import 'package:aza_pos/square_pos/reports/square_reports_screen.dart';
import 'package:aza_pos/square_pos/settings/square_settings_screen.dart';
import 'package:aza_pos/square_pos/simple/square_simple_sell_sheet.dart';
import 'package:aza_pos/square_pos/simple/square_simple_sheet_screen.dart';
import 'package:aza_pos/ui/models/product_item.dart';
import 'package:aza_pos/ui/products/inventory_product_item.dart';

import 'support/memory_pos_database.dart';
import 'support/ui_test_fonts.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    sqfliteFfiInit();
    await initializeDateFormatting();
    await configureUiTestFonts();
  });

  Widget wrap(PosLocalStore store, Widget screen) {
    return ChangeNotifierProvider<PosLocalStore>.value(
      value: store,
      child: MaterialApp(theme: buildSquareTheme(), home: screen),
    );
  }

  Future<PosLocalStore> createSeededStore(WidgetTester tester) async {
    final db = MemoryPosLocalDatabase();
    final store = PosLocalStore(database: db);
    await tester.runAsync(() async {
      await store.addProduct(
        const InventoryProductItem(
          code: 'P001',
          name: 'Sugar 1Kg',
          category: 'Food',
          purchasePrice: 2500,
          sellingPrice: 3200,
          stockCount: 10,
          stockState: InventoryStockState.inStock,
          artType: ProductArtType.coke,
          unit: 'Kg',
        ),
      );
      await store.addProduct(
        const InventoryProductItem(
          code: 'P002',
          name: 'Cooking Oil',
          category: 'Food',
          purchasePrice: 4000,
          sellingPrice: 5000,
          stockCount: 5,
          stockState: InventoryStockState.lowStock,
          artType: ProductArtType.coke,
          unit: 'L',
        ),
      );
    });
    addTearDown(() async {
      store.dispose();
      await db.close();
    });
    return store;
  }

  testWidgets(
    'Single-screen Excel POS shows all columns on mobile without scrolling and adds items in 1 tap to bottom Charge button',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final store = await createSeededStore(tester);
      await tester.runAsync(() async {
        await store.updateProfile(
          store.profile.copyWith(
            storeName: 'Azmur',
            ownerName: 'Mudrick',
          ),
        );
      });
      await tester.pumpWidget(wrap(store, const SquareSimpleSheetScreen()));
      await tester.pumpAndSettle();

      // Single screen with zero 5-tab navigation clutter, mode switchers, or store/owner name header clutter
      expect(find.byType(SquareSimpleSheetScreen), findsOneWidget);
      expect(find.text('Transactions'), findsNothing);
      expect(find.text('Switch to Full POS Mode'), findsNothing);
      expect(find.text('Default Store'), findsNothing);
      expect(find.text('Azmur'), findsNothing);
      expect(find.text('Mudrick'), findsNothing);

      // No top KPI summary cards or quick sale button cluttering the Excel POS screen
      expect(find.text('Today Sales'), findsNothing);
      expect(find.text('Today Profit'), findsNothing);
      expect(find.byIcon(Icons.dialpad_rounded), findsNothing);

      // Every requested Excel column fits visibly on mobile at once
      expect(find.text('Add item'), findsOneWidget);

      // Top bar keeps hamburger menu on the left and Reports on the right;
      // Search item drops down aligned on the same row as Add item
      final menuRect = tester.getRect(find.byTooltip('Menu & Settings'));
      final reportsRect = tester.getRect(
        find.ancestor(
          of: find.text('Reports'),
          matching: find.byType(Material),
        ).first,
      );
      final searchRect = tester.getRect(find.byType(SqSearchField));
      final addRect = tester.getRect(
        find.ancestor(
          of: find.text('Add item'),
          matching: find.byType(Material),
        ).first,
      );
      expect(menuRect.left, lessThan(reportsRect.left));
      expect((menuRect.center.dy - reportsRect.center.dy).abs(), lessThan(2));
      expect(searchRect.top, greaterThanOrEqualTo(menuRect.bottom));
      expect((searchRect.center.dy - addRect.center.dy).abs(), lessThan(2));
      expect(searchRect.right, lessThanOrEqualTo(addRect.left));

      expect(find.text('ITEM NAME'), findsOneWidget);
      expect(find.text('BUY'), findsOneWidget);
      expect(find.text('SELL'), findsOneWidget);
      expect(find.text('PROFIT'), findsOneWidget);
      expect(find.text('UNIT'), findsOneWidget);
      expect(find.text('EDIT'), findsOneWidget);

      expect(find.text('Sugar 1Kg'), findsOneWidget);
      expect(find.text('2,500'), findsOneWidget);
      expect(find.text('3,200'), findsOneWidget);
      expect(find.text('+700'), findsOneWidget);
      expect(find.text('10 Kg'), findsOneWidget);

      // Bottom Charge button starts at TSh 0
      expect(find.text('Charge TSh 0'), findsOneWidget);

      // 1-tap row directly adds to sale & updates bottom Charge button (no popup!)
      await tester.tap(find.text('Sugar 1Kg'));
      await tester.pumpAndSettle();
      expect(find.text('×1'), findsOneWidget);
      expect(find.text('9 Kg'), findsOneWidget);
      expect(find.text('Charge TSh 3,200'), findsOneWidget);

      // Tap again -> ×2 and Charge TSh 6,400
      await tester.tap(find.text('Sugar 1Kg'));
      await tester.pumpAndSettle();
      expect(find.text('×2'), findsOneWidget);
      expect(find.text('8 Kg'), findsOneWidget);
      expect(find.text('Charge TSh 6,400'), findsOneWidget);

      // Tap bottom Charge button -> Tender -> Pay exact cash
      await tester.tap(find.text('Charge TSh 6,400'));
      await tester.pumpAndSettle();
      expect(find.byType(SquareTenderScreen), findsOneWidget);

      await tester.tap(find.textContaining('Pay exact cash'));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 150)),
      );
      await tester.pumpAndSettle();

      // Return to root Excel sheet via New Sale
      await tester.tap(find.text('New Sale'));
      await tester.pumpAndSettle();

      final sugar = store.inventory.firstWhere((i) => i.code == 'P001');
      expect(sugar.stockCount, 8);
      expect(find.text('8 Kg'), findsOneWidget);

      // Switch to Today Sales sheet right on the same screen
      await tester.tap(find.text('Today Sales (1)'));
      await tester.pumpAndSettle();
      expect(find.text('Sugar 1Kg × 2'), findsOneWidget);

      // Reports screen shows Total sales, Profit, Products (not Refunds/Discounts/Gross sales)
      await tester.tap(find.text('Reports'));
      await tester.pumpAndSettle();
      expect(find.text('Total sales'), findsOneWidget);
      expect(find.text('Profit'), findsOneWidget);
      expect(find.text('Products'), findsOneWidget);
      expect(find.text('Expenses'), findsOneWidget);
      expect(find.text('TSh 6,400'), findsWidgets);
      expect(find.text('TSh 1,400'), findsOneWidget);
      expect(find.text('Gross sales'), findsNothing);
      expect(find.text('Refunds'), findsNothing);
      expect(find.text('Discounts'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Edit column button opens SquareItemEditorScreen directly without interfering with 1-tap selling, and Menu keeps Reports, Settings & Store Tools accessible',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final store = await createSeededStore(tester);
      await tester.pumpWidget(wrap(store, const SquareSimpleSheetScreen()));
      await tester.pumpAndSettle();

      // Tapping row's Edit button opens SquareItemEditorScreen directly (no cryptic dots)
      await tester.tap(find.text('Edit').first);
      await tester.pumpAndSettle();
      expect(find.byType(SquareItemEditorScreen), findsOneWidget);
      expect(find.text('Edit item'), findsOneWidget);
      await tester.tap(find.byIcon(SqIcons.close));
      await tester.pumpAndSettle();
      expect(find.byType(SquareSimpleSheetScreen), findsOneWidget);

      // Long-pressing row still opens SquareSimpleItemOptionsSheet (Add / Edit / Adjust Stock)
      await tester.longPress(find.text('Sugar 1Kg'));
      await tester.pumpAndSettle();
      expect(find.byType(SquareSimpleItemOptionsSheet), findsOneWidget);
      expect(find.text('Edit item & price'), findsOneWidget);
      expect(find.text('Adjust stock'), findsOneWidget);
      Navigator.of(
        tester.element(find.byType(SquareSimpleItemOptionsSheet)),
      ).pop();
      await tester.pumpAndSettle();

      // Reports button opens SquareReportsScreen with back button
      await tester.tap(find.text('Reports'));
      await tester.pumpAndSettle();
      expect(find.byType(SquareReportsScreen), findsOneWidget);
      await tester.tap(find.byIcon(SqIcons.back));
      await tester.pumpAndSettle();
      expect(find.byType(SquareSimpleSheetScreen), findsOneWidget);

      // Hamburger menu opens the full More screen in one tap
      await tester.tap(find.byTooltip('Menu & Settings'));
      await tester.pumpAndSettle();
      expect(find.byType(SquareMoreScreen), findsOneWidget);
      expect(find.text('Switch to Full POS Mode'), findsNothing);
      expect(find.text('Online Store'), findsNothing);
      expect(find.text('Drawer closed'), findsNothing);
      expect(find.textContaining('Shift open'), findsNothing);
      expect(find.text('Setup Guide'), findsNothing);
      expect(find.text('All Sales & Receipts'), findsNothing);

      // More screen keeps direct access to Settings

      await tester.scrollUntilVisible(
        find.text('Settings'),
        200,
        scrollable: find.descendant(
          of: find.byType(SquareMoreScreen),
          matching: find.byType(Scrollable),
        ).first,
      );
      await tester.tap(find.text('Settings'));
      await tester.pumpAndSettle();
      expect(find.byType(SquareSettingsScreen), findsOneWidget);
      expect(find.text('Business Profile'), findsOneWidget);
      expect(find.text('Locations'), findsOneWidget);
      expect(find.text('App Preferences'), findsOneWidget);
      expect(find.text('Security & Audit'), findsOneWidget);
      expect(find.text('Online Store & Availability'), findsNothing);
      expect(find.text('Register & Checkout'), findsNothing);
      expect(find.text('Receipts & Printer'), findsNothing);
      expect(find.text('Taxes'), findsNothing);
      expect(find.text('Data & backup'), findsNothing);
      await tester.tap(find.byIcon(SqIcons.back));
      await tester.pumpAndSettle();
      expect(find.byType(SquareMoreScreen), findsOneWidget);

      await tester.tap(find.byIcon(SqIcons.back));
      await tester.pumpAndSettle();

      expect(find.byType(SquareSimpleSheetScreen), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Single-screen POS supports multi-item basket, wide tablet columns, and Kiswahili labels',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(800, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final store = await createSeededStore(tester);
      await tester.runAsync(() => store.setLanguageCode('sw'));

      await tester.pumpWidget(wrap(store, const SquareSimpleSheetScreen()));
      await tester.pumpAndSettle();

      // Wide Excel columns in Kiswahili
      expect(find.text('Ongeza bidhaa'), findsOneWidget);
      expect(find.text('BIDHAA'), findsOneWidget);
      expect(find.text('NUNUA'), findsOneWidget);
      expect(find.text('UZA'), findsOneWidget);
      expect(find.text('FAIDA'), findsOneWidget);
      expect(find.text('KIPIMO'), findsOneWidget);
      expect(find.text('STOO'), findsOneWidget);
      expect(find.text('BADILI'), findsOneWidget);

      // 1-tap add Sugar & Oil directly to bottom Lipa button
      await tester.tap(find.text('Sugar 1Kg'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cooking Oil'));
      await tester.pumpAndSettle();
      expect(store.cartCount, 2);
      expect(find.text('Kagua mauzo'), findsOneWidget);
      expect(find.text('Lipa TSh 8,200'), findsOneWidget);

      // Tap bottom Lipa button -> opens SquareTenderScreen
      await tester.tap(find.text('Lipa TSh 8,200'));
      await tester.pumpAndSettle();
      expect(find.byType(SquareTenderScreen), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Review sale uses Save cart and auto-saves immediately without extra prompt fields',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final store = await createSeededStore(tester);
      await tester.pumpWidget(wrap(store, const SquareSimpleSheetScreen()));
      await tester.pumpAndSettle();

      // Add item -> Review sale -> Save cart
      await tester.tap(find.text('Sugar 1Kg'));
      await tester.pumpAndSettle();
      expect(find.text('Charge TSh 3,200'), findsOneWidget);

      await tester.tap(find.text('Review sale'));
      await tester.pumpAndSettle();
      expect(find.byType(SquareReviewSaleSheet), findsOneWidget);
      expect(find.text('Save basket'), findsNothing);
      expect(find.text('Save cart'), findsOneWidget);

      // Clicking Save cart saves automatically with zero Table/Note prompt
      await tester.tap(find.text('Save cart'));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pumpAndSettle();

      expect(find.text('Save open ticket'), findsNothing);
      expect(find.text('TICKET NAME / TABLE'), findsNothing);
      expect(find.text('NOTE (OPTIONAL)'), findsNothing);
      expect(find.byType(SquareReviewSaleSheet), findsNothing);
      expect(store.cartItems, isEmpty);
      expect(store.suspendedSales.length, 1);
      expect(find.text('Saved (1)'), findsOneWidget);

      // Saved cart can be reopened and resumed in 1 tap
      await tester.tap(find.text('Saved (1)'));
      await tester.pumpAndSettle();
      expect(find.byType(SquareSavedBasketsSheet), findsOneWidget);
      expect(find.text('Saved carts (1)'), findsOneWidget);

      await tester.tap(find.text(store.suspendedSales.first.id));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pumpAndSettle();
      expect(store.cartItems.length, 1);
      expect(find.text('Charge TSh 3,200'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Excel POS enforces large readable item fonts, 44dp targets, and renders cleanly at 1.4x accessibility font scale',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final store = await createSeededStore(tester);
      await tester.pumpWidget(
        ChangeNotifierProvider<PosLocalStore>.value(
          value: store,
          child: MaterialApp(
            theme: buildSquareTheme(),
            home: Builder(
              builder: (context) => MediaQuery(
                data: MediaQuery.of(context).copyWith(
                  textScaler: const TextScaler.linear(1.4),
                ),
                child: const SquareSimpleSheetScreen(),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final itemText = tester.widget<Text>(find.text('Sugar 1Kg'));
      expect(itemText.style?.fontSize, greaterThanOrEqualTo(15));

      final sellText = tester.widget<Text>(find.text('3,200'));
      expect(sellText.style?.fontSize, greaterThanOrEqualTo(14.5));

      final menuSize = tester.getSize(find.byTooltip('Menu & Settings'));
      expect(menuSize.height, greaterThanOrEqualTo(44));
      expect(tester.takeException(), isNull);
    },
  );
}
