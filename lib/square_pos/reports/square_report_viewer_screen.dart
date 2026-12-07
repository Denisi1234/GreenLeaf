import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../l10n/app_strings.dart';
import '../../service/pos_local_store.dart';
import '../../service/store_models.dart';
import '../../ui/reports/pos_report_catalog.dart';
import '../../ui/reports/pos_report_data.dart';
import '../../utils/currency_formatter.dart';
import '../../utils/quantity_formatter.dart';
import '../core/square_core.dart';
import '../items/square_items_screen.dart';
import '../more/square_accounting_pages.dart';
import '../more/square_cash_drawer_screen.dart';
import '../more/square_expenses_screen.dart';
import '../more/square_suppliers_screen.dart';
import '../settings/square_tax_settings_screen.dart';
import 'square_report_chart_canvas.dart';
import 'square_report_export.dart';

enum _ViewerRange {
  today,
  yesterday,
  w1,
  m1,
  thisMonth,
  lastMonth,
  m3,
  thisQuarter,
  lastQuarter,
  thisYear,
  lastYear,
  y1,
  all,
  custom,
}

/// Interactive Square POS Mobile Report Viewer restoring every legacy capability
/// cleanly in Square monochrome:
/// - Multi-store snapshot loader (`StoreSnapshot`)
/// - 11 Preset date periods + custom range
/// - Dynamic `filterOptions` entity selection
/// - Live search, sortable columns, List / DataTable view toggle, pagination
/// - Column chooser & Cost/Profit privacy toggle
/// - Monochrome bar chart for Graphical reports (`report.chart`)
/// - Record detail sheet on row tap & contextual action shortcuts
/// - Print PDF, Share PDF, CSV, Excel (.xls), Copy CSV, Save, JSON/XML/TXT/SQL
class SquareReportViewerScreen extends StatefulWidget {
  const SquareReportViewerScreen({
    super.key,
    required this.report,
  });

  final PosReport report;

  @override
  State<SquareReportViewerScreen> createState() =>
      _SquareReportViewerScreenState();
}

class _SquareReportViewerScreenState extends State<SquareReportViewerScreen> {
  static const int _pageSize = 50;

  _ViewerRange _range = _ViewerRange.m1;
  DateTimeRange? _customRange;
  String? _selection;
  final TextEditingController _searchCtrl = TextEditingController();
  String _searchQuery = '';
  bool _showSearch = false;
  bool _tableMode = false;
  int? _sortColumn;
  bool _sortAscending = false;
  int _page = 0;
  final Set<String> _hiddenColumns = <String>{};

  bool _loadingStores = false;
  String? _storeError;
  List<StoreSnapshot> _storeSnapshots = const <StoreSnapshot>[];

  @override
  void initState() {
    super.initState();
    if (widget.report.isMultiStore) {
      _loadStores();
    }
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadStores() async {
    setState(() {
      _loadingStores = true;
      _storeError = null;
    });
    try {
      final snapshots =
          await context.read<PosLocalStore>().loadAllStoreSnapshots();
      if (!mounted) return;
      setState(() {
        _storeSnapshots = snapshots;
        _loadingStores = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _storeError = e.toString();
        _loadingStores = false;
      });
    }
  }

  (DateTime?, DateTime?) _resolveBounds() {
    final now = DateTime.now();
    final todayStart = DateTime(now.year, now.month, now.day);
    final todayEnd = DateTime(now.year, now.month, now.day, 23, 59, 59);
    final qStartMonth = ((now.month - 1) ~/ 3) * 3 + 1;

    switch (_range) {
      case _ViewerRange.today:
        return (todayStart, todayEnd);
      case _ViewerRange.yesterday:
        final y = todayStart.subtract(const Duration(days: 1));
        return (y, DateTime(y.year, y.month, y.day, 23, 59, 59));
      case _ViewerRange.w1:
        return (todayStart.subtract(const Duration(days: 6)), todayEnd);
      case _ViewerRange.m1:
        return (todayStart.subtract(const Duration(days: 29)), todayEnd);
      case _ViewerRange.thisMonth:
        return (DateTime(now.year, now.month, 1), todayEnd);
      case _ViewerRange.lastMonth:
        final s = DateTime(now.year, now.month - 1, 1);
        final e = DateTime(now.year, now.month, 0, 23, 59, 59);
        return (s, e);
      case _ViewerRange.m3:
        return (todayStart.subtract(const Duration(days: 89)), todayEnd);
      case _ViewerRange.thisQuarter:
        return (DateTime(now.year, qStartMonth, 1), todayEnd);
      case _ViewerRange.lastQuarter:
        final s = DateTime(now.year, qStartMonth - 3, 1);
        final e = DateTime(now.year, qStartMonth, 0, 23, 59, 59);
        return (s, e);
      case _ViewerRange.thisYear:
        return (DateTime(now.year, 1, 1), todayEnd);
      case _ViewerRange.lastYear:
        return (
          DateTime(now.year - 1, 1, 1),
          DateTime(now.year - 1, 12, 31, 23, 59, 59),
        );
      case _ViewerRange.y1:
        return (DateTime(now.year, now.month - 11, 1), todayEnd);
      case _ViewerRange.all:
        return (null, null);
      case _ViewerRange.custom:
        return (
          _customRange?.start,
          _customRange != null
              ? DateTime(
                  _customRange!.end.year,
                  _customRange!.end.month,
                  _customRange!.end.day,
                  23,
                  59,
                  59,
                )
              : null,
        );
    }
  }

  String _rangeLabel(_ViewerRange r, bool sw) {
    return switch (r) {
      _ViewerRange.today => sw ? 'Leo' : 'Today',
      _ViewerRange.yesterday => sw ? 'Jana' : 'Yesterday',
      _ViewerRange.w1 => sw ? 'Siku 7 zilizopita' : 'Last 7 days',
      _ViewerRange.m1 => sw ? 'Siku 30 zilizopita' : 'Last 30 days',
      _ViewerRange.thisMonth => sw ? 'Mwezi huu' : 'This month',
      _ViewerRange.lastMonth => sw ? 'Mwezi uliopita' : 'Last month',
      _ViewerRange.m3 => sw ? 'Siku 90 zilizopita' : 'Last 90 days',
      _ViewerRange.thisQuarter => sw ? 'Robo hii' : 'This quarter',
      _ViewerRange.lastQuarter => sw ? 'Robo iliyopita' : 'Last quarter',
      _ViewerRange.thisYear => sw ? 'Mwaka huu' : 'This year',
      _ViewerRange.lastYear => sw ? 'Mwaka uliopita' : 'Last year',
      _ViewerRange.y1 => sw ? 'Miezi 12' : 'Last 12 months',
      _ViewerRange.all => sw ? 'Tarehe zote' : 'All time',
      _ViewerRange.custom => sw ? 'Tarehe maalum' : 'Custom range',
    };
  }

  String _formatDateSafe(String pattern, String lang, DateTime dt) {
    try {
      return DateFormat(pattern, lang).format(dt);
    } catch (_) {
      return DateFormat(pattern).format(dt);
    }
  }

  String _periodHeadline(bool sw, String lang) {
    final (start, end) = _resolveBounds();
    if (widget.report.isSnapshot) {
      return sw ? 'Hali ya sasa' : 'Current snapshot';
    }
    if (start == null || end == null) {
      return sw ? 'Tarehe zote' : 'All time';
    }
    if (start.year == end.year &&
        start.month == end.month &&
        start.day == end.day) {
      return _formatDateSafe('MMM d, yyyy', lang, start);
    }
    return '${_formatDateSafe('MMM d', lang, start)} – ${_formatDateSafe('MMM d, yyyy', lang, end)}';
  }

  Future<void> _pickCustomRange() async {
    final now = DateTime.now();
    final (start, end) = _resolveBounds();
    final initial = _customRange ??
        DateTimeRange(
          start: start ?? now.subtract(const Duration(days: 29)),
          end: end ?? now,
        );
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime(now.year + 1, 12, 31),
      initialDateRange: initial,
    );
    if (picked != null && mounted) {
      setState(() {
        _customRange = picked;
        _range = _ViewerRange.custom;
        _page = 0;
      });
    }
  }

  bool _isCostOrProfit(String label) =>
      RegExp(r'cost|profit|gharama|faida', caseSensitive: false)
          .hasMatch(label);

  List<int> _visibleColumns(ReportTable table) => [
        for (var i = 0; i < table.columns.length; i++)
          if (!_hiddenColumns.contains(table.columns[i].label)) i,
      ];

  List<List<Object?>> _processedRows(ReportTable table) {
    var rows = table.rows;
    final q = _searchQuery.trim().toLowerCase();
    if (q.isNotEmpty) {
      rows = rows
          .where(
            (r) => r.any(
              (cell) => cell?.toString().toLowerCase().contains(q) ?? false,
            ),
          )
          .toList();
    }
    final sort = _sortColumn;
    if (sort != null && sort < table.columns.length) {
      final sorted = [...rows];
      sorted.sort((a, b) {
        final av = sort < a.length ? a[sort] : null;
        final bv = sort < b.length ? b[sort] : null;
        final int cmp;
        if (av is num && bv is num) {
          cmp = av.compareTo(bv);
        } else if (av == null && bv == null) {
          cmp = 0;
        } else if (av == null) {
          cmp = -1;
        } else if (bv == null) {
          cmp = 1;
        } else {
          cmp = av
              .toString()
              .toLowerCase()
              .compareTo(bv.toString().toLowerCase());
        }
        return _sortAscending ? cmp : -cmp;
      });
      rows = sorted;
    }
    return rows;
  }

  String _formatCell(Object? value, ReportColumn col, String currency) {
    if (value == null) return '—';
    if (value is num) {
      if (col.money) {
        return formatMoney(value.toDouble(), currency);
      }
      if (value is int || value == value.roundToDouble()) {
        return NumberFormat('#,##0').format(value);
      }
      return formatQuantity(value.toDouble());
    }
    final text = value.toString().trim();
    return text.isEmpty ? '—' : text;
  }

  ReportTable _filteredExportTable(
    ReportTable localized,
    List<int> visibleCols,
    List<List<Object?>> rows,
  ) {
    if (visibleCols.isEmpty) return localized;
    return ReportTable(
      [for (final i in visibleCols) localized.columns[i]],
      [
        for (final row in rows)
          [for (final i in visibleCols) i < row.length ? row[i] : null],
      ],
      chartColumn: localized.chartColumn,
      note: localized.note,
    );
  }

  ({String label, VoidCallback onPressed})? _contextualAction(bool sw) {
    Widget? target;
    late String label;
    switch (widget.report.data) {
      case ReportData.cashUp:
      case ReportData.shifts:
      case ReportData.registers:
        label = sw ? 'Fungua droo ya fedha' : 'Open cash drawer';
        target = const SquareCashDrawerScreen();
      case ReportData.suppliers:
      case ReportData.supplierDetail:
      case ReportData.receivings:
        label = sw ? 'Simamia wasambazaji' : 'Manage suppliers';
        target = const SquareSuppliersScreen();
      case ReportData.taxes:
      case ReportData.salesTaxes:
      case ReportData.taxCompliance:
        label = sw ? 'Mipangilio ya kodi' : 'Tax settings';
        target = const SquareTaxSettingsScreen();
      case ReportData.expenses:
      case ReportData.expenseDetail:
      case ReportData.expensePayments:
        label = sw ? 'Simamia matumizi' : 'Manage expenses';
        target = const SquareExpensesScreen();
      case ReportData.trialBalance:
        label = sw ? 'Orodha ya akaunti' : 'Chart of accounts';
        target = const SquareChartOfAccountsScreen();
      case ReportData.assets:
        label = sw ? 'Mali za kudumu' : 'Fixed assets';
        target = const SquareFixedAssetsScreen();
      case ReportData.bank:
      case ReportData.reconciliation:
        label = sw ? 'Maridhiano ya benki' : 'Bank reconciliation';
        target = const SquareBankReconciliationScreen();
      case ReportData.lowInventory:
      case ReportData.outOfStock:
      case ReportData.inventory:
        label = sw ? 'Simamia stoo' : 'Manage items';
        target = const SquareItemsScreen();
      default:
        return null;
    }
    return (
      label: label,
      onPressed: () {
        Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => target!),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    SqThemeScope.watch(context);
    final store = context.watch<PosLocalStore>();
    final strings = AppStrings.of(store.languageCode);
    final sw = strings.isSwahili;
    final currency = store.profile.currency;

    final (start, end) = _resolveBounds();
    final data = PosReportData(
      orders: store.orders,
      inventory: store.inventory,
      expenses: store.expenses,
      customers: store.customers,
      storeName: store.activeStoreName,
      shifts: store.registerShifts,
      suppliers: store.suppliers,
      receivings: store.receivings,
      tax: store.taxSettings,
      trialBalanceRows: store.trialBalance(),
      fixedAssets: store.fixedAssets,
      bankTransactions: store.bankTransactions,
      cashUpFor: store.cashUpFor,
      storeSnapshots: _storeSnapshots,
    );

    final options = widget.report.isMultiStore && _loadingStores
        ? const <String>[]
        : data.filterOptions(widget.report.data, start, end);
    final activeSelection =
        _selection != null && options.contains(_selection) ? _selection : null;

    final rawTable = data.build(
      widget.report.data,
      start: start,
      end: end,
      selection: activeSelection,
    );
    final localizedTable = rawTable.localized(strings);
    final visibleCols = _visibleColumns(localizedTable);
    final effectiveCols = visibleCols.isEmpty
        ? List<int>.generate(localizedTable.columns.length, (i) => i)
        : visibleCols;
    final rows = _processedRows(localizedTable);

    final totalPages = math.max(1, (rows.length / _pageSize).ceil());
    final safePage = _page.clamp(0, totalPages - 1);
    final pageRows = rows
        .skip(safePage * _pageSize)
        .take(_pageSize)
        .toList();

    final periodText = _periodHeadline(sw, store.languageCode);
    final exportRange = start != null && end != null
        ? DateTimeRange(start: start, end: end)
        : null;
    final filterParts = <String>[
      if (activeSelection != null) '${sw ? 'Chaguo' : 'Filter'}: $activeSelection',
      if (_searchQuery.trim().isNotEmpty)
        '${sw ? 'Tafuta' : 'Search'}: ${_searchQuery.trim()}',
    ];

    int metricCol = effectiveCols.lastWhere(
      (i) => localizedTable.columns[i].money,
      orElse: () =>
          effectiveCols.length > 1 ? effectiveCols.last : -1,
    );
    double primarySum = 0;
    var hasNumericSum = false;
    if (metricCol >= 0) {
      for (final r in rows) {
        if (metricCol < r.length && r[metricCol] is num) {
          primarySum += (r[metricCol] as num).toDouble();
          hasNumericSum = true;
        }
      }
    }

    final exportTable = _filteredExportTable(localizedTable, effectiveCols, rows);

    final quickChips = <({_ViewerRange id, String label})>[
      (id: _ViewerRange.today, label: '1D'),
      (id: _ViewerRange.w1, label: '1W'),
      (id: _ViewerRange.m1, label: '1M'),
      (id: _ViewerRange.m3, label: '3M'),
      (id: _ViewerRange.y1, label: '1Y'),
      (id: _ViewerRange.all, label: sw ? 'Zote' : 'All'),
    ];

    final ctxAction = _contextualAction(sw);
    final isGraphical = widget.report.group == ReportGroup.graphical;

    return Scaffold(
      backgroundColor: SqColors.canvas,
      body: Column(
        children: [
          SqTopBar(
            title: strings.text(widget.report.title),
            subtitle: activeSelection == null
                ? periodText
                : '$periodText · $activeSelection',
            showBack: true,
            showDivider: false,
            actions: [
              if (!isGraphical) ...[
                SqCircleButton(
                  icon: SqIcons.search,
                  tooltip: sw ? 'Tafuta' : 'Search rows',
                  onTap: () => setState(() {
                    _showSearch = !_showSearch;
                    if (!_showSearch && _searchQuery.isNotEmpty) {
                      _searchCtrl.clear();
                      _searchQuery = '';
                      _page = 0;
                    }
                  }),
                ),
                const SizedBox(width: 6),
                SqCircleButton(
                  icon: _tableMode
                      ? Icons.view_agenda_outlined
                      : Icons.table_chart_outlined,
                  tooltip: _tableMode
                      ? (sw ? 'Orodha' : 'List view')
                      : (sw ? 'Jedwali' : 'Table view'),
                  onTap: () => setState(() => _tableMode = !_tableMode),
                ),
                const SizedBox(width: 6),
              ],
              SqCircleButton(
                icon: SqIcons.share,
                tooltip: sw ? 'Chapisha / Hamisha' : 'Print & export',
                onTap: localizedTable.rows.isEmpty
                    ? null
                    : () => SquareReportExporter.showTableExportSheet(
                          context,
                          table: exportTable,
                          title: widget.report.title,
                          range: exportRange,
                          isSnapshot: widget.report.isSnapshot,
                          filterSummary: filterParts.join(' · '),
                        ),
              ),
            ],
          ),

          if (!isGraphical && _showSearch)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
              child: SqSearchField(
                controller: _searchCtrl,
                hintText: sw ? 'Tafuta kwenye ripoti...' : 'Search in report...',
                onChanged: (v) => setState(() {
                  _searchQuery = v;
                  _page = 0;
                }),
                onClear: () => setState(() {
                  _searchQuery = '';
                  _page = 0;
                }),
              ),
            ),

          // Filter & Preset toolbar strip
          SizedBox(
            height: 44,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              children: [
                if (!widget.report.isSnapshot) ...[
                  PopupMenuButton<_ViewerRange>(
                    tooltip: sw ? 'Vipindi vya haraka' : 'Preset periods',
                    onSelected: (v) => setState(() {
                      _range = v;
                      _page = 0;
                    }),
                    itemBuilder: (_) => [
                      for (final p in _ViewerRange.values)
                        if (p != _ViewerRange.custom)
                          PopupMenuItem<_ViewerRange>(
                            value: p,
                            child: Row(
                              children: [
                                if (_range == p)
                                  Icon(SqIcons.check,
                                      size: 16, color: SqColors.ink)
                                else
                                  const SizedBox(width: 16),
                                const SizedBox(width: 8),
                                Text(_rangeLabel(p, sw), style: SqText.rowTitle),
                              ],
                            ),
                          ),
                    ],
                    child: Container(
                      height: 36,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      decoration: BoxDecoration(
                        color: SqColors.surfaceMuted,
                        borderRadius: BorderRadius.circular(SqRadius.pill),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(SqIcons.calendar,
                              size: 14, color: SqColors.ink),
                          const SizedBox(width: 6),
                          Text(
                            _rangeLabel(_range, sw),
                            style: SqText.label.copyWith(fontSize: 12.5),
                          ),
                          const SizedBox(width: 2),
                          Icon(SqIcons.chevronDown,
                              size: 16, color: SqColors.inkMuted),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  for (final c in quickChips) ...[
                    SqFilterChip(
                      label: c.label,
                      selected: _range == c.id,
                      onTap: () => setState(() {
                        _range = c.id;
                        _page = 0;
                      }),
                    ),
                    const SizedBox(width: 8),
                  ],
                  SqFilterChip(
                    label: _range == _ViewerRange.custom && _customRange != null
                        ? '${DateFormat('MMM d').format(_customRange!.start)}–${DateFormat('MMM d').format(_customRange!.end)}'
                        : (sw ? 'Tarehe' : 'Custom'),
                    selected: _range == _ViewerRange.custom,
                    onTap: _pickCustomRange,
                  ),
                  const SizedBox(width: 8),
                ],
                if (!isGraphical && options.isNotEmpty) ...[
                  SqFilterChip(
                    label: activeSelection ?? (sw ? 'Chuja: Zote' : 'Filter: All'),
                    selected: activeSelection != null,
                    onTap: () => _openSelectionSheet(options, activeSelection, sw),
                  ),
                  const SizedBox(width: 8),
                ],
                if (!isGraphical && localizedTable.columns.length > 2)
                  SqFilterChip(
                    label: sw ? 'Safu (${effectiveCols.length})' : 'Columns (${effectiveCols.length})',
                    selected: _hiddenColumns.isNotEmpty,
                    onTap: () => _openColumnsSheet(localizedTable, sw),
                  ),
              ],
            ),
          ),
          Divider(height: 1, thickness: 1, color: SqColors.divider),

          if (isGraphical)
            Expanded(
              child: SquareReportChartCanvas(
                report: widget.report,
                table: localizedTable,
                rows: rows,
                currency: currency,
              ),
            )
          else if (_loadingStores)
            Expanded(
              child: Center(
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: SqColors.ink,
                ),
              ),
            )
          else if (_storeError != null)
            Expanded(
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        sw
                            ? 'Imeshindwa kupakia maduka mengi'
                            : 'Could not load multi-store snapshots',
                        style: SqText.rowTitle,
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        _storeError!,
                        style: SqText.caption,
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 16),
                      SqPrimaryPillButton(
                        label: sw ? 'Jaribu tena' : 'Retry',
                        onPressed: _loadStores,
                      ),
                    ],
                  ),
                ),
              ),
            )
          else ...[
            if (rows.isNotEmpty) ...[
              IntrinsicHeight(
                child: Row(
                  children: [
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 12,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              sw ? 'REKODI' : 'RECORDS',
                              style: SqText.sectionLabel,
                            ),
                            const SizedBox(height: 4),
                            SqAnimatedAmount(
                              text: '${rows.length}',
                              style: SqText.kpiValue,
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (hasNumericSum && metricCol >= 0) ...[
                      VerticalDivider(
                        width: 1,
                        thickness: 1,
                        color: SqColors.divider,
                      ),
                      Expanded(
                        flex: 2,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 12,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                localizedTable.columns[metricCol].label
                                    .toUpperCase(),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: SqText.sectionLabel,
                              ),
                              const SizedBox(height: 4),
                              FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: Alignment.centerLeft,
                                child: SqAnimatedAmount(
                                  text: _formatCell(
                                    primarySum,
                                    localizedTable.columns[metricCol],
                                    currency,
                                  ),
                                  style: SqText.kpiValue,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              Divider(height: 1, thickness: 1, color: SqColors.divider),
            ],
            Expanded(
              child: rows.isEmpty
                  ? _EmptyReportState(
                      sw: sw,
                      note: localizedTable.note,
                      action: ctxAction,
                    )
                  : _tableMode
                      ? _buildDataTable(
                          localizedTable,
                          effectiveCols,
                          pageRows,
                          safePage,
                          totalPages,
                          currency,
                          sw,
                        )
                      : _buildMobileList(
                          localizedTable,
                          effectiveCols,
                          metricCol,
                          pageRows,
                          safePage,
                          totalPages,
                          currency,
                          sw,
                          ctxAction,
                        ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildMobileList(
    ReportTable table,
    List<int> visibleCols,
    int metricCol,
    List<List<Object?>> pageRows,
    int page,
    int totalPages,
    String currency,
    bool sw,
    ({String label, VoidCallback onPressed})? ctxAction,
  ) {
    final chartCol = table.chartColumn;
    final showChart = widget.report.chart &&
        chartCol != null &&
        chartCol < table.columns.length;

    return ListView(
      padding: const EdgeInsets.only(bottom: 32),
      children: [
        if (showChart)
          _ViewerBarChart(
            table: table,
            chartCol: chartCol,
            rows: pageRows,
            currency: currency,
            sw: sw,
          ),
        if (table.note != null && table.note!.trim().isNotEmpty)
          _ReportNoteBanner(
            note: table.note!.trim(),
            action: ctxAction,
          ),
        for (var i = 0; i < pageRows.length; i++) ...[
          _buildRecordTile(
            table,
            visibleCols,
            metricCol,
            pageRows[i],
            currency,
            sw,
          ),
          if (i < pageRows.length - 1)
            Divider(
              height: 1,
              thickness: 1,
              indent: 16,
              endIndent: 16,
              color: SqColors.hairline,
            ),
        ],
        if (totalPages > 1)
          _PaginationBar(
            page: page,
            totalPages: totalPages,
            sw: sw,
            onPrev: page > 0 ? () => setState(() => _page = page - 1) : null,
            onNext: page < totalPages - 1
                ? () => setState(() => _page = page + 1)
                : null,
          ),
      ],
    );
  }

  Widget _buildRecordTile(
    ReportTable table,
    List<int> visibleCols,
    int metricCol,
    List<Object?> row,
    String currency,
    bool sw,
  ) {
    final titleCol = visibleCols.first;
    final primaryText = _formatCell(
      titleCol < row.length ? row[titleCol] : null,
      table.columns[titleCol],
      currency,
    );
    final rightCol = metricCol >= 0 && visibleCols.contains(metricCol)
        ? metricCol
        : -1;
    final rightText = rightCol >= 0 && rightCol != titleCol
        ? _formatCell(
            rightCol < row.length ? row[rightCol] : null,
            table.columns[rightCol],
            currency,
          )
        : null;

    final subParts = <String>[];
    for (final colIdx in visibleCols) {
      if (colIdx == titleCol || colIdx == rightCol) continue;
      final val = colIdx < row.length ? row[colIdx] : null;
      if (val == null || val.toString().trim().isEmpty) continue;
      subParts.add(
        '${table.columns[colIdx].label}: ${_formatCell(val, table.columns[colIdx], currency)}',
      );
    }

    return InkWell(
      onTap: () => _openRowDetailSheet(table, row, currency, sw),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    primaryText,
                    style: SqText.rowTitle.copyWith(fontWeight: FontWeight.w500),
                  ),
                  if (subParts.isNotEmpty) ...[
                    const SizedBox(height: 3),
                    Text(
                      subParts.join(' · '),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: SqText.rowSubtitle,
                    ),
                  ],
                ],
              ),
            ),
            if (rightText != null) ...[
              const SizedBox(width: 12),
              Text(rightText, style: SqText.rowAmount),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildDataTable(
    ReportTable table,
    List<int> visibleCols,
    List<List<Object?>> pageRows,
    int page,
    int totalPages,
    String currency,
    bool sw,
  ) {
    final chartCol = table.chartColumn;
    final showChart = widget.report.chart &&
        chartCol != null &&
        chartCol < table.columns.length;
    final sortColumnIndex =
        _sortColumn == null ? null : visibleCols.indexOf(_sortColumn!);

    return Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (showChart) ...[
                  _ViewerBarChart(
                    table: table,
                    chartCol: chartCol,
                    rows: pageRows,
                    currency: currency,
                    sw: sw,
                  ),
                  const SizedBox(height: 12),
                ],
                Container(
                  decoration: BoxDecoration(
                    color: SqColors.surface,
                    border: Border.all(color: SqColors.border, width: 1),
                    borderRadius: BorderRadius.circular(SqRadius.md),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: DataTable(
                      showCheckboxColumn: false,
                      sortColumnIndex:
                          sortColumnIndex != null && sortColumnIndex >= 0
                              ? sortColumnIndex
                              : null,
                      sortAscending: _sortAscending,
                      headingRowColor:
                          WidgetStatePropertyAll(SqColors.surfaceMuted),
                      headingRowHeight: 42,
                      dataRowMinHeight: 42,
                      dataRowMaxHeight: 54,
                      horizontalMargin: 14,
                      columnSpacing: 18,
                      dividerThickness: 0.7,
                      columns: [
                        for (final i in visibleCols)
                          DataColumn(
                            numeric: table.columns[i].money ||
                                pageRows.any(
                                  (r) => i < r.length && r[i] is num,
                                ),
                            label: Text(
                              table.columns[i].label,
                              style: SqText.label.copyWith(fontSize: 12.5),
                            ),
                            onSort: (_, ascending) => setState(() {
                              _sortColumn = i;
                              _sortAscending = ascending;
                              _page = 0;
                            }),
                          ),
                      ],
                      rows: [
                        for (final row in pageRows)
                          DataRow(
                            onSelectChanged: (_) =>
                                _openRowDetailSheet(table, row, currency, sw),
                            cells: [
                              for (final i in visibleCols)
                                DataCell(
                                  Text(
                                    _formatCell(
                                      i < row.length ? row[i] : null,
                                      table.columns[i],
                                      currency,
                                    ),
                                    style: (i < row.length && row[i] is num)
                                        ? SqText.rowAmount
                                            .copyWith(fontSize: 13.5)
                                        : SqText.rowTitle
                                            .copyWith(fontSize: 13.5),
                                  ),
                                ),
                            ],
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        if (totalPages > 1)
          _PaginationBar(
            page: page,
            totalPages: totalPages,
            sw: sw,
            onPrev: page > 0 ? () => setState(() => _page = page - 1) : null,
            onNext: page < totalPages - 1
                ? () => setState(() => _page = page + 1)
                : null,
          ),
      ],
    );
  }

  Future<void> _openSelectionSheet(
    List<String> options,
    String? current,
    bool sw,
  ) {
    return showModalBottomSheet<void>(
      context: context,
      backgroundColor: SqColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(SqRadius.sheet),
        ),
      ),
      builder: (sheetCtx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
              child: Text(
                sw ? 'Chuja ripoti' : 'Filter report',
                style: SqText.modalTitle,
              ),
            ),
            Divider(height: 1, color: SqColors.hairline),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                children: [
                  SqRow(
                    title: sw ? 'Zote' : 'All entries',
                    trailing: current == null
                        ? Icon(SqIcons.check, color: SqColors.ink)
                        : null,
                    onTap: () {
                      Navigator.pop(sheetCtx);
                      setState(() {
                        _selection = null;
                        _page = 0;
                      });
                    },
                  ),
                  for (final opt in options)
                    SqRow(
                      title: opt,
                      trailing: current == opt
                          ? Icon(SqIcons.check, color: SqColors.ink)
                          : null,
                      onTap: () {
                        Navigator.pop(sheetCtx);
                        setState(() {
                          _selection = opt;
                          _page = 0;
                        });
                      },
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openColumnsSheet(ReportTable table, bool sw) {
    final costCols = [
      for (final c in table.columns)
        if (_isCostOrProfit(c.label)) c.label,
    ];

    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: SqColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(SqRadius.sheet),
        ),
      ),
      builder: (sheetCtx) => StatefulBuilder(
        builder: (_, setModalState) {
          final allCostHidden =
              costCols.isNotEmpty && costCols.every(_hiddenColumns.contains);
          return SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    sw ? 'Safu & Faragha' : 'Columns & Privacy',
                    style: SqText.modalTitle,
                  ),
                  const SizedBox(height: 12),
                  if (costCols.isNotEmpty) ...[
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: SqColors.surfaceSubtle,
                        borderRadius: BorderRadius.circular(SqRadius.md),
                        border: Border.all(color: SqColors.border),
                      ),
                      child: Row(
                        children: [
                          Icon(SqIcons.lock, size: 18, color: SqColors.ink),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  sw
                                      ? 'Ficha gharama na faida'
                                      : 'Hide cost & profit',
                                  style: SqText.rowTitle,
                                ),
                                Text(
                                  sw
                                      ? 'Nzuri unapokuwa na wateja au wafanyakazi'
                                      : 'Privacy mask for counter screens',
                                  style: SqText.caption,
                                ),
                              ],
                            ),
                          ),
                          Switch.adaptive(
                            value: allCostHidden,
                            onChanged: (hide) {
                              setState(() {
                                if (hide) {
                                  _hiddenColumns.addAll(costCols);
                                } else {
                                  _hiddenColumns.removeAll(costCols);
                                }
                              });
                              setModalState(() {});
                            },
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                  ],
                  for (final col in table.columns)
                    CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(col.label, style: SqText.rowTitle),
                      value: !_hiddenColumns.contains(col.label),
                      onChanged: (visible) {
                        setState(() {
                          if (visible == true) {
                            _hiddenColumns.remove(col.label);
                          } else {
                            final remaining = table.columns
                                .where((c) => !_hiddenColumns.contains(c.label))
                                .length;
                            if (remaining > 1) {
                              _hiddenColumns.add(col.label);
                            }
                          }
                        });
                        setModalState(() {});
                      },
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Future<void> _openRowDetailSheet(
    ReportTable table,
    List<Object?> row,
    String currency,
    bool sw,
  ) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: SqColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(SqRadius.sheet),
        ),
      ),
      builder: (sheetCtx) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                sw ? 'Maelezo kamili' : 'Record details',
                style: SqText.modalTitle,
              ),
              const SizedBox(height: 12),
              Divider(height: 1, color: SqColors.hairline),
              for (var i = 0; i < table.columns.length; i++)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 11),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        flex: 2,
                        child: Text(
                          table.columns[i].label,
                          style: SqText.rowSubtitle,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        flex: 3,
                        child: Text(
                          _formatCell(
                            i < row.length ? row[i] : null,
                            table.columns[i],
                            currency,
                          ),
                          textAlign: TextAlign.right,
                          style: (i < row.length && row[i] is num)
                              ? SqText.rowAmount
                              : SqText.rowTitle,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ViewerBarChart extends StatelessWidget {
  const _ViewerBarChart({
    required this.table,
    required this.chartCol,
    required this.rows,
    required this.currency,
    required this.sw,
  });

  final ReportTable table;
  final int chartCol;
  final List<List<Object?>> rows;
  final String currency;
  final bool sw;

  @override
  Widget build(BuildContext context) {
    final entries = <({String label, double value})>[];
    for (final row in rows) {
      if (row.isEmpty || chartCol >= row.length) continue;
      final v = row[chartCol];
      if (v is num && v > 0) {
        entries.add((
          label: row.first?.toString() ?? '—',
          value: v.toDouble(),
        ));
      }
    }
    if (entries.isEmpty) return const SizedBox.shrink();

    final top = entries.take(8).toList();
    final maxVal =
        top.fold<double>(0, (m, e) => math.max(m, e.value.abs()));
    final col = table.columns[chartCol];

    return Container(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: SqColors.surfaceSubtle,
        borderRadius: BorderRadius.circular(SqRadius.md),
        border: Border.all(color: SqColors.border, width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                col.label.toUpperCase(),
                style: SqText.sectionLabel,
              ),
              const Spacer(),
              Text(
                sw ? 'Bora ${top.length}' : 'Top ${top.length}',
                style: SqText.caption,
              ),
            ],
          ),
          const SizedBox(height: 12),
          for (var i = 0; i < top.length; i++) ...[
            Row(
              children: [
                Expanded(
                  child: Text(
                    top[i].label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: SqText.rowTitle.copyWith(fontSize: 13),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  col.money
                      ? formatMoney(top[i].value, currency)
                      : NumberFormat('#,##0.##').format(top[i].value),
                  style: SqText.rowAmount.copyWith(fontSize: 13),
                ),
              ],
            ),
            const SizedBox(height: 5),
            LayoutBuilder(
              builder: (_, box) {
                final frac =
                    maxVal > 0 ? (top[i].value / maxVal).clamp(0.03, 1.0) : 0.0;
                return Stack(
                  children: [
                    Container(
                      height: 6,
                      width: box.maxWidth,
                      decoration: BoxDecoration(
                        color: SqColors.surfaceMuted,
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                    Container(
                      height: 6,
                      width: box.maxWidth * frac,
                      decoration: BoxDecoration(
                        color: i == 0 ? SqColors.accentBlue : SqColors.primary,
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                  ],
                );
              },
            ),
            if (i < top.length - 1) const SizedBox(height: 10),
          ],
        ],
      ),
    );
  }
}

class _ReportNoteBanner extends StatelessWidget {
  const _ReportNoteBanner({required this.note, this.action});

  final String note;
  final ({String label, VoidCallback onPressed})? action;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: SqColors.surfaceSubtle,
        borderRadius: BorderRadius.circular(SqRadius.md),
        border: Border.all(color: SqColors.border, width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.info_outline_rounded,
                  size: 16, color: SqColors.inkMuted),
              const SizedBox(width: 8),
              Expanded(
                child: Text(note, style: SqText.caption),
              ),
            ],
          ),
          if (action != null) ...[
            const SizedBox(height: 8),
            GestureDetector(
              onTap: action!.onPressed,
              child: Text(
                action!.label,
                style: SqText.label.copyWith(color: SqColors.accentBlue),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _PaginationBar extends StatelessWidget {
  const _PaginationBar({
    required this.page,
    required this.totalPages,
    required this.sw,
    required this.onPrev,
    required this.onNext,
  });

  final int page;
  final int totalPages;
  final bool sw;
  final VoidCallback? onPrev;
  final VoidCallback? onNext;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: SqColors.divider)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          SqCircleButton(
            icon: Icons.chevron_left_rounded,
            tooltip: sw ? 'Ukurasa uliopita' : 'Previous page',
            onTap: onPrev,
          ),
          const SizedBox(width: 16),
          Text(
            '${page + 1} / $totalPages',
            style: SqText.label,
          ),
          const SizedBox(width: 16),
          SqCircleButton(
            icon: SqIcons.chevronRight,
            tooltip: sw ? 'Ukurasa unaofuata' : 'Next page',
            onTap: onNext,
          ),
        ],
      ),
    );
  }
}

class _EmptyReportState extends StatelessWidget {
  const _EmptyReportState({
    required this.sw,
    this.note,
    this.action,
  });

  final bool sw;
  final String? note;
  final ({String label, VoidCallback onPressed})? action;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(SqIcons.reports, size: 40, color: SqColors.inkTertiary),
            const SizedBox(height: 10),
            Text(
              sw ? 'Hakuna data kwa kipindi hiki' : 'No data for this period',
              style: SqText.rowTitle,
              textAlign: TextAlign.center,
            ),
            if (note != null && note!.trim().isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                note!.trim(),
                style: SqText.caption,
                textAlign: TextAlign.center,
              ),
            ],
            if (action != null) ...[
              const SizedBox(height: 16),
              SqOutlinedActionButton(
                label: action!.label,
                onPressed: action!.onPressed,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
