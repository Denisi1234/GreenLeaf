import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:aza_pos/app.dart';
import 'package:aza_pos/service/expense_model.dart';
import 'package:aza_pos/square_pos/auth/square_login_screen.dart';
import 'package:aza_pos/service/pos_local_store.dart';
import 'package:aza_pos/service/pos_order_models.dart';
import 'package:aza_pos/service/register_shift_model.dart';
import 'package:aza_pos/square_pos/checkout/square_catalog_views.dart';
import 'package:aza_pos/square_pos/checkout/square_review_sale_sheet.dart';
import 'package:aza_pos/square_pos/items/square_item_editor_screen.dart';
import 'package:aza_pos/square_pos/transactions/square_transactions_screen.dart';
import 'package:aza_pos/service/receipt_settings.dart';
import 'package:aza_pos/service/report_pdf/report_pdf_layout.dart';
import 'package:aza_pos/service/tax_settings.dart';
import 'package:aza_pos/square_pos/core/square_core.dart';
import 'package:aza_pos/square_pos/checkout/square_barcode_sheet.dart';
import 'package:aza_pos/square_pos/payment/square_tender_screen.dart';
import 'package:aza_pos/square_pos/receipt/square_receipt_screen.dart';
import 'package:aza_pos/square_pos/reports/square_reports_screen.dart';
import 'package:aza_pos/square_pos/reports/square_sales_analytics.dart';
import 'package:aza_pos/square_pos/settings/square_data_settings_screen.dart';
import 'package:aza_pos/square_pos/customers/square_customer_detail_screen.dart';
import 'package:aza_pos/square_pos/customers/square_customer_form_screen.dart';
import 'package:aza_pos/square_pos/customers/square_customers_screen.dart';
import 'package:aza_pos/square_pos/more/square_accounting_pages.dart';
import 'package:aza_pos/square_pos/more/square_accounting_screen.dart';
import 'package:aza_pos/square_pos/more/square_cash_drawer_screen.dart';
import 'package:aza_pos/square_pos/more/square_expenses_screen.dart';
import 'package:aza_pos/square_pos/more/square_more_screen.dart';
import 'package:aza_pos/square_pos/more/square_receiving_screen.dart';
import 'package:aza_pos/square_pos/more/square_suppliers_screen.dart';
import 'package:aza_pos/square_pos/more/square_team_screen.dart';
import 'package:aza_pos/square_pos/reports/square_reports_hub_screen.dart';
import 'package:aza_pos/square_pos/settings/square_activity_log_screen.dart';
import 'package:aza_pos/square_pos/settings/square_app_preferences_screen.dart';
import 'package:aza_pos/square_pos/settings/square_business_profile_screen.dart';
import 'package:aza_pos/square_pos/settings/square_change_password_screen.dart';
import 'package:aza_pos/square_pos/settings/square_locations_screen.dart';
import 'package:aza_pos/square_pos/settings/square_receipt_settings_screen.dart';
import 'package:aza_pos/square_pos/settings/square_register_settings_screen.dart';
import 'package:aza_pos/square_pos/settings/square_security_settings_screen.dart';
import 'package:aza_pos/square_pos/settings/square_settings_screen.dart';
import 'package:aza_pos/square_pos/settings/square_tax_settings_screen.dart';
import 'package:aza_pos/square_pos/shell/square_app_shell.dart';
import 'package:aza_pos/ui/models/customer_data.dart';
import 'package:aza_pos/ui/models/product_item.dart';
import 'package:aza_pos/ui/receipt/receipt_document.dart';
import 'package:aza_pos/ui/receipt/receipt_pdf_service.dart';
import 'package:aza_pos/ui/reports/pos_report_data.dart';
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

  testWidgets('SquareAppShell switches across all 5 monochrome tabs cleanly', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final store = PosLocalStore();
    addTearDown(store.dispose);

    await tester.pumpWidget(wrap(store, const SquareAppShell()));
    await tester.pumpAndSettle();

    expect(find.text('Checkout'), findsOneWidget);
    expect(find.text('Transactions'), findsOneWidget);
    expect(find.text('Items'), findsOneWidget);
    expect(find.text('Reports'), findsOneWidget);
    expect(find.text('More'), findsOneWidget);

    for (final tab in [
      'Transactions',
      'Items',
      'Reports',
      'More',
      'Checkout',
    ]) {
      await tester.tap(find.text(tab).last);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: 'Tab $tab threw error');
    }
  });

  testWidgets('Register keeps keypad input across resizing and charges it once', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1280, 800);
    addTearDown(tester.view.reset);
    final store = PosLocalStore();
    addTearDown(store.dispose);
    await tester.pumpWidget(wrap(store, const SquareAppShell()));
    await tester.pumpAndSettle();
    expect(find.text('Current sale (0)'), findsOneWidget);
    // Checkout opens Library by default; switch to Keypad for custom amount entry.
    expect(find.text('Search items or barcode'), findsOneWidget);
    await tester.tap(find.text('Keypad'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('5'));
    await tester.pump();
    expect(find.text('Keypad amount'), findsOneWidget);
    tester.view.physicalSize = const Size(390, 844);
    await tester.pumpAndSettle();
    expect(find.text('Current sale (0)'), findsNothing);
    tester.view.physicalSize = const Size(1280, 800);
    await tester.pumpAndSettle();
    expect(find.text('Keypad amount'), findsOneWidget);
    await tester.tap(find.textContaining('Charge '));
    await tester.pumpAndSettle();
    expect(find.byType(SquareTenderScreen), findsOneWidget);
    expect(store.cartTotal, 5);
    expect(store.cartItems, hasLength(1));
    expect(tester.takeException(), isNull);
  });

  testWidgets('Manual scanner trims HID input and completes on Enter', (
    tester,
  ) async {
    final store = PosLocalStore();
    addTearDown(store.dispose);
    String? result;
    await tester.pumpWidget(
      wrap(
        store,
        Builder(
          builder: (context) {
            return Scaffold(
              body: TextButton(
                child: const Text('Scan'),
                onPressed: () async {
                  result = await SquareBarcodeSheet.show(context);
                },
              ),
            );
          },
        ),
      ),
    );
    await tester.tap(find.text('Scan'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '  012345  ');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(result, '012345');
    expect(find.byType(SquareBarcodeSheet), findsNothing);
  });

  testWidgets(
    'Favorites only shows pinned items and catalog views share the sale',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 844);
      addTearDown(tester.view.reset);
      final db = MemoryPosLocalDatabase();
      final store = PosLocalStore(database: db);
      addTearDown(() async {
        store.dispose();
        await db.close();
      });
      await tester.runAsync(() async {
        for (final name in ['Coffee', 'Milk']) {
          await store.addProduct(
            InventoryProductItem(
              name: name,
              code: name,
              category: 'Drinks',
              purchasePrice: 500,
              sellingPrice: 1200,
              stockCount: 2,
              stockState: InventoryStockState.inStock,
              artType: ProductArtType.coke,
            ),
          );
        }
      });
      await tester.pumpWidget(wrap(store, const SquareAppShell()));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Favorites'));
      await tester.pumpAndSettle();
      expect(find.text('No favorites yet'), findsOneWidget);
      await tester.tap(find.text('Browse items'));
      await tester.pumpAndSettle();
      final catalogCoffee = find.descendant(
        of: find.byType(RegisterCatalog),
        matching: find.text('Coffee'),
      );
      await tester.longPress(catalogCoffee);
      await tester.pumpAndSettle();
      expect(store.cartItems, isEmpty);

      await tester.tap(find.text('Favorites'));
      await tester.pumpAndSettle();
      expect(find.text('Coffee'), findsOneWidget);
      expect(find.text('Milk'), findsNothing);
      await tester.enterText(find.byType(TextField).first, 'Milk');
      await tester.pumpAndSettle();
      expect(find.text('No matching items'), findsOneWidget);
      await tester.tap(find.text('Clear filters'));
      await tester.pumpAndSettle();
      await tester.runAsync(() => tester.tap(find.text('Coffee')));
      await tester.pumpAndSettle();
      expect(store.cartCount, 1);

      tester.view.physicalSize = const Size(1280, 800);
      await tester.pumpAndSettle();
      expect(find.text('Current sale (1)'), findsOneWidget);
      await tester.tap(find.byTooltip('Show list'));
      await tester.pumpAndSettle();
      await tester.longPress(catalogCoffee);
      await tester.pumpAndSettle();
      expect(find.text('No favorites yet'), findsOneWidget);
      expect(store.cartCount, 1);
      expect(tester.takeException(), isNull);
    },
  );

  final screens = <String, Widget Function()>{
    'SquareReportsHubScreen': () => const SquareReportsHubScreen(),
    'SquareDataSettingsScreen': () => const SquareDataSettingsScreen(),
    'SquareSettingsScreen': () => const SquareSettingsScreen(),
    'SquareBusinessProfileScreen': () => const SquareBusinessProfileScreen(),
    'SquareReceiptSettingsScreen': () => const SquareReceiptSettingsScreen(),
    'SquareTaxSettingsScreen': () => const SquareTaxSettingsScreen(),
    'SquareLocationsScreen': () => const SquareLocationsScreen(),
    'SquareChangePasswordScreen': () => const SquareChangePasswordScreen(),
    'SquareActivityLogScreen': () => const SquareActivityLogScreen(),
    'SquareCustomersScreen': () => const SquareCustomersScreen(),
    'SquareExpensesScreen': () => const SquareExpensesScreen(),
    'SquareCashDrawerScreen': () => const SquareCashDrawerScreen(),
    'SquareSuppliersScreen': () => const SquareSuppliersScreen(),
    'SquareReceivingHistoryScreen': () => const SquareReceivingHistoryScreen(),
    'SquareTeamScreen': () => const SquareTeamScreen(),
    'SquareAccountingScreen': () => const SquareAccountingScreen(),
    'SquareChartOfAccountsScreen': () => const SquareChartOfAccountsScreen(),
    'SquareJournalEntryScreen': () => const SquareJournalEntryScreen(),
    'SquareFixedAssetsScreen': () => const SquareFixedAssetsScreen(),
    'SquareBankReconciliationScreen': () =>
        const SquareBankReconciliationScreen(),
    'SquareSupportScreen': () => const SquareSupportScreen(),
  };

  for (final entry in screens.entries) {
    testWidgets('${entry.key} renders on 390x844 phone without overflow', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final store = PosLocalStore();
      addTearDown(store.dispose);

      await tester.pumpWidget(wrap(store, entry.value()));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets(
    'SquareReportsScreen matches real Square 1D/1W/1M/3M/1Y sales layout and opens export sheet',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final store = PosLocalStore();
      addTearDown(store.dispose);

      await tester.pumpWidget(wrap(store, const SquareReportsScreen()));
      await tester.pumpAndSettle();

      // Header title "Sales" + SALES OVERVIEW KPI label "Sales"
      expect(find.text('Sales'), findsNWidgets(2));
      expect(find.text('SALES OVERVIEW'), findsOneWidget);
      for (final tab in const ['1D', '1W', '1M', '3M', '1Y']) {
        expect(find.text(tab), findsOneWidget);
      }

      // Switch timeframe tabs and verify zero errors
      for (final tab in const ['1W', '1M', '3M', '1Y', '1D']) {
        await tester.tap(find.text(tab));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }

      // Scroll down to verify the REPORTS section keeps only the All Reports link
      await tester.drag(find.byType(ListView).first, const Offset(0, -450));
      await tester.pumpAndSettle();
      expect(find.text('REPORTS'), findsOneWidget);
      expect(find.text('All Reports'), findsOneWidget);
      expect(find.text('Sales Summary'), findsNothing);
      expect(find.text('Item Sales'), findsNothing);
      expect(find.text('Cash Drawers'), findsNothing);
      expect(find.text('Profit & Loss'), findsNothing);
      expect(find.text('Insights & Forecast'), findsNothing);
      expect(find.text('FORECAST & OUTLOOK'), findsNothing);

      // Open Print / Export sheet via top-right share circle button
      await tester.tap(find.byIcon(SqIcons.share));
      await tester.pumpAndSettle();
      expect(find.text('Print Sales Summary PDF'), findsOneWidget);
      expect(find.text('Share Sales Summary PDF'), findsOneWidget);
      expect(find.text('Share Sales Intelligence PDF'), findsNothing);
      expect(find.text('Export Sales CSV'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'SquareReceiptScreen animates SqAnimatedCheckmark cleanly on 390x844 phone',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final store = PosLocalStore();
      addTearDown(store.dispose);

      final order = CompletedOrder(
        id: 'RCP-9001',
        dateTime: DateTime.now().toIso8601String(),
        date: '2026-12-06',
        time: '14:30',
        total: 15500,
        status: 'Completed',
        cashierName: 'Amina',
        register: 'POS-01',
        paymentMethod: 'Cash',
        cashTendered: 20000,
        changeDue: 4500,
        lines: const [
          OrderLine(
            itemCode: 'P001',
            itemCategory: 'Drinks',
            itemName: 'Latte',
            itemSize: 'Regular',
            quantity: 2,
            unit: 'Pcs',
            unitPrice: '7750',
            unitPriceValue: 7750,
            artType: ProductArtType.coke,
            imagePath: null,
          ),
        ],
      );

      await tester.pumpWidget(wrap(store, SquareReceiptScreen(order: order)));
      await tester.pump(const Duration(milliseconds: 250));
      await tester.pumpAndSettle();

      expect(find.byType(SqAnimatedCheckmark), findsOneWidget);
      expect(find.text('Print Receipt'), findsOneWidget);
      expect(find.text('View / Share Receipt'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  test(
    'Square monochrome PDF engines build valid PDF bytes for receipts, tables, and Sales Summary',
    () async {
      final now = DateTime(2026, 12, 6, 13, 15);
      final sampleOrder = CompletedOrder(
        id: 'RCP-1042',
        dateTime: now.toIso8601String(),
        date: '2026-12-06',
        time: '13:15',
        total: 24000,
        status: 'Completed',
        cashierName: 'Juma',
        register: 'POS-01',
        paymentMethod: 'Cash',
        cashTendered: 30000,
        changeDue: 6000,
        discountAmount: 1000,
        discountLabel: 'Promo',
        lines: const [
          OrderLine(
            itemCode: 'P001',
            itemCategory: 'Coffee',
            itemName: 'Cappuccino',
            itemSize: 'Large',
            quantity: 2,
            unit: 'Pcs',
            unitPrice: '12500',
            unitPriceValue: 12500,
            artType: ProductArtType.coke,
            imagePath: null,
          ),
        ],
      );

      // 1. Monochrome Receipt PDF
      final receiptBytes = await ReceiptPdfService.buildReceiptBytes(
        ReceiptDocument(
          order: sampleOrder,
          languageCode: 'en',
          storeName: 'Kariakoo Roasters',
          storeAddress: 'Dar es Salaam',
          storePhone: '+255 700 000 111',
          storeTaxId: '123-456-789',
          currency: 'TSh',
          settings: const ReceiptSettings(footer: 'Thank you for visiting!'),
        ),
      );
      expect(receiptBytes.length, greaterThan(500));
      expect(String.fromCharCodes(receiptBytes.take(5)), '%PDF-');

      // 2. Monochrome Report Table PDF
      final pdfCtx = ReportPdfContext(
        businessName: 'Kariakoo Roasters',
        preparedBy: 'Juma',
        currency: 'TSh',
        period: 'Dec 6, 2026',
        generatedAt: now,
      );
      final tableBytes = await ReportPdfLayout.tableDocument(
        title: 'Items Report',
        context: pdfCtx,
        table: const ReportTable(
          [
            ReportColumn('Item'),
            ReportColumn('Qty'),
            ReportColumn('Net Sales', money: true),
          ],
          [
            ['Cappuccino', 2, 24000],
          ],
        ),
        summary: const [MapEntry('Total', 'TSh 24,000')],
      );
      expect(tableBytes.length, greaterThan(500));
      expect(String.fromCharCodes(tableBytes.take(5)), '%PDF-');

      // 3. Monochrome Square Sales Summary PDF
      const tax = TaxSettings(enabled: true, ratePercent: 18);
      final snapshot = SquareSalesSnapshot.compute(
        orders: [sampleOrder],
        taxSettings: tax,
        range: SqSalesRange.d1,
        languageCode: 'en',
        anchorDate: now,
      );
      expect(snapshot.grossSales.current, 25000);
      expect(snapshot.discounts.current, 1000);
      expect(snapshot.netSales.current, 24000);
      expect(snapshot.paymentMix, hasLength(1));
      expect(snapshot.topItems, hasLength(1));

      final salesPdfBytes = await SquareSalesPdfBuilder.buildSalesSummaryPdf(
        snapshot: snapshot,
        pdfContext: pdfCtx,
        currency: 'TSh',
        taxSettings: tax,
      );
      expect(salesPdfBytes.length, greaterThan(500));
      expect(String.fromCharCodes(salesPdfBytes.take(5)), '%PDF-');
    },
  );

  test(
    'SquareSalesSnapshot handles reversed discounts, filters, expenses, and tax split accurately',
    () {
      final now = DateTime(2026, 12, 6, 14, 0);
      final orders = [
        CompletedOrder(
          id: 'O-1',
          dateTime: now.toIso8601String(),
          date: '2026-12-06',
          time: '14:00',
          total: 20000,
          status: 'Completed',
          cashierName: 'Juma',
          register: 'POS-01',
          paymentMethod: 'Cash',
          cashTendered: 20000,
          changeDue: 0,
          discountAmount: 2000,
          lines: const [
            OrderLine(
              itemCode: 'TAX-1',
              itemCategory: 'Coffee',
              itemName: 'Latte',
              itemSize: '1',
              quantity: 2,
              unitPrice: '11000',
              unitPriceValue: 11000,
              unitCost: 4000,
              artType: ProductArtType.coke,
              imagePath: null,
            ),
          ],
        ),
        CompletedOrder(
          id: 'O-2',
          dateTime: now.toIso8601String(),
          date: '2026-12-06',
          time: '14:15',
          total: 5000,
          status: 'Voided',
          cashierName: 'Asha',
          register: 'POS-02',
          paymentMethod: 'Cash',
          cashTendered: 5000,
          changeDue: 0,
          discountAmount: 500,
          lines: const [],
        ),
      ];
      final expenses = [
        Expense(
          title: 'Milk',
          amount: 3000,
          category: 'Supplies',
          paymentMethod: 'Cash',
          date: now,
          createdAt: now.toIso8601String(),
          updatedAt: now.toIso8601String(),
        ),
      ];
      const inventory = [
        InventoryProductItem(
          code: 'TAX-1',
          name: 'Latte',
          category: 'Coffee',
          purchasePrice: 4000,
          sellingPrice: 11000,
          stockCount: 2,
          stockState: InventoryStockState.lowStock,
          artType: ProductArtType.coke,
        ),
      ];
      const tax = TaxSettings(enabled: true, ratePercent: 18);

      final allSnap = SquareSalesSnapshot.compute(
        orders: orders,
        taxSettings: tax,
        range: SqSalesRange.d1,
        languageCode: 'en',
        anchorDate: now,
        groupByDay: true,
        expenses: expenses,
        inventory: inventory,
      );
      expect(allSnap.grossSales.current, 27000);
      expect(allSnap.refunds.current, 5000);
      expect(allSnap.discounts.current, 2000);
      expect(allSnap.netSales.current, 20000);
      expect(allSnap.expenses.current, 3000);
      expect(allSnap.hasCompleteCost, isTrue);
      expect(allSnap.costOfGoods, 8000);
      expect(allSnap.grossProfit, 12000);
      expect(allSnap.netProfit, 9000);
      expect(allSnap.lowStockCount, 1);
      expect(allSnap.availableStaff, ['Asha', 'Juma']);
      expect(allSnap.availableRegisters, ['POS-01', 'POS-02']);
      expect(allSnap.buckets, hasLength(1));

      final staffSnap = SquareSalesSnapshot.compute(
        orders: orders,
        taxSettings: tax,
        range: SqSalesRange.d1,
        languageCode: 'en',
        anchorDate: now,
        staffFilter: 'Juma',
      );
      expect(staffSnap.refunds.current, 0);
      expect(staffSnap.netSales.current, 20000);
    },
  );

  testWidgets(
    'Keypad backspace, Review Sale actions, Cash Drawer denomination counter & Transactions date presets work cleanly',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final store = PosLocalStore();
      addTearDown(store.dispose);

      // 1. Keypad backspace test + Review sale sheet customer/discount
      await tester.pumpWidget(wrap(store, const SquareAppShell()));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Keypad'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('5'));
      await tester.pump();
      await tester.tap(find.text('0'));
      await tester.pump();
      expect(find.byIcon(Icons.backspace_outlined), findsOneWidget);
      await tester.tap(find.byIcon(Icons.backspace_outlined));
      await tester.pump();
      await tester.tap(find.text('+'));
      await tester.pumpAndSettle();
      expect(store.cartTotal, 5);

      await tester.tap(find.text('Review sale'));
      await tester.pumpAndSettle();
      expect(find.byType(SquareReviewSaleSheet), findsOneWidget);
      expect(find.text('Add a customer'), findsOneWidget);
      expect(find.text('Apply discount'), findsOneWidget);
      Navigator.of(tester.element(find.byType(SquareReviewSaleSheet))).pop();
      await tester.pumpAndSettle();

      // 2. Transactions defaults to Today filter and switches to other date presets cleanly
      await tester.pumpWidget(wrap(store, const SquareTransactionsScreen()));
      await tester.pumpAndSettle();
      expect(
        tester.widget<Text>(find.text('Today')).style?.color,
        SqColors.onPrimary,
      );
      expect(find.text('No transactions today'), findsOneWidget);
      await tester.tap(find.byTooltip('Date'));
      await tester.pumpAndSettle();
      expect(find.text('All dates'), findsOneWidget);
      expect(find.text('Yesterday'), findsOneWidget);
      await tester.tap(
        find.widgetWithText(CheckedPopupMenuItem<String>, 'Last 7 days'),
      );
      await tester.pumpAndSettle();
      expect(find.text('Last 7 days'), findsOneWidget);
      expect(find.text('Yesterday'), findsNothing);

      // 3. Cash Drawer shift + denomination counter
      final db = MemoryPosLocalDatabase();
      final shiftStore = PosLocalStore(database: db);
      addTearDown(() async {
        shiftStore.dispose();
        await db.close();
      });
      await shiftStore.startShift(
        register: 'POS-01',
        openedBy: 'Cashier',
        openingFloat: 10000,
      );
      await tester.pumpWidget(wrap(shiftStore, const SquareCashDrawerScreen()));
      await tester.pumpAndSettle();
      expect(find.byTooltip('Shift Z-Report PDF'), findsOneWidget);
      await tester.tap(find.text('End shift'));
      await tester.pumpAndSettle();
      expect(find.text('Count by bills & coins'), findsOneWidget);
      await tester.tap(find.text('Count by bills & coins'));
      await tester.pumpAndSettle();
      expect(find.text('TSh 50,000'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  test(
    'Square POS maturity engine: custom keypad checkout, soft-refund w/ restock choice, split cash/credit accounting, tax-exempt & PIN cashier switch',
    () async {
      final db = MemoryPosLocalDatabase();
      final store = PosLocalStore(database: db);
      addTearDown(() async {
        store.dispose();
        await db.close();
      });

      await store.addProduct(
        const InventoryProductItem(
          code: 'P001',
          name: 'Coffee',
          category: 'Drinks',
          purchasePrice: 2000,
          sellingPrice: 5000,
          stockCount: 10,
          stockState: InventoryStockState.inStock,
          artType: ProductArtType.coke,
        ),
      );
      await store.addProduct(
        const InventoryProductItem(
          code: 'P002',
          name: 'Fresh Milk',
          category: 'Dairy',
          purchasePrice: 1500,
          sellingPrice: 3000,
          stockCount: 10,
          stockState: InventoryStockState.inStock,
          artType: ProductArtType.coke,
          categoryData: {'taxExempt': true},
        ),
      );

      // 1. Custom keypad item completes without throwing StateError
      const customItem = ProductItem(
        'Delivery fee',
        '',
        '4000',
        ProductArtType.coke,
        code: 'CUSTOM-1001',
        category: 'Custom',
        customPrice: 4000,
      );
      final customOrder = await store.completeCashSale(
        items: [OrderLineItem(product: customItem, quantity: 1)],
        cashTendered: 5000,
        cashierName: 'Owner',
        registerName: 'Register 1',
      );
      expect(customOrder.total, 4000);
      expect(customOrder.changeDue, 1000);

      // 2. Split payment accounting (Cash + Mobile Money + Credit)
      final shift = await store.startShift(
        register: 'Register 1',
        openedBy: 'Owner',
        openingFloat: 10000,
      );
      final coffee = store.products.firstWhere((p) => p.code == 'P001');
      final splitOrder = await store.completeCashSale(
        items: [OrderLineItem(product: coffee, quantity: 3)],
        cashTendered: 6000,
        cashierName: 'Owner',
        registerName: 'Register 1',
        customerName: 'Asha',
        paymentMethod:
            'Split: Cash (TSh 6,000) + Credit (TSh 4,000) + Mobile Money (TSh 5,000)',
      );
      expect(splitOrder.total, 15000);
      expect(store.customerByName('Asha')?.debitBalance, 4000);
      final cashUp = store.cashUpFor(shift!);
      // Only the 6,000 cash slice of splitOrder counts toward shift cash sales!
      expect(cashUp.cashSales, 6000);

      // 3. Soft refund marks status='Refunded', respects restock: false, reverses split credit, and excludes from cashSales
      await store.voidOrder(
        splitOrder.id,
        reason: 'Damaged item',
        restock: false,
      );
      final refunded = store.orders.firstWhere((o) => o.id == splitOrder.id);
      expect(refunded.status, 'Refunded');
      expect(refunded.isReversed, isTrue);
      // Stock stayed at 7 because restock=false
      expect(store.inventory.firstWhere((i) => i.code == 'P001').stockCount, 7);
      // Customer credit reversed cleanly back to 0
      expect(store.customerByName('Asha')?.debitBalance, 0);
      expect(store.cashUpFor(shift).cashSales, 0);

      // Double-voiding is a safe no-op
      await store.voidOrder(splitOrder.id, restock: true);
      expect(store.inventory.firstWhere((i) => i.code == 'P001').stockCount, 7);

      // 4. Exclusive tax honors item-level taxExempt AND sale-level taxExempt + ReceiptDocument tax line
      await store.updateTaxSettings(
        const TaxSettings(
          enabled: true,
          ratePercent: 18,
          pricesIncludeTax: false,
        ),
      );
      final milk = store.products.firstWhere((p) => p.code == 'P002');
      final mixedTaxOrder = await store.completeCashSale(
        items: [
          OrderLineItem(
            product: coffee,
            quantity: 1,
          ), // 5000 taxable -> +900 tax
          OrderLineItem(product: milk, quantity: 1), // 3000 exempt -> +0 tax
        ],
        cashTendered: 10000,
        cashierName: 'Owner',
        registerName: 'Register 1',
      );
      expect(mixedTaxOrder.total, 8900);
      final receiptDoc = ReceiptDocument(
        order: mixedTaxOrder,
        storeName: 'GreenLeaf',
      );
      expect(receiptDoc.exclusiveTax, closeTo(900, 0.01));
      expect(receiptDoc.totals.any((e) => e.key == 'Tax'), isTrue);

      final exemptSale = await store.completeCashSale(
        items: [OrderLineItem(product: coffee, quantity: 1)],
        cashTendered: 5000,
        cashierName: 'Owner',
        registerName: 'Register 1',
        taxExempt: true,
      );
      expect(exemptSale.total, 5000);

      // 5. Duplicate order to cart without voiding original
      final added = await store.duplicateOrderToCart(exemptSale.id);
      expect(added, 1);
      expect(store.cartCount, 1);
      expect(
        store.orders.firstWhere((o) => o.id == exemptSale.id).status,
        'Completed',
      );

      // 6. Fast Cashier PIN setup & switch without logout
      await store.saveStaffRole(
        const StaffRoleData(
          id: 'role-cashier',
          title: 'Cashier',
          subtitle: 'POS',
          permissions: ['View Sales', 'Process Returns'],
          sortOrder: 1,
        ),
      );
      final cashier = await store.addStaffMember(
        name: 'Neema',
        phone: '0711000222',
        roleId: 'role-cashier',
        username: 'neema1',
        password: 'password123',
      );
      await store.setStaffPin(cashier.id, '4321');
      expect(store.hasStaffPin(cashier.id), isTrue);
      expect(await store.switchCashierByPin('9999'), isNull);
      final switched = await store.switchCashierByPin('4321');
      expect(switched?.id, cashier.id);
      expect(store.currentUser?.name, 'Neema');

      // 7. Pinned favorites toggle
      expect(store.isFavoriteProduct('P001'), isFalse);
      await store.toggleFavoriteProduct('P001');
      expect(store.isFavoriteProduct('P001'), isTrue);
      await store.toggleFavoriteProduct('P001');
      expect(store.isFavoriteProduct('P001'), isFalse);
    },
  );

  testWidgets(
    'Square maturity screens: Roles manager, Cash Drawer movements & Drop, Receipt/Tax/Settings upgrades, Audit severity & Item bulk pack',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final db = MemoryPosLocalDatabase();
      final store = PosLocalStore(database: db);
      addTearDown(() async {
        store.dispose();
        await db.close();
      });

      // 1. Team Roles CRUD tab
      await store.saveStaffRole(
        const StaffRoleData(
          id: 'role-lead',
          title: 'Shift Lead',
          subtitle: 'Floor supervisor',
          permissions: ['View Sales', 'Discounts'],
          sortOrder: 0,
        ),
      );
      await tester.pumpWidget(wrap(store, const SquareTeamScreen()));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Roles (1)'));
      await tester.pumpAndSettle();
      expect(find.text('Add role'), findsOneWidget);
      await tester.tap(find.text('Shift Lead'));
      await tester.pumpAndSettle();
      expect(find.text('Save'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Delete role'),
        200,
        scrollable: find
            .descendant(
              of: find.byType(ListView).last,
              matching: find.byType(Scrollable),
            )
            .first,
      );
      expect(find.text('Delete role'), findsOneWidget);
      Navigator.of(tester.element(find.text('Delete role'))).pop();
      await tester.pumpAndSettle();

      // 2. Cash Drawer movements timeline + Drop + closed variance pill
      final shift = await store.startShift(
        register: 'Till A',
        openedBy: 'Owner',
        openingFloat: 20000,
      );
      await store.addCashMovement(
        type: CashMovementType.drop,
        amount: 5000,
        reason: 'Safe drop',
        recordedBy: 'Owner',
      );
      await tester.pumpWidget(wrap(store, const SquareCashDrawerScreen()));
      await tester.pumpAndSettle();
      expect(find.text('Drop'), findsOneWidget);
      expect(find.text('CURRENT SHIFT MOVEMENTS (1)'), findsOneWidget);
      await store.closeShift(shift!.id!, countedCash: 15000, closedBy: 'Owner');
      await tester.pumpAndSettle();
      expect(find.text('Balanced'), findsOneWidget);

      // 3. Receipt Settings (clean printer setup + dedicated Receipt layout screen)
      await tester.pumpWidget(wrap(store, const SquareReceiptSettingsScreen()));
      await tester.pumpAndSettle();
      expect(find.text('Auto-print receipt after each sale'), findsOneWidget);
      await tester.tap(find.text('Customize receipt layout'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Discount line'),
        250,
        scrollable: find
            .descendant(
              of: find.byType(SquareReceiptLayoutScreen),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      expect(find.text('Receipt number'), findsOneWidget);
      expect(find.text('Date & time'), findsOneWidget);
      expect(find.text('Item count'), findsOneWidget);
      expect(find.text('Discount line'), findsOneWidget);
      await tester.tap(find.text('Done'));
      await tester.pumpAndSettle();

      // 4. Tax Settings (trackExpenseTax)
      await tester.pumpWidget(wrap(store, const SquareTaxSettingsScreen()));
      await tester.pumpAndSettle();
      expect(find.text('Track tax on business expenses'), findsOneWidget);

      // 5. Settings directory & focused sub-screens
      await tester.pumpWidget(wrap(store, const SquareSettingsScreen()));
      await tester.pumpAndSettle();
      expect(find.text('Register & Checkout'), findsOneWidget);
      expect(find.text('App Preferences'), findsOneWidget);
      expect(find.text('Security & Audit'), findsOneWidget);

      await tester.pumpWidget(
        wrap(store, const SquareRegisterSettingsScreen()),
      );
      await tester.pumpAndSettle();
      expect(find.text('Default register'), findsOneWidget);
      expect(find.text('Default checkout view'), findsOneWidget);

      await tester.pumpWidget(wrap(store, const SquareAppPreferencesScreen()));
      await tester.pumpAndSettle();
      expect(find.text('Appearance'), findsOneWidget);
      expect(find.text('Date format'), findsOneWidget);
      expect(find.text('Time format'), findsOneWidget);

      await tester.pumpWidget(
        wrap(store, const SquareSecuritySettingsScreen()),
      );
      await tester.pumpAndSettle();
      expect(find.text('Change Password'), findsOneWidget);
      expect(find.text('Audit Trail'), findsOneWidget);

      // 6. Activity Log severity filters
      await tester.pumpWidget(wrap(store, const SquareActivityLogScreen()));
      await tester.pumpAndSettle();
      expect(find.text('Critical'), findsOneWidget);

      // 7. Item Editor minimal main screen + supporting Item Options screen
      await tester.pumpWidget(
        wrap(store, const SquareItemEditorScreen(nextCode: 'P001')),
      );
      await tester.pumpAndSettle();
      expect(find.text('More options'), findsOneWidget);
      expect(find.text('Tax-exempt item'), findsNothing);
      expect(find.text('QUICK PORTIONS (OPTIONAL)'), findsNothing);
      expect(find.text('BULK PACK / CARTON (OPTIONAL)'), findsNothing);

      await tester.tap(find.text('More options'));
      await tester.pumpAndSettle();
      final advVerticalScroll = find
          .byWidgetPredicate(
            (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
          )
          .first;
      await tester.scrollUntilVisible(
        find.text('Pin to Checkout Favorites'),
        250,
        scrollable: advVerticalScroll,
      );
      expect(find.text('Pin to Checkout Favorites'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Checkout defaults to Library and Settings Appearance switches live themes cleanly',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final db = MemoryPosLocalDatabase();
      final store = PosLocalStore(database: db);
      addTearDown(() async {
        SqColors.setActivePalette(SqPalettes.light);
        store.dispose();
        await db.close();
      });

      // Default preferences open Checkout on Library and Light Square theme
      expect(store.storePreferences.defaultCheckoutMode, 'library');
      expect(store.storePreferences.appTheme, 'light');

      // Mount full App with SquareSettingsScreen to verify ThemeData + SqColors switch live
      await tester.pumpWidget(
        ChangeNotifierProvider<PosLocalStore>.value(
          value: store,
          child: const App(home: SquareSettingsScreen()),
        ),
      );
      await tester.pumpAndSettle();

      expect(SqColors.isDark, isFalse);
      expect(SqColors.canvas, SqPalettes.light.canvas);

      // Navigate from Settings -> App Preferences -> Appearance
      final settingsScroll = find
          .byWidgetPredicate(
            (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
          )
          .first;
      await tester.scrollUntilVisible(
        find.text('App Preferences'),
        200,
        scrollable: settingsScroll,
      );
      await tester.tap(find.text('App Preferences'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Appearance'));
      await tester.pumpAndSettle();

      // Switch to Dark via clean 3-row Square Appearance picker
      await tester.tap(find.text('Dark'));
      await tester.pumpAndSettle();
      expect(store.storePreferences.appTheme, 'dark');
      expect(SqColors.isDark, isTrue);
      expect(SqColors.canvas, SqPalettes.dark.canvas);
      expect(SqColors.surface, SqPalettes.dark.surface);
      expect(SqColors.primary, SqPalettes.dark.primary);
      expect(SqColors.onPrimary, SqPalettes.dark.onPrimary);
      expect(find.text('Dark'), findsOneWidget);

      // Re-open Appearance and switch to System (light test platform brightness)
      await tester.tap(find.text('Appearance'));
      await tester.pumpAndSettle();
      expect(find.text('Light'), findsOneWidget);
      expect(find.text('System'), findsOneWidget);
      await tester.tap(find.text('System'));
      await tester.pumpAndSettle();
      expect(store.storePreferences.appTheme, 'system');
      expect(SqColors.isDark, isFalse);
      expect(SqColors.canvas, SqPalettes.light.canvas);

      // Switch back to Light explicitly
      await tester.tap(find.text('Appearance'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Light'));
      await tester.pumpAndSettle();
      expect(store.storePreferences.appTheme, 'light');
      expect(find.text('Light'), findsOneWidget);

      // Navigate back out of App Preferences before mounting SquareAppShell
      await tester.tap(find.byIcon(SqIcons.back));
      await tester.pumpAndSettle();

      // Verify Checkout screen defaults directly to Library tab
      await tester.pumpWidget(
        ChangeNotifierProvider<PosLocalStore>.value(
          value: store,
          child: const App(home: SquareAppShell()),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Search items or barcode'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Modal bottom sheets survive Android IME keyboard dismiss rebuilds without controller disposal errors',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 844);
      addTearDown(tester.view.reset);

      final db = MemoryPosLocalDatabase();
      final store = PosLocalStore(database: db);
      addTearDown(() async {
        store.dispose();
        await db.close();
      });

      await tester.pumpWidget(wrap(store, const SquareRegisterSettingsScreen()));
      await tester.pumpAndSettle();

      // Open Default register sheet (uses SqSheetScope with TextField + viewInsets)
      await tester.tap(find.text('Default register'));
      await tester.pumpAndSettle();
      // Simulate Android IME opening while sheet is open
      tester.view.viewInsets = const FakeViewPadding(bottom: 320);
      await tester.pump();
      await tester.enterText(find.byType(TextField), 'Front Desk');
      await tester.pump();

      // Pop sheet via Save, then immediately trigger viewport metric / IME shrink frames
      // DURING the modal exit animation (reproduces real Android IME dismissal).
      await tester.tap(find.text('Save'));
      await tester.pump(const Duration(milliseconds: 16));
      tester.view.viewInsets = const FakeViewPadding(bottom: 160);
      await tester.pump(const Duration(milliseconds: 16));
      tester.view.viewInsets = FakeViewPadding.zero;
      await tester.pumpAndSettle();

      expect(store.storePreferences.defaultRegisterName, 'Front Desk');
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Creating employee in SquareTeamScreen signs in via SquareLoginScreen',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final db = MemoryPosLocalDatabase();
      final store = PosLocalStore(database: db);
      addTearDown(() async {
        store.dispose();
        await db.close();
      });

      await tester.runAsync(() async {
        await store.saveStaffRole(
          const StaffRoleData(
            id: 'owner',
            title: 'Owner',
            subtitle: 'Full access',
            permissions: ['View Sales', 'Manage Staff', 'System Settings'],
            sortOrder: 0,
          ),
        );
        await store.register(
          name: 'Shop Owner',
          phone: '0712345671',
          password: 'ownerpass1',
        );
      });

      await tester.pumpWidget(wrap(store, const SquareTeamScreen()));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Add member'));
      await tester.pumpAndSettle();

      Future<void> enterByLabel(String label, String value) async {
        final field = find.ancestor(
          of: find.text(label),
          matching: find.byType(TextField),
        );
        await tester.scrollUntilVisible(
          field,
          180,
          scrollable: find
              .descendant(
                of: find.byType(SquareTeamMemberFormScreen),
                matching: find.byType(Scrollable),
              )
              .first,
        );
        await tester.enterText(field, value);
        await tester.pump();
      }

      await enterByLabel('Full name *', 'Asha Cashier');
      await enterByLabel('Username *', '@asha01');
      await enterByLabel('Password *', 'pass1234');
      await enterByLabel('Confirm password', 'pass1234');

      await tester.runAsync(() async {
        await tester.tap(find.text('Save'));
      });
      await tester.pumpAndSettle();

      final employee = store.staffMembers.firstWhere(
        (m) => m.name == 'Asha Cashier',
      );
      expect(employee.username, 'asha01');

      await tester.runAsync(() => store.logout());
      expect(store.isLoggedIn, isFalse);

      await tester.pumpWidget(
        wrap(
          store,
          SquareLoginScreen(
            onCreateAccount: () {},
            onForgotPassword: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      final loginFields = find.byType(TextFormField);
      expect(loginFields, findsNWidgets(2));
      await tester.enterText(loginFields.at(0), '@asha01');
      await tester.enterText(loginFields.at(1), 'pass1234');
      await tester.runAsync(() => tester.tap(find.text('Sign in').last));
      await tester.pumpAndSettle();

      expect(store.isLoggedIn, isTrue);
      expect(store.currentUser?.id, employee.id);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'SquareLocationsScreen manages multi-store branches, catalog copy, switching, and stock transfer',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final db = MemoryPosLocalDatabase();
      final store = PosLocalStore(database: db);
      addTearDown(() async {
        store.dispose();
        await db.close();
      });

      await tester.runAsync(() async {
        await store.saveStaffRole(
          const StaffRoleData(
            id: 'owner',
            title: 'Owner',
            subtitle: 'Full access',
            permissions: [
              'View Sales',
              'View Reports',
              'Manage Inventory',
              'System Settings',
            ],
            sortOrder: 0,
          ),
        );
        await store.register(
          name: 'Multi Owner',
          phone: '0712333444',
          password: 'ownerpass1',
        );
        await store.addProduct(
          const InventoryProductItem(
            code: 'MILK-1',
            name: 'Fresh Milk 1L',
            category: 'Dairy',
            purchasePrice: 2000,
            sellingPrice: 3000,
            stockCount: 10,
            stockState: InventoryStockState.inStock,
            artType: ProductArtType.aquafina,
            unit: 'L',
          ),
        );
      });

      await tester.pumpWidget(wrap(store, const SquareLocationsScreen()));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pumpAndSettle();

      expect(find.text('ALL LOCATIONS (1)'), findsOneWidget);

      await tester.tap(find.text('Add location'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, 'Kariakoo Branch');
      await tester.tap(find.text('Save'));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 80)));
      await tester.pumpAndSettle();

      expect(find.text('ALL LOCATIONS (2)'), findsOneWidget);
      expect(find.text('Kariakoo Branch'), findsOneWidget);
      expect(find.text('Transfer stock between branches'), findsOneWidget);

      await tester.tap(find.text('Transfer stock between branches'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, '3');
      await tester.tap(find.text('Transfer'));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 80)));
      await tester.pumpAndSettle();

      expect(store.inventory.single.stockCount, 7);

      await tester.tap(find.text('Kariakoo Branch'));
      await tester.pumpAndSettle();
      await tester.runAsync(() async {
        await tester.tap(find.text('Switch to this location'));
        await Future<void>.delayed(const Duration(milliseconds: 150));
      });
      ScaffoldMessenger.of(
        tester.element(find.byType(SquareLocationsScreen)),
      ).clearSnackBars();
      await tester.pumpAndSettle();

      final activeBranch = store.stores.firstWhere((s) => s.name == 'Kariakoo Branch');
      expect(store.activeStoreId, activeBranch.id);
      expect(store.inventory.single.stockCount, 3);

      await tester.tap(find.text('Multi-store comparison reports'));
      await tester.pumpAndSettle();
      expect(find.text('Multi-Store Sales Comparison'), findsOneWidget);
      await tester.pump(const Duration(seconds: 4));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Admin stays out of cashier switch and inspects employee activity in SquareTeamScreen',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final db = MemoryPosLocalDatabase();
      final store = PosLocalStore(database: db);
      addTearDown(() async {
        store.dispose();
        await db.close();
      });

      late StaffMemberData owner;
      late StaffMemberData cashier;
      await tester.runAsync(() async {
        await store.saveStaffRole(
          const StaffRoleData(
            id: 'owner',
            title: 'Owner',
            subtitle: 'Full access',
            permissions: [
              'View Sales',
              'View Reports',
              'Manage Staff',
              'System Settings',
            ],
            sortOrder: 0,
          ),
        );
        await store.saveStaffRole(
          const StaffRoleData(
            id: 'role-cashier',
            title: 'Cashier',
            subtitle: 'Till',
            permissions: ['View Sales'],
            sortOrder: 1,
          ),
        );
        await store.register(
          name: 'Admin X',
          phone: '0712000777',
          password: 'ownerpass1',
        );
        owner = store.currentUser!;
        cashier = await store.addStaffMember(
          name: 'Neema Cashier',
          phone: '0712000888',
          roleId: 'role-cashier',
          username: 'neema88',
          password: 'pass1234',
        );
        await store.addProduct(
          const InventoryProductItem(
            code: 'TEA-1',
            name: 'Spiced Tea',
            category: 'Drinks',
            purchasePrice: 500,
            sellingPrice: 1500,
            stockCount: 10,
            stockState: InventoryStockState.inStock,
            artType: ProductArtType.aquafina,
          ),
        );
        await store.startShift(
          register: 'Register 1',
          openedBy: 'Neema Cashier',
          openingFloat: 10000,
        );
        await store.completeCashSale(
          items: [OrderLineItem(product: store.products.single, quantity: 2)],
          cashTendered: 3000,
          cashierName: 'Neema Cashier',
          registerName: 'Register 1',
        );
      });

      // Admin X does not get the cashier switcher option on More screen.
      await tester.pumpWidget(wrap(store, const SquareMoreScreen()));
      await tester.pumpAndSettle();
      expect(find.text('Switch cashier / Lock'), findsNothing);

      // Admin X opens Team, selects Neema Cashier, and views shifts & sales.
      await tester.pumpWidget(wrap(store, const SquareTeamScreen()));
      await tester.pumpAndSettle();
      await tester.tap(find.text(cashier.name));
      await tester.pumpAndSettle();
      await tester.tap(find.text('View shifts, sales & activity'));
      await tester.pumpAndSettle();

      expect(find.byType(SquareStaffActivityScreen), findsOneWidget);
      expect(find.text('ROLE PERMISSIONS'), findsOneWidget);
      expect(find.text('REGISTER SHIFTS (1)'), findsOneWidget);
      expect(find.text('SALES PROCESSED (1)'), findsOneWidget);
      expect(store.currentUser?.id, owner.id);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'More screen omits Switch location while Settings keeps Locations access',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final db = MemoryPosLocalDatabase();
      final store = PosLocalStore(database: db);
      addTearDown(() async {
        store.dispose();
        await db.close();
      });

      await tester.runAsync(() async {
        await store.initialize();
        await store.saveStaffRole(const StaffRoleData(
          id: 'owner',
          title: 'Owner',
          subtitle: 'Full access',
          permissions: ['View Sales', 'Manage Staff', 'System Settings'],
          sortOrder: 0,
        ));
        await store.saveStaffRole(const StaffRoleData(
          id: 'role-cashier',
          title: 'Cashier',
          subtitle: 'Till only',
          permissions: ['View Sales'],
          sortOrder: 1,
        ));
        await store.addStaffMember(
          name: 'Owner',
          phone: '0700000400',
          roleId: 'owner',
          username: 'locowner',
          password: 'ownerpass4',
        );
        expect(await store.login('locowner', 'ownerpass4'), isTrue);
        await store.createStore(name: 'Store Y');
        await store.addStaffMember(
          name: 'Store X Cashier',
          phone: '0700000401',
          roleId: 'role-cashier',
          username: 'cashierx4',
          password: 'pass4444',
        );
      });

      // Store Admin no longer sees duplicate Switch location in More screen;
      // branch management lives in Settings -> Locations.
      await tester.pumpWidget(wrap(store, const SquareMoreScreen()));
      await tester.pumpAndSettle();
      expect(find.text('Switch location'), findsNothing);

      await tester.pumpWidget(wrap(store, const SquareSettingsScreen()));
      await tester.pumpAndSettle();
      expect(find.text('Locations'), findsOneWidget);

      // Signed-in Cashier in Store X also does NOT see Switch location.
      await tester.runAsync(() async {
        await store.logout();
        expect(await store.login('cashierx4', 'pass4444'), isTrue);
      });
      await tester.pumpWidget(wrap(store, const SquareMoreScreen()));
      await tester.pumpAndSettle();
      expect(find.text('Switch location'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'showSqConfirmSheet and showSqTextInputSheet confirm and dismiss cleanly',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final db = MemoryPosLocalDatabase();
      final store = PosLocalStore(database: db);
      addTearDown(() async {
        store.dispose();
        await db.close();
      });

      bool? confirmed;
      String? renamed;
      await tester.pumpWidget(
        wrap(
          store,
          Scaffold(
            body: Builder(
              builder: (ctx) => Column(
                children: [
                  TextButton(
                    onPressed: () async {
                      confirmed = await showSqConfirmSheet(
                        ctx,
                        title: 'Delete item?',
                        message: 'Confirm item removal.',
                        confirmLabel: 'Delete',
                        cancelLabel: 'Cancel',
                      );
                    },
                    child: const Text('Open Confirm'),
                  ),
                  TextButton(
                    onPressed: () async {
                      renamed = await showSqTextInputSheet(
                        ctx,
                        title: 'Rename category',
                        label: 'New name',
                        initialValue: 'Drinks',
                        saveLabel: 'Save',
                        cancelLabel: 'Cancel',
                      );
                    },
                    child: const Text('Open Input'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open Confirm'));
      await tester.pumpAndSettle();
      expect(find.text('Delete item?'), findsOneWidget);
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();
      expect(confirmed, isTrue);

      await tester.tap(find.text('Open Input'));
      await tester.pumpAndSettle();
      expect(find.text('Rename category'), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'Beverages');
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(renamed, 'Beverages');
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Customer add form and detail screen record debits without sales',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final db = MemoryPosLocalDatabase();
      final store = PosLocalStore(database: db);
      addTearDown(() async {
        store.dispose();
        await db.close();
      });

      await tester.pumpWidget(
        wrap(
          store,
          Navigator(
            onGenerateRoute: (_) => MaterialPageRoute<void>(
              builder: (_) => const SquareCustomerFormScreen(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(
        find.widgetWithText(TextField, 'Full name *'),
        'Neema Mushi',
      );
      await tester.enterText(
        find.widgetWithText(TextField, 'Phone number *'),
        '0712111222',
      );
      await tester.tap(find.text('More details'));
      await tester.pumpAndSettle();
      await tester.drag(find.byType(ListView).last, const Offset(0, -350));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextField, 'Debit amount'),
        '15000',
      );
      await tester.enterText(
        find.widgetWithText(TextField, 'Debit note (optional)'),
        'Opening credit',
      );
      await tester.tap(find.text('Done'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();

      expect(store.customers, hasLength(1));
      final saved = store.customers.single;
      expect(saved.name, 'Neema Mushi');
      expect(saved.debitBalance, 15000);
      expect(store.debitEntriesFor(saved.id), hasLength(1));
      expect(store.debitEntriesFor(saved.id).single.orderId, isNull);

      await tester.pumpWidget(
        wrap(store, SquareCustomerDetailScreen(customerId: saved.id)),
      );
      await tester.pumpAndSettle();
      expect(find.text('Add debit'), findsOneWidget);
      expect(find.text('Debit recorded'), findsOneWidget);

      await tester.tap(find.text('Add debit'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextField, 'Debit amount'),
        '5000',
      );
      await tester.enterText(
        find.widgetWithText(TextField, 'Note / reason (optional)'),
        'Extra sugar bag',
      );
      await tester.tap(find.text('Record'));
      await tester.pumpAndSettle();

      expect(store.customerById(saved.id)?.debitBalance, 20000);
      expect(store.debitEntriesFor(saved.id), hasLength(2));

      // Also test recording a manual debit with Half (50%) paid upfront.
      await tester.tap(find.text('Add debit'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextField, 'Debit amount'),
        '10000',
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Half (50%)'));
      await tester.pumpAndSettle();
      expect(find.textContaining('5,000'), findsWidgets);
      await tester.tap(find.text('Record'));
      await tester.pumpAndSettle();

      expect(store.customerById(saved.id)?.debitBalance, 25000);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Customer Credit tender supports paying half upfront and remaining half on credit',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final db = MemoryPosLocalDatabase();
      final store = PosLocalStore(database: db);
      addTearDown(() async {
        store.dispose();
        await db.close();
      });

      const prod = ProductItem(
        'Cooking Oil 5L',
        '5 L',
        '10000',
        ProductArtType.aquafina,
        code: 'OIL-5L',
      );

      await tester.runAsync(() async {
        await store.addCustomer(
          CustomerData(
            id: 'CUST-HALF-1',
            name: 'Asha Ali',
            phone: '0715000111',
          ),
        );
        await store.addProduct(
          const InventoryProductItem(
            code: 'OIL-5L',
            name: 'Cooking Oil 5L',
            category: 'Pantry',
            purchasePrice: 7000,
            sellingPrice: 10000,
            stockCount: 10,
            stockState: InventoryStockState.inStock,
            artType: ProductArtType.aquafina,
          ),
        );
      });

      await tester.pumpWidget(
        wrap(
          store,
          const SquareTenderScreen(
            items: [prod],
            initialCustomerName: 'Asha Ali',
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.text('Customer Credit'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text('Customer Credit'));
      await tester.pumpAndSettle();

      await tester.tap(find.textContaining('Half (50%)'));
      await tester.pumpAndSettle();

      await tester.tap(find.textContaining('Credit TSh 5,000'));
      await tester.pumpAndSettle();

      expect(store.orders, hasLength(1));
      final order = store.orders.single;
      expect(order.paymentMethod, contains('Cash'));
      expect(order.paymentMethod, contains('Credit'));
      expect(order.cashTendered, 5000);
      expect(store.customerByName('Asha Ali')?.debitBalance, 5000);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Empty states guide first product setup and Checkout exposes Hold sale tooltip & nav tooltips',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final db = MemoryPosLocalDatabase();
      final store = PosLocalStore(database: db);
      addTearDown(() async {
        store.dispose();
        await db.close();
      });

      await tester.pumpWidget(wrap(store, const SquareAppShell()));
      await tester.pumpAndSettle();

      // Empty Checkout shows first-product prompt & Hold sale button tooltip.
      expect(find.text('Add your first product'), findsOneWidget);
      expect(find.byTooltip('Saved baskets'), findsOneWidget);
      expect(find.byTooltip('Checkout'), findsWidgets);
      expect(find.byTooltip('Items'), findsWidgets);

      // Tapping "Add your first product" switches cleanly to Items tab guidance.
      await tester.tap(find.text('Add your first product'));
      await tester.pumpAndSettle();
      expect(find.text('Add your first item'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'More screen Rate on Play Store opens Play Store URI with HTTPS fallback',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final db = MemoryPosLocalDatabase();
      final store = PosLocalStore(database: db);
      addTearDown(() async {
        store.dispose();
        await db.close();
      });

      final attempted = <String>[];
      var allowHttps = true;
      await tester.pumpWidget(
        wrap(
          store,
          SquareMoreScreen(
            onLaunchUrl: (uri) async {
              attempted.add(uri.toString());
              return allowHttps && uri.scheme == 'https';
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.text('Rate on Play Store'),
        150,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(find.text('Rate on Play Store'), findsOneWidget);

      await tester.tap(find.text('Rate on Play Store'));
      await tester.pumpAndSettle();

      expect(attempted, [
        'market://details?id=com.azapos.app',
        'https://play.google.com/store/apps/details?id=com.azapos.app',
      ]);

      attempted.clear();
      allowHttps = false;
      await tester.tap(find.text('Rate on Play Store'));
      await tester.pumpAndSettle();
      expect(attempted.length, 2);
      expect(find.text('Unable to open Google Play Store'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Square loading skeletons render cleanly in place of spinners',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final db = MemoryPosLocalDatabase();
      final store = PosLocalStore(database: db);
      addTearDown(() async {
        store.dispose();
        await db.close();
      });

      await tester.pumpWidget(
        wrap(
          store,
          const Scaffold(
            body: Column(
              children: [
                SqSkeletonBar(),
                SqListSkeleton(count: 2),
                Padding(
                  padding: EdgeInsets.all(16),
                  child: SqCardSkeleton(
                    compact: true,
                    label: 'Loading items…',
                  ),
                ),
                Expanded(child: SqReportTableSkeleton(rows: 3)),
              ],
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.byType(SqSkeletonBar), findsOneWidget);
      expect(find.byType(SqListSkeleton), findsOneWidget);
      expect(find.byType(SqCardSkeleton), findsOneWidget);
      expect(find.byType(SqReportTableSkeleton), findsOneWidget);
      expect(find.text('Loading items…'), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.byType(LinearProgressIndicator), findsNothing);
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
}
