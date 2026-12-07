import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:printing/printing.dart';
import 'package:provider/provider.dart';

import '../../service/pos_local_store.dart';
import '../../service/report_pdf/report_pdf_layout.dart';
import '../../ui/reports/pos_report_catalog.dart';
import '../../utils/currency_formatter.dart';
import '../core/square_core.dart';
import '../more/square_cash_drawer_screen.dart';
import '../transactions/square_transactions_screen.dart';
import 'square_report_export.dart';
import 'square_report_viewer_screen.dart';
import 'square_reports_hub_screen.dart';
import 'square_sales_analytics.dart';

/// Authentic Square POS Mobile Sales & Reports screen (Tab 4):
/// - Bold `Sales` header + filter, calendar, and export buttons
/// - Date headline + comparison subtitle
/// - Sliding `1D | 1W | 1M | 3M | 1Y` underline tabs
/// - `SALES OVERVIEW` 3x2 hairline KPI rows with tabular amounts & green/red deltas
/// - `DAILY / HOURLY GROSS SALES` current vs previous interactive monochrome bar chart
/// - Compact `REPORTS` directory (Sales Summary, Item Sales, Cash Drawers, All Reports)
class SquareReportsScreen extends StatefulWidget {
  const SquareReportsScreen({super.key});

  @override
  State<SquareReportsScreen> createState() => _SquareReportsScreenState();
}

class _SquareReportsScreenState extends State<SquareReportsScreen> {
  SqSalesRange _range = SqSalesRange.d1;
  DateTime _anchorDate = DateTime.now();
  String? _staffFilter;
  String? _registerFilter;
  bool _groupByDay = false;
  int? _selectedBucket;
  bool _exporting = false;

  static const _ranges = <SqSalesRange>[
    SqSalesRange.d1,
    SqSalesRange.w1,
    SqSalesRange.m1,
    SqSalesRange.m3,
    SqSalesRange.y1,
  ];

  static const _rangeLabels = <String>['1D', '1W', '1M', '3M', '1Y'];

  bool get _hasActiveFilters =>
      _staffFilter != null || _registerFilter != null || _groupByDay;

  void _openReport(
    BuildContext context,
    ReportData data,
    String title, {
    ReportGroup group = ReportGroup.summary,
  }) {
    final report = PosReport(title, group, data, chart: true);
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SquareReportViewerScreen(report: report),
      ),
    );
  }

  Future<void> _pickAnchorDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _anchorDate,
      firstDate: DateTime(now.year - 5),
      lastDate: now,
    );
    if (picked != null && mounted) {
      setState(() {
        _anchorDate = picked;
        _selectedBucket = null;
      });
    }
  }

  Future<void> _openFilterSheet(
    PosLocalStore store,
    SquareSalesSnapshot snapshot,
  ) async {
    final sw = store.languageCode == 'sw';
    final now = DateTime.now();

    await showSqModalSheet<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (_, setModal) => SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SqModalHeader(
                  title: sw ? 'Chuja ripoti' : 'Report filters',
                  subtitle: snapshot.periodHeadline,
                ),
                const SizedBox(height: 12),
                Text(
                  sw ? 'Tarehe ya ripoti' : 'Report date',
                  style: SqText.sectionLabel,
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    SqFilterChip(
                      label: sw ? 'Leo' : 'Today',
                      selected: _anchorDate.year == now.year &&
                          _anchorDate.month == now.month &&
                          _anchorDate.day == now.day,
                      onTap: () {
                        setState(() {
                          _anchorDate = now;
                          _selectedBucket = null;
                        });
                        setModal(() {});
                      },
                    ),
                    SqFilterChip(
                      label: sw ? 'Jana' : 'Yesterday',
                      selected: _anchorDate.year ==
                              now.subtract(const Duration(days: 1)).year &&
                          _anchorDate.month ==
                              now.subtract(const Duration(days: 1)).month &&
                          _anchorDate.day ==
                              now.subtract(const Duration(days: 1)).day,
                      onTap: () {
                        setState(() {
                          _anchorDate = now.subtract(const Duration(days: 1));
                          _selectedBucket = null;
                        });
                        setModal(() {});
                      },
                    ),
                    SqFilterChip(
                      label: sw ? 'Chagua tarehe' : 'Pick date',
                      selected: false,
                      onTap: () async {
                        Navigator.of(ctx).pop();
                        await _pickAnchorDate();
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Text(
                  sw ? 'MPANGILIO WA CHATI' : 'CHART GROUPING',
                  style: SqText.sectionLabel,
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    SqFilterChip(
                      label: sw ? 'Kiotomatiki' : 'Automatic grouping',
                      selected: !_groupByDay,
                      onTap: () {
                        setState(() {
                          _groupByDay = false;
                          _selectedBucket = null;
                        });
                        setModal(() {});
                      },
                    ),
                    SqFilterChip(
                      label: sw ? 'Kwa siku' : 'Group by day',
                      selected: _groupByDay,
                      onTap: () {
                        setState(() {
                          _groupByDay = true;
                          _selectedBucket = null;
                        });
                        setModal(() {});
                      },
                    ),
                  ],
                ),
                if (snapshot.availableStaff.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  Text(
                    sw ? 'MHUDUMU / STAFF' : 'STAFF MEMBER',
                    style: SqText.sectionLabel,
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      SqFilterChip(
                        label: sw ? 'Wote' : 'All staff',
                        selected: _staffFilter == null,
                        onTap: () {
                          setState(() {
                            _staffFilter = null;
                            _selectedBucket = null;
                          });
                          setModal(() {});
                        },
                      ),
                      for (final staff in snapshot.availableStaff)
                        SqFilterChip(
                          label: staff,
                          selected: _staffFilter == staff,
                          onTap: () {
                            setState(() {
                              _staffFilter = staff;
                              _selectedBucket = null;
                            });
                            setModal(() {});
                          },
                        ),
                    ],
                  ),
                ],
                if (snapshot.availableRegisters.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  Text(
                    sw ? 'REJISTA' : 'REGISTER',
                    style: SqText.sectionLabel,
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      SqFilterChip(
                        label: sw ? 'Zote' : 'All registers',
                        selected: _registerFilter == null,
                        onTap: () {
                          setState(() {
                            _registerFilter = null;
                            _selectedBucket = null;
                          });
                          setModal(() {});
                        },
                      ),
                      for (final reg in snapshot.availableRegisters)
                        SqFilterChip(
                          label: reg,
                          selected: _registerFilter == reg,
                          onTap: () {
                            setState(() {
                              _registerFilter = reg;
                              _selectedBucket = null;
                            });
                            setModal(() {});
                          },
                        ),
                    ],
                  ),
                ],
                if (_hasActiveFilters) ...[
                  const SizedBox(height: 18),
                  SqOutlinedActionButton(
                    label: sw ? 'Ondoa vichujio vyote' : 'Reset all filters',
                    onPressed: () {
                      setState(() {
                        _staffFilter = null;
                        _registerFilter = null;
                        _groupByDay = false;
                        _selectedBucket = null;
                      });
                      Navigator.of(ctx).pop();
                    },
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _openExportSheet(
    PosLocalStore store,
    SquareSalesSnapshot snapshot,
  ) async {
    final sw = store.languageCode == 'sw';
    final currency = store.profile.currency;

    await showSqModalSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        top: false,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SqModalHeader(
                title: sw ? 'Chapisha au hamisha ripoti' : 'Export sales report',
                subtitle: snapshot.periodHeadline,
              ),
              SqRow(
                leading: Icon(SqIcons.print, size: 21, color: SqColors.ink),
                title: sw
                    ? 'Chapisha PDF (Muhtasari wa mauzo)'
                    : 'Print Sales Summary PDF',
                subtitle: sw
                    ? 'Chapisha ripoti ya kipindi hiki'
                    : 'Print the selected period',
                showChevron: true,
                onTap: () {
                  Navigator.of(ctx).pop();
                  _printOrSharePdf(store, snapshot, currency, printMode: true);
                },
              ),
              SqRow(
                leading: Icon(SqIcons.share, size: 21, color: SqColors.ink),
                title: sw ? 'Shiriki PDF' : 'Share Sales Summary PDF',
                subtitle: sw
                    ? 'Tuma kwa WhatsApp, barua pepe au hifadhi'
                    : 'Send via WhatsApp, email, or files',
                showChevron: true,
                onTap: () {
                  Navigator.of(ctx).pop();
                  _printOrSharePdf(store, snapshot, currency, printMode: false);
                },
              ),
              SqRow(
                leading:
                    Icon(SqIcons.ticket, size: 21, color: SqColors.ink),
                title: sw ? 'Hamisha CSV' : 'Export Sales CSV',
                subtitle: sw
                    ? 'Jedwali la Excel la miamala ya kipindi hiki'
                    : 'Spreadsheet rows for active period',
                showChevron: true,
                onTap: () {
                  Navigator.of(ctx).pop();
                  _exportCsv(snapshot, currency, sw, saveToDevice: false);
                },
              ),
              SqRow(
                leading: Icon(Icons.download_rounded,
                    size: 21, color: SqColors.ink),
                title: sw ? 'Hifadhi CSV kwenye kifaa' : 'Save Sales CSV to device',
                showChevron: true,
                showDivider: false,
                onTap: () {
                  Navigator.of(ctx).pop();
                  _exportCsv(snapshot, currency, sw, saveToDevice: true);
                },
              ),
              const SizedBox(height: 12),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _printOrSharePdf(
    PosLocalStore store,
    SquareSalesSnapshot snapshot,
    String currency, {
    required bool printMode,
  }) async {
    if (_exporting) return;
    final sw = store.languageCode == 'sw';
    setState(() => _exporting = true);
    try {
      final pdfCtx = ReportPdfContext.fromStore(
        store,
        period: snapshot.periodHeadline,
        filterSummary: snapshot.comparisonLabel,
      );
      final bytes = await SquareSalesPdfBuilder.buildSalesSummaryPdf(
        snapshot: snapshot,
        pdfContext: pdfCtx,
        currency: currency,
        taxSettings: store.taxSettings,
      );
      final stamp = DateFormat('yyyyMMdd').format(snapshot.anchorDate);
      final fileName = 'sales_summary_${_range.name}_$stamp.pdf';
      if (printMode) {
        await Printing.layoutPdf(
          name: fileName,
          onLayout: (_) async => bytes,
        );
      } else {
        await Printing.sharePdf(bytes: bytes, filename: fileName);
      }
    } catch (e) {
      if (mounted) {
        showSqToast(
          context,
          sw ? 'Imeshindikana kutengeneza PDF: $e' : 'PDF export failed: $e',
          isError: true,
        );
      }
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  Future<void> _exportCsv(
    SquareSalesSnapshot snapshot,
    String currency,
    bool sw, {
    bool saveToDevice = false,
  }) async {
    final buf = StringBuffer()
      ..writeln(
        'Receipt,Date,Time,Staff,Register,Customer,PaymentMethod,Discount,Total',
      );
    for (final o in snapshot.activeOrders) {
      final cust = (o.customerName ?? '').replaceAll('"', '""');
      final method = o.paymentMethod.replaceAll('"', '""');
      final staff = o.cashierName.replaceAll('"', '""');
      final reg = o.register.replaceAll('"', '""');
      buf.writeln(
        '"${o.receiptNo}","${o.date}","${o.time}","$staff","$reg","$cust","$method",${(o.discountAmount ?? 0).toStringAsFixed(2)},${o.total.toStringAsFixed(2)}',
      );
    }
    final bytes = Uint8List.fromList(buf.toString().codeUnits);
    final stamp = DateFormat('yyyyMMdd').format(snapshot.anchorDate);
    final fileName = 'sales_${_range.name}_$stamp.csv';
    if (saveToDevice) {
      await SquareReportExporter.saveBytes(context, bytes, fileName);
    } else {
      await SquareReportExporter.shareBytes(
        context,
        bytes,
        fileName,
        'text/csv',
        snapshot.periodHeadline,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    SqThemeScope.watch(context);
    final store = context.watch<PosLocalStore>();
    final sw = store.languageCode == 'sw';
    final currency = store.profile.currency;
    final canReports = store.hasPermission('View Reports');
    final isWide = MediaQuery.sizeOf(context).width >= 900;

    final snapshot = SquareSalesSnapshot.compute(
      orders: store.orders,
      taxSettings: store.taxSettings,
      range: _range,
      languageCode: store.languageCode,
      anchorDate: _anchorDate,
      staffFilter: _staffFilter,
      registerFilter: _registerFilter,
      groupByDay: _groupByDay,
      expenses: store.expenses,
      inventory: store.inventory,
      customers: store.customers,
    );

    final openShift = store.openShift;

    final filterParts = <String>[
      _staffFilter ?? (store.activeStoreName.trim().isNotEmpty
          ? store.activeStoreName.trim()
          : (sw ? 'Wafanyakazi wote' : 'All Staff')),
      if (_registerFilter != null) _registerFilter!,
      if (_groupByDay) (sw ? 'Kwa siku' : 'Daily'),
      snapshot.comparisonLabel,
    ];

    final mainColumn = Column(
      children: [
        // 1. Real Square Sales Report Header (`Sales` left | filter + calendar + export right)
        SqTopBar(
          title: sw ? 'Mauzo' : 'Sales',
          showDivider: false,
          actions: [
            if (canReports) ...[
              SqCircleButton(
                icon: SqIcons.filter,
                tooltip: sw ? 'Vichujio vya ripoti' : 'Report filters',
                backgroundColor:
                    _hasActiveFilters ? SqColors.primary : SqColors.controlFill,
                iconColor:
                    _hasActiveFilters ? SqColors.onPrimary : SqColors.ink,
                onTap: () => _openFilterSheet(store, snapshot),
              ),
              const SizedBox(width: 8),
              SqCircleButton(
                icon: SqIcons.calendar,
                tooltip: sw ? 'Chagua tarehe' : 'Select date',
                onTap: _pickAnchorDate,
              ),
              const SizedBox(width: 8),
              SqCircleButton(
                icon: SqIcons.share,
                tooltip: sw ? 'Chapisha / Hamisha' : 'Print or export',
                onTap: _exporting
                    ? null
                    : () => _openExportSheet(store, snapshot),
              ),
            ],
          ],
        ),
        if (_exporting) const LinearProgressIndicator(minHeight: 2),

        if (!canReports)
          Expanded(
            child: _RestrictedReportsBody(
              store: store,
              snapshot: snapshot,
              sw: sw,
            ),
          )
        else ...[
          // 2. Date Headline & Filter/Comparison Context
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 2, 16, 8),
            child: Row(
              children: [
                Expanded(
                  child: InkWell(
                    onTap: () => _openFilterSheet(store, snapshot),
                    borderRadius: BorderRadius.circular(SqRadius.sm),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Flexible(
                                child: Text(
                                  snapshot.periodHeadline,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: SqText.rowTitle.copyWith(
                                    fontSize: 15.5,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 4),
                              Icon(
                                SqIcons.chevronDown,
                                size: 16,
                                color: SqColors.inkMuted,
                              ),
                            ],
                          ),
                          const SizedBox(height: 2),
                          Text(
                            filterParts.join(' · '),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: SqText.caption,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),

          // 3. Exact Square `1D | 1W | 1M | 3M | 1Y` Evenly-Spaced Underline Tabs
          SqModeTabs(
            tabs: _rangeLabels,
            selectedIndex: _ranges.indexOf(_range),
            evenlySpaced: true,
            onSelected: (index) {
              setState(() {
                _range = _ranges[index];
                _selectedBucket = null;
              });
            },
          ),

          // 4. Scrollable Real Square Report Canvas
          Expanded(
            child: ListView(
              padding: const EdgeInsets.only(bottom: 32),
              children: [
                // A. SALES OVERVIEW (3x2 hairline rows, value top -> label middle -> delta bottom)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 18, 16, 8),
                  child: Text(
                    sw ? 'MUHTASARI WA MAUZO' : 'SALES OVERVIEW',
                    style: SqText.sectionLabel,
                  ),
                ),
                _SalesOverviewGrid(
                  snapshot: snapshot,
                  currency: currency,
                  sw: sw,
                ),

                const SizedBox(height: 10),
                Divider(
                  height: 1,
                  thickness: 1,
                  color: SqColors.divider,
                ),

                // B. GROSS SALES COMPARISON & INTERACTIVE MONOCHROME BAR CHART
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 18, 16, 16),
                  child: _GrossSalesChartSection(
                    snapshot: snapshot,
                    currency: currency,
                    sw: sw,
                    selectedBucket: _selectedBucket,
                    onSelectBucket: (i) {
                      HapticFeedback.selectionClick();
                      setState(() {
                        _selectedBucket = _selectedBucket == i ? null : i;
                      });
                    },
                  ),
                ),

                // C. FACTUAL REPORTS DIRECTORY (real Square drill-downs, zero AI fluff)
                SqSectionHeader(
                  title: sw ? 'RIPOTI' : 'REPORTS',
                  subtleBackground: true,
                ),
                SqRow(
                  title: sw ? 'Muhtasari wa mauzo' : 'Sales Summary',
                  subtitle: snapshot.paymentMix.isNotEmpty
                      ? snapshot.paymentMix
                          .take(2)
                          .map((p) => '${p.label} ${(p.share * 100).toStringAsFixed(0)}%')
                          .join(' · ')
                      : (sw ? 'Mapato, punguzo, na kodi' : 'Gross, net, discounts & tax'),
                  trailingText: formatMoney(snapshot.totalCollected, currency),
                  showChevron: true,
                  onTap: () => _openReport(
                    context,
                    ReportData.sales,
                    'Sales Summary',
                  ),
                ),
                SqRow(
                  title: sw ? 'Mauzo ya bidhaa' : 'Item Sales',
                  trailingText: snapshot.topItems.isNotEmpty
                      ? snapshot.topItems.first.name
                      : null,
                  showChevron: true,
                  onTap: () => _openReport(
                    context,
                    ReportData.items,
                    'Items Report',
                  ),
                ),
                SqRow(
                  title: sw ? 'Droo za fedha' : 'Cash Drawers',
                  subtitle: openShift != null
                      ? '${openShift.register} · ${sw ? 'Zamu wazi' : 'Shift open'}'
                      : (sw ? 'Hakuna zamu iliyo wazi' : 'No open shift'),
                  showChevron: true,
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const SquareCashDrawerScreen(),
                      ),
                    );
                  },
                ),
                SqRow(
                  title: sw ? 'Faida na hasara' : 'Profit & Loss',
                  trailingText: formatMoney(snapshot.netProfit, currency),
                  showChevron: true,
                  onTap: () => _openReport(
                    context,
                    ReportData.profitLoss,
                    'Financial Statement (P&L)',
                    group: ReportGroup.accounting,
                  ),
                ),
                SqRow(
                  title: sw ? 'Ripoti zote' : 'All Reports',
                  titleColor: SqColors.accentBlue,
                  trailingText: '${posReports.length}',
                  showChevron: true,
                  showDivider: false,
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const SquareReportsHubScreen(),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        ],
      ],
    );

    return Scaffold(
      backgroundColor: SqColors.canvas,
      body: isWide && canReports
          ? Row(
              children: [
                _TabletReportsRail(
                  sw: sw,
                  onItemSales: () => _openReport(
                    context,
                    ReportData.items,
                    'Items Report',
                  ),
                  onAllReports: () {
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const SquareReportsHubScreen(),
                      ),
                    );
                  },
                  onCashDrawer: () {
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const SquareCashDrawerScreen(),
                      ),
                    );
                  },
                  onDrawerHistory: () => _openReport(
                    context,
                    ReportData.shifts,
                    'Register Shifts',
                    group: ReportGroup.accounting,
                  ),
                ),
                VerticalDivider(
                  width: 1,
                  thickness: 1,
                  color: SqColors.divider,
                ),
                Expanded(child: mainColumn),
              ],
            )
          : mainColumn,
    );
  }
}

class _RestrictedReportsBody extends StatelessWidget {
  const _RestrictedReportsBody({
    required this.store,
    required this.snapshot,
    required this.sw,
  });

  final PosLocalStore store;
  final SquareSalesSnapshot snapshot;
  final bool sw;

  @override
  Widget build(BuildContext context) {
    final storeName = store.activeStoreName.trim().isEmpty
        ? (sw ? 'Duka Langu' : 'My Store')
        : store.activeStoreName.trim();
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: SqColors.canvas,
            borderRadius: BorderRadius.circular(SqRadius.md),
            border: Border.all(color: SqColors.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(storeName, style: SqText.modalTitle),
              const SizedBox(height: 6),
              Text(
                '${sw ? 'Miamala ya leo' : 'Today\'s transactions'}: ${snapshot.salesCount.current.toStringAsFixed(0)}',
                style: SqText.rowAmount,
              ),
              const SizedBox(height: 14),
              SqPrimaryPillButton(
                height: 46,
                label: sw ? 'Tazama miamala' : 'View transactions',
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) =>
                          const SquareTransactionsScreen(showBack: true),
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Exact Square `SALES OVERVIEW` 3x2 hairline metric grid matching 08_reports_dashboard.png.
class _SalesOverviewGrid extends StatelessWidget {
  const _SalesOverviewGrid({
    required this.snapshot,
    required this.currency,
    required this.sw,
  });

  final SquareSalesSnapshot snapshot;
  final String currency;
  final bool sw;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        children: [
          _OverviewPairRow(
            left: _OverviewCell(
              label: sw ? 'Mauzo ghafi' : 'Gross sales',
              value: formatMoney(snapshot.grossSales.current, currency),
              metric: snapshot.grossSales,
              currency: currency,
            ),
            right: _OverviewCell(
              label: sw ? 'Mauzo halisi' : 'Net sales',
              value: formatMoney(snapshot.netSales.current, currency),
              metric: snapshot.netSales,
              currency: currency,
            ),
          ),
          Divider(height: 1, thickness: 1, color: SqColors.hairline),
          _OverviewPairRow(
            left: _OverviewCell(
              label: sw ? 'Mauzo' : 'Sales',
              value: snapshot.salesCount.current.toStringAsFixed(0),
              metric: snapshot.salesCount,
              currency: currency,
              isCount: true,
            ),
            right: _OverviewCell(
              label: sw ? 'Wastani' : 'Average sale',
              value: formatMoney(snapshot.averageSale.current, currency),
              metric: snapshot.averageSale,
              currency: currency,
            ),
          ),
          Divider(height: 1, thickness: 1, color: SqColors.hairline),
          _OverviewPairRow(
            left: _OverviewCell(
              label: sw ? 'Marejesho' : 'Refunds',
              value: formatMoney(snapshot.refunds.current, currency),
              metric: snapshot.refunds,
              currency: currency,
            ),
            right: _OverviewCell(
              label: sw ? 'Punguzo' : 'Discounts',
              value: formatMoney(snapshot.discounts.current, currency),
              metric: snapshot.discounts,
              currency: currency,
            ),
          ),
        ],
      ),
    );
  }
}

class _OverviewPairRow extends StatelessWidget {
  const _OverviewPairRow({required this.left, required this.right});

  final Widget left;
  final Widget right;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: left),
        const SizedBox(width: 14),
        Expanded(child: right),
      ],
    );
  }
}

class _OverviewCell extends StatelessWidget {
  const _OverviewCell({
    required this.label,
    required this.value,
    required this.metric,
    required this.currency,
    this.isCount = false,
  });

  final String label;
  final String value;
  final SqSalesMetric metric;
  final String currency;
  final bool isCount;

  @override
  Widget build(BuildContext context) {
    final String deltaText;
    final Color deltaColor;
    if (metric.isNeutral) {
      deltaText = '0%';
      deltaColor = SqColors.inkMuted;
    } else {
      final sign = metric.delta >= 0 ? '+' : '−';
      final mag = isCount
          ? metric.delta.abs().toStringAsFixed(0)
          : formatMoney(metric.delta.abs(), currency);
      final pct = metric.deltaPercent;
      deltaText = pct == null
          ? '$sign$mag'
          : '$sign$mag (${pct >= 0 ? '+' : ''}${pct.toStringAsFixed(1)}%)';
      deltaColor =
          metric.isFavorable ? SqColors.positiveFg : SqColors.negativeFg;
    }

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: SqAnimatedAmount(
              text: value,
              style: SqText.kpiValue.copyWith(
                fontSize: 21,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: SqText.rowSubtitle.copyWith(fontSize: 13),
          ),
          const SizedBox(height: 4),
          Text(
            deltaText,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: SqText.caption.copyWith(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: deltaColor,
            ),
          ),
        ],
      ),
    );
  }
}

/// Interactive monochrome Square comparison bar chart (Current black vs Previous soft gray).
class _GrossSalesChartSection extends StatelessWidget {
  const _GrossSalesChartSection({
    required this.snapshot,
    required this.currency,
    required this.sw,
    required this.selectedBucket,
    required this.onSelectBucket,
  });

  final SquareSalesSnapshot snapshot;
  final String currency;
  final bool sw;
  final int? selectedBucket;
  final ValueChanged<int> onSelectBucket;

  @override
  Widget build(BuildContext context) {
    final buckets = snapshot.buckets;
    double maxVal = 0;
    for (final b in buckets) {
      maxVal = math.max(maxVal, math.max(b.currentAmount, b.previousAmount));
    }
    final effectiveMax = maxVal <= 0 ? 1.0 : maxVal;
    final active = (selectedBucket != null &&
            selectedBucket! >= 0 &&
            selectedBucket! < buckets.length)
        ? buckets[selectedBucket!]
        : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(snapshot.chartTitle, style: SqText.sectionLabel),
        const SizedBox(height: 12),
        // Exact Square comparison legend (solid black vs muted gray dot)
        Row(
          children: [
            Expanded(
              child: _ChartLegendBlock(
                dotColor: SqColors.primary,
                label: snapshot.currentLegendLabel,
                amount: formatMoney(snapshot.grossSales.current, currency),
                emphasized: true,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: _ChartLegendBlock(
                dotColor: SqColors.borderStrong,
                label: snapshot.previousLegendLabel,
                amount: formatMoney(snapshot.grossSales.previous, currency),
                emphasized: false,
              ),
            ),
          ],
        ),
        if (active != null) ...[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: SqColors.surfaceSubtle,
              borderRadius: BorderRadius.circular(SqRadius.md),
              border: Border.all(color: SqColors.divider),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    '${active.fullLabel} · ${active.orderCount} ${sw ? 'mauzo' : 'sales'}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: SqText.caption.copyWith(
                      color: SqColors.ink,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  formatMoney(active.currentAmount, currency),
                  style: SqText.rowAmount.copyWith(fontSize: 13.5),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 16),
        SizedBox(
          height: 148,
          child: Column(
            children: [
              Expanded(
                child: Stack(
                  children: [
                    // Subtle Square horizontal baseline guides
                    Column(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Divider(
                          height: 1,
                          thickness: 1,
                          color: SqColors.hairline,
                        ),
                        Divider(
                          height: 1,
                          thickness: 1,
                          color: SqColors.hairline,
                        ),
                        Divider(
                          height: 1,
                          thickness: 1,
                          color: SqColors.divider,
                        ),
                      ],
                    ),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        for (var i = 0; i < buckets.length; i++)
                          Expanded(
                            child: _InteractiveBarColumn(
                              bucket: buckets[i],
                              maxVal: effectiveMax,
                              selected: selectedBucket == i,
                              dimmed: selectedBucket != null &&
                                  selectedBucket != i,
                              onTap: () => onSelectBucket(i),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  for (var i = 0; i < buckets.length; i++)
                    Expanded(
                      child: Text(
                        buckets[i].label,
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        overflow: TextOverflow.clip,
                        style: SqText.caption.copyWith(
                          fontSize: buckets.length > 8 ? 9.5 : 11,
                          fontWeight: selectedBucket == i
                              ? FontWeight.w700
                              : FontWeight.w400,
                          color: selectedBucket == i
                              ? SqColors.ink
                              : SqColors.inkMuted,
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ChartLegendBlock extends StatelessWidget {
  const _ChartLegendBlock({
    required this.dotColor,
    required this.label,
    required this.amount,
    required this.emphasized,
  });

  final Color dotColor;
  final String label;
  final String amount;
  final bool emphasized;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                color: dotColor,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: SqText.caption,
              ),
            ),
          ],
        ),
        const SizedBox(height: 3),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            amount,
            style: SqText.rowAmount.copyWith(
              fontSize: 16,
              fontWeight: emphasized ? FontWeight.w700 : FontWeight.w500,
              color: emphasized ? SqColors.ink : SqColors.inkMuted,
            ),
          ),
        ),
      ],
    );
  }
}

class _InteractiveBarColumn extends StatelessWidget {
  const _InteractiveBarColumn({
    required this.bucket,
    required this.maxVal,
    required this.selected,
    required this.dimmed,
    required this.onTap,
  });

  final SqSalesBucket bucket;
  final double maxVal;
  final bool selected;
  final bool dimmed;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final curRatio = (bucket.currentAmount / maxVal).clamp(0.0, 1.0);
    final prevRatio = (bucket.previousAmount / maxVal).clamp(0.0, 1.0);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final maxH = math.max(12.0, constraints.maxHeight - 6);
          final curH = curRatio > 0 ? math.max(4.0, curRatio * maxH) : 2.0;
          final prevH = prevRatio > 0 ? math.max(4.0, prevRatio * maxH) : 0.0;
          final compact = constraints.maxWidth < 18;
          final prevWidth = compact ? 3.0 : 6.0;
          final gap = compact ? 1.0 : 2.0;
          final curWidth = compact
              ? (prevH > 0 ? 4.5 : 7.0)
              : (prevH > 0 ? 10.0 : 14.0);
          return Padding(
            padding: EdgeInsets.symmetric(horizontal: compact ? 0.5 : 2),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                if (prevH > 0) ...[
                  AnimatedContainer(
                    duration: SqMotion.medium,
                    curve: SqMotion.curve,
                    width: prevWidth,
                    height: prevH,
                    decoration: BoxDecoration(
                      color: SqColors.border,
                      borderRadius: const BorderRadius.vertical(
                        top: Radius.circular(3),
                      ),
                    ),
                  ),
                  SizedBox(width: gap),
                ],
                AnimatedContainer(
                  duration: SqMotion.medium,
                  curve: SqMotion.curve,
                  width: curWidth,
                  height: curH,
                  decoration: BoxDecoration(
                    color: curRatio <= 0
                        ? SqColors.hairline
                        : selected
                            ? SqColors.accentBlue
                            : dimmed
                                ? SqColors.inkTertiary
                                : SqColors.primary,
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(3),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _TabletReportsRail extends StatelessWidget {
  const _TabletReportsRail({
    required this.sw,
    required this.onItemSales,
    required this.onAllReports,
    required this.onCashDrawer,
    required this.onDrawerHistory,
  });

  final bool sw;
  final VoidCallback onItemSales;
  final VoidCallback onAllReports;
  final VoidCallback onCashDrawer;
  final VoidCallback onDrawerHistory;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 220,
      color: SqColors.surfaceSubtle,
      child: SafeArea(
        right: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(12, 16, 12, 24),
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              child: Text(
                sw ? 'RIPOTI' : 'REPORTS',
                style: SqText.sectionLabel,
              ),
            ),
            const SizedBox(height: 6),
            _RailItem(
              label: sw ? 'Muhtasari wa mauzo' : 'Sales Summary',
              icon: SqIcons.reportsActive,
              active: true,
              onTap: () {},
            ),
            _RailItem(
              label: sw ? 'Mauzo ya bidhaa' : 'Item Sales',
              icon: SqIcons.items,
              onTap: onItemSales,
            ),
            _RailItem(
              label: sw ? 'Ripoti zote' : 'All Reports',
              icon: Icons.folder_copy_outlined,
              onTap: onAllReports,
            ),
            _RailItem(
              label: sw ? 'Droo ya fedha' : 'Cash Drawer',
              icon: SqIcons.register,
              onTap: onCashDrawer,
            ),
            _RailItem(
              label: sw ? 'Historia ya zamu' : 'Drawer History',
              icon: Icons.history_rounded,
              onTap: onDrawerHistory,
            ),
          ],
        ),
      ),
    );
  }
}

class _RailItem extends StatelessWidget {
  const _RailItem({
    required this.label,
    required this.icon,
    this.active = false,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Material(
        color: active ? SqColors.surface : Colors.transparent,
        borderRadius: BorderRadius.circular(SqRadius.md),
        child: InkWell(
          borderRadius: BorderRadius.circular(SqRadius.md),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
            decoration: active
                ? BoxDecoration(
                    borderRadius: BorderRadius.circular(SqRadius.md),
                    border: Border.all(color: SqColors.border, width: 1),
                  )
                : null,
            child: Row(
              children: [
                Icon(
                  icon,
                  size: 18,
                  color: active ? SqColors.accentBlue : SqColors.inkSecondary,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: SqText.rowTitle.copyWith(
                      fontSize: 13.5,
                      fontWeight: active ? FontWeight.w600 : FontWeight.w500,
                      color: active ? SqColors.ink : SqColors.inkSecondary,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
