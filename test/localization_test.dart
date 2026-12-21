import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';

import 'package:aza_pos/l10n/app_strings.dart';
import 'package:aza_pos/l10n/generated/en_catalog.g.dart';
import 'package:aza_pos/l10n/generated/sw_catalog.g.dart';
import 'package:aza_pos/service/pos_local_store.dart';
import 'package:aza_pos/service/pos_order_models.dart';
import 'package:aza_pos/service/receipt_settings.dart';
import 'package:aza_pos/square_pos/core/square_core.dart';
import 'package:aza_pos/square_pos/more/square_more_screen.dart';
import 'package:aza_pos/square_pos/payment/square_tender_screen.dart';
import 'package:aza_pos/square_pos/receipt/square_receipt_preview_screen.dart';
import 'package:aza_pos/square_pos/receipt/square_receipt_screen.dart';
import 'package:aza_pos/square_pos/reports/square_reports_hub_screen.dart';
import 'package:aza_pos/square_pos/simple/square_simple_sheet_screen.dart';
import 'package:aza_pos/ui/models/product_item.dart';
import 'package:aza_pos/ui/receipt/receipt_document.dart';
import 'package:aza_pos/ui/receipt/receipt_pdf_service.dart';
import 'package:aza_pos/ui/reports/pos_report_catalog.dart';
import 'package:aza_pos/ui/reports/pos_report_data.dart';
import 'support/ui_test_fonts.dart';

class _LanguageStore extends PosLocalStore {
  @override
  bool get isInitialized => true;
}

CompletedOrder _sale() => const CompletedOrder(
      id: 'R-001',
      dateTime: '2026-11-20T10:30:00',
      date: '2026-11-20',
      time: '10:30',
      total: 4000,
      status: 'Completed',
      cashierName: 'Jane Cashier',
      register: 'Register 1',
      paymentMethod: 'Cash',
      cashTendered: 5000,
      changeDue: 1000,
      customerName: 'Amina Trading',
      lines: [
        OrderLine(
          itemCode: 'P-001',
          itemCategory: 'General',
          itemName: 'Cash',
          itemSize: 'Each',
          quantity: 2,
          unitPrice: '2000',
          unitPriceValue: 2000,
          unitCost: 1000,
          artType: ProductArtType.aquafina,
          imagePath: null,
        ),
      ],
    );

Widget _app(_LanguageStore store, Widget page) =>
    ChangeNotifierProvider<PosLocalStore>.value(
      value: store,
      child: Consumer<PosLocalStore>(
        builder: (context, store, _) => MaterialApp(
          locale: Locale(store.languageCode),
          supportedLocales: const [Locale('en'), Locale('sw')],
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          theme: buildSquareTheme(),
          home: page,
        ),
      ),
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    await initializeDateFormatting();
    await configureUiTestFonts();
  });

  test('normalizes supported regional language codes', () {
    expect(AppStrings.normalize('en-US'), 'en');
    expect(AppStrings.normalize(' EN_gb '), 'en');
    expect(AppStrings.normalize('sw-TZ'), 'sw');
    expect(AppStrings.normalize('SW_ke'), 'sw');
    expect(AppStrings.normalize('fr'), 'en');
  });

  test('catalog has matching keys and preserves interpolation arguments', () {
    expect(swUiCatalog.keys.toSet(), enUiCatalog.keys.toSet());
    final tokens = RegExp(r'\{p\d+\}');
    for (final key in enUiCatalog.keys) {
      final en = tokens.allMatches(enUiCatalog[key]!).map((m) => m[0]).toSet();
      final sw = tokens.allMatches(swUiCatalog[key]!).map((m) => m[0]).toSet();
      expect(en.containsAll(sw), isTrue, reason: key);
    }
  });

  test('all 80 report titles and groups are translated', () {
    final strings = AppStrings.of('sw');
    expect(posReports.length, 80);
    for (final report in posReports) {
      expect(strings.text(report.title), isNot(report.title),
          reason: report.title);
      expect(strings.text(report.group.label), isNot(report.group.label));
    }
  });

  test('report table display translates system labels without changing names',
      () {
    const table = ReportTable([
      ReportColumn('Customer'),
      ReportColumn('Payment method'),
      ReportColumn('Status'),
      ReportColumn('Amount', money: true),
    ], [
      ['Cash', 'Cash', 'Completed', 4000]
    ]);
    final display = table.localized(AppStrings.of('sw'));
    expect(display.rows.single, ['Cash', 'Taslimu', 'Imekamilika', 4000]);
    expect(table.rows.single, ['Cash', 'Cash', 'Completed', 4000]);
  });

  test('receipts translate generated text and preserve business names & totals',
      () {
    final en =
        ReceiptDocument(order: _sale(), storeName: 'Sales', languageCode: 'en');
    final sw =
        ReceiptDocument(order: _sale(), storeName: 'Sales', languageCode: 'sw');
    expect(en.toText(), contains('Cash received: TSh 5,000.00'));
    expect(sw.toText(), contains('Fedha zilizopokelewa: TSh 5,000.00'));
    expect(sw.toText(), contains('Chenji: TSh 1,000.00'));
    expect(sw.toText(), contains('Malipo: Taslimu'));
    expect(sw.toText(), contains('Amina Trading'));
    expect(sw.toText().split('\n').first, 'Sales');
    expect(sw.toText(), contains('Cash | 2 x'));
    expect(sw.subtotal, en.subtotal);
    final custom = ReceiptDocument(
      order: _sale(),
      storeName: 'Shop',
      languageCode: 'sw',
      settings: const ReceiptSettings(
        header: 'My custom heading',
        footer: 'My custom footer',
      ),
    );
    expect(custom.toText(), contains('My custom heading'));
    expect(custom.footer, 'My custom footer');
  });

  test('Swahili PDF receipt builds offline', () async {
    final bytes = await ReceiptPdfService.buildReceiptBytes(
      ReceiptDocument(order: _sale(), storeName: 'Duka', languageCode: 'sw'),
    );
    expect(ascii.decode(bytes.take(4).toList()), '%PDF');
    expect(bytes.length, greaterThan(1000));
  });

  testWidgets('switching languages updates SquareSimpleSheetScreen immediately',
      (tester) async {
    final store = _LanguageStore();
    await tester.runAsync(() => store.setLanguageCode('en'));
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(_app(store, const SquareSimpleSheetScreen()));
    await tester.pumpAndSettle();
    expect(find.text('Add item'), findsOneWidget);

    await tester.runAsync(() => store.setLanguageCode('sw-TZ'));
    await tester.pumpAndSettle();
    expect(find.text('Ongeza bidhaa'), findsOneWidget);
    expect(find.text('Add item'), findsNothing);

    await tester.runAsync(() => store.setLanguageCode('en-US'));
    await tester.pumpAndSettle();
    expect(find.text('Add item'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox());
    store.dispose();
  });

  for (final language in ['en', 'sw']) {
    final pages = <String, Widget Function()>{
      'excel pos': () => const SquareSimpleSheetScreen(),
      'tender': () => const SquareTenderScreen(items: []),
      'more': () => const SquareMoreScreen(),
      'reports hub': () => const SquareReportsHubScreen(),
      'receipt preview': () => SquareReceiptPreviewScreen(order: _sale()),
      'receipt confirmation': () => SquareReceiptScreen(order: _sale()),
    };
    for (final entry in pages.entries) {
      testWidgets('${entry.key} fits 390px phone in $language', (tester) async {
        final store = _LanguageStore();
        await tester.runAsync(() => store.setLanguageCode(language));
        await tester.binding.setSurfaceSize(const Size(390, 844));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        await tester.pumpWidget(_app(store, entry.value()));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
        store.dispose();
      });
    }
  }
}
