import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:aza_pos/service/pos_local_store.dart';
import 'package:aza_pos/service/pos_order_models.dart';
import 'package:aza_pos/ui/models/product_item.dart';
import 'package:aza_pos/ui/reports/pos_report_catalog.dart';
import 'package:aza_pos/ui/reports/pos_report_data.dart';
import 'package:aza_pos/square_pos/core/square_core.dart';
import 'package:aza_pos/square_pos/reports/square_report_chart_canvas.dart';
import 'package:aza_pos/square_pos/reports/square_report_export.dart';
import 'package:aza_pos/square_pos/reports/square_reports_hub_screen.dart';
import 'package:aza_pos/square_pos/reports/square_report_viewer_screen.dart';
import 'support/ui_test_fonts.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() => configureUiTestFonts());

  final data = PosReportData(
    orders: [
      _order('cash', '2026-11-09T23:59:00', 'Cash', unitCost: 30),
      _order('credit', '2026-11-10T00:00:00', 'Credit'),
    ],
    inventory: const [],
    expenses: const [],
    customers: const [],
  );

  test('all data-backed catalog entries return consistent table columns', () {
    expect(posReports.length, greaterThanOrEqualTo(50));
    expect(posReports.map((report) => report.title).toSet(),
        hasLength(posReports.length));
    for (final report
        in posReports.where((report) => report.missingData == null)) {
      final table = data.build(report.data);
      for (final row in table.rows) {
        expect(row, hasLength(table.columns.length), reason: report.title);
      }
      if (report.chart) {
        expect(table.chartColumn, isNotNull, reason: report.title);
      }
    }
  });

  test('inclusive dates, net item sales, and historical costs agree', () {
    final date = DateTime(2026, 11, 9);
    final items = data.build(ReportData.items, start: date, end: date);
    expect(items.rows.single, ['Tea', 'T1', 2, 150, 60, 90]);

    final combined = data.build(ReportData.items);
    expect(combined.rows.single, ['Tea', 'T1', 4, 300, null, null]);

    final discounts = data.build(ReportData.discounts);
    expect(discounts.rows.single, ['Unlabelled discount', 2, 100, 300]);
  });

  test('credit sales are separated from cash collected', () {
    final payments = data.build(ReportData.payments);
    expect(payments.rows, [
      ['Cash', 1, 150, 0],
      ['Credit', 1, 0, 150],
    ]);
  });

  test('store profit reports one default store', () {
    final report = data.build(ReportData.location);
    expect(report.rows.single, ['Default Store', 2, 4, 300, null, null]);
  });

  testWidgets('SquareReportsHubScreen search opens SquareReportViewerScreen',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final store = PosLocalStore();
    addTearDown(store.dispose);
    await tester.pumpWidget(ChangeNotifierProvider.value(
      value: store,
      child: MaterialApp(
        theme: buildSquareTheme(),
        home: const SquareReportsHubScreen(),
      ),
    ));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'Detailed Sales');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Detailed Sales').last);
    await tester.pumpAndSettle();
    expect(find.byType(SquareReportViewerScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'SquareReportsHubScreen includes Graphical, Accounting, and Multi-Store sections',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final store = PosLocalStore();
    addTearDown(store.dispose);
    await tester.pumpWidget(ChangeNotifierProvider.value(
      value: store,
      child: MaterialApp(
        theme: buildSquareTheme(),
        home: const SquareReportsHubScreen(),
      ),
    ));
    await tester.pumpAndSettle();

    expect(find.text('ESSENTIAL REPORTS'), findsOneWidget);
    expect(find.text('BROWSE BY CATEGORY'), findsOneWidget);
    expect(find.text('Graphical Reports'), findsOneWidget);
    expect(find.text('Charts'), findsOneWidget);
    expect(find.text('Expand all'), findsOneWidget);
    expect(find.text('Sales Chart'), findsNothing);

    // Inline expand & collapse of report group section
    await tester.tap(find.text('Graphical Reports'));
    await tester.pumpAndSettle();
    expect(find.text('Sales Chart'), findsOneWidget);
    await tester.tap(find.text('Graphical Reports'));
    await tester.pumpAndSettle();
    expect(find.text('Sales Chart'), findsNothing);

    // Expand all / Collapse all action
    await tester.tap(find.text('Expand all'));
    await tester.pumpAndSettle();
    expect(find.text('Collapse all'), findsOneWidget);
    await tester.tap(find.text('Collapse all'));
    await tester.pumpAndSettle();
    expect(find.text('Expand all'), findsOneWidget);

    await tester.drag(find.byType(ListView).first, const Offset(-350, 0));
    await tester.pumpAndSettle();
    expect(find.text('Multi-Store'), findsOneWidget);

    await tester.drag(find.byType(ListView).first, const Offset(350, 0));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Charts'));
    await tester.pumpAndSettle();
    expect(find.text('Sales Chart'), findsOneWidget);
    await tester.tap(find.text('Sales Chart'));
    await tester.pumpAndSettle();
    expect(find.byType(SquareReportViewerScreen), findsOneWidget);
    expect(find.byType(SquareReportChartCanvas), findsOneWidget);
    // Graphical reports render pure full graphs without text record strips/tables
    expect(find.text('RECORDS'), findsNothing);
    expect(find.byType(DataTable), findsNothing);
    // Switch across Bar, Line, and Donut full-graph views cleanly
    await tester.tap(find.byIcon(Icons.bar_chart_rounded).first);
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.donut_large_rounded));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.show_chart_rounded));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'SquareReportChartCanvas renders Bar, Line, and Donut charts with live data cleanly',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    const chartTable = ReportTable(
      [
        ReportColumn('Category'),
        ReportColumn('Sales', money: true),
      ],
      [
        ['2026-12-04', 45000],
        ['2026-12-05', 25000],
        ['2026-12-06', 18000],
      ],
      chartColumn: 1,
    );
    const report = PosReport(
      'Categories Chart',
      ReportGroup.graphical,
      ReportData.categories,
      chart: true,
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: buildSquareTheme(),
        home: Scaffold(
          body: SquareReportChartCanvas(
            report: report,
            table: chartTable,
            rows: chartTable.rows,
            currency: 'TSh',
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Donut default -> tap Bar -> tap Line -> tap Donut
    expect(find.text('TSh 88,000'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.bar_chart_rounded));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.show_chart_rounded));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.donut_large_rounded));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    // Stress test 12 scrollable bars & 8 long labels on compact height
    final manyRows = [
      for (var i = 1; i <= 12; i++) ['Item Category Number $i', i * 10000],
    ];
    final manyTable = ReportTable(
      const [
        ReportColumn('Item'),
        ReportColumn('Sales', money: true),
      ],
      manyRows,
      chartColumn: 1,
    );
    await tester.binding.setSurfaceSize(const Size(390, 480));
    await tester.pumpWidget(
      MaterialApp(
        theme: buildSquareTheme(),
        home: Scaffold(
          body: SquareReportChartCanvas(
            report: const PosReport(
              'Items Chart',
              ReportGroup.graphical,
              ReportData.items,
              chart: true,
            ),
            table: manyTable,
            rows: manyRows,
            currency: 'TSh',
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.donut_large_rounded));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.show_chart_rounded));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  test('SquareReportExporter generates CSV, Excel, JSON, XML, TXT, and SQL',
      () async {
    const table = ReportTable(
      [
        ReportColumn('Item'),
        ReportColumn('Qty'),
        ReportColumn('Revenue', money: true),
      ],
      [
        ['Latte', 2, 12000],
      ],
    );
    for (final fmt in [
      SqExportFormat.csv,
      SqExportFormat.excel,
      SqExportFormat.json,
      SqExportFormat.xml,
      SqExportFormat.txt,
      SqExportFormat.sql,
    ]) {
      final payload = await SquareReportExporter.buildExport(
        table: table,
        title: 'Items Summary',
        format: fmt,
      );
      expect(payload.bytes, isNotEmpty, reason: fmt.name);
      expect(payload.fileName, endsWith('.${fmt.extension}'));
    }
  });
}

CompletedOrder _order(String id, String date, String payment,
    {double? unitCost}) {
  return CompletedOrder(
    id: id,
    dateTime: date,
    date: date,
    time: '',
    total: 150,
    status: 'Completed',
    cashierName: 'Cashier',
    register: 'POS-01',
    paymentMethod: payment,
    cashTendered: payment == 'Cash' ? 150 : 0,
    changeDue: 0,
    lines: [
      OrderLine(
        itemCode: 'T1',
        itemCategory: 'Drinks',
        itemName: 'Tea',
        itemSize: '1 pack',
        quantity: 2,
        unitPrice: 'TSH 100',
        unitPriceValue: 100,
        unitCost: unitCost,
        artType: ProductArtType.aquafina,
        imagePath: null,
      ),
    ],
  );
}
