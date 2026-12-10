import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../l10n/app_strings.dart';
import '../../service/pos_local_store.dart';
import '../../ui/reports/pos_report_catalog.dart';
import '../../utils/currency_formatter.dart';
import '../core/square_core.dart';
import 'square_report_viewer_screen.dart';

/// Organized Square POS Mobile "All Reports" Hub:
/// - Instant search across all reports
/// - Category filter chips (`All`, `Essential`, `Charts`, `Summary`, ...)
/// - Default view: compact live store snapshot + Essential Reports + collapsible
///   report group sections (expand/collapse per group or all at once)
class SquareReportsHubScreen extends StatefulWidget {
  const SquareReportsHubScreen({
    super.key,
    this.initialChip = 'all',
  });

  final String initialChip;

  @override
  State<SquareReportsHubScreen> createState() => _SquareReportsHubScreenState();
}

class _SquareReportsHubScreenState extends State<SquareReportsHubScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  String _query = '';
  late String _selectedChip = widget.initialChip.toLowerCase();
  final Set<String> _expandedGroups = <String>{};

  static const Set<ReportData> _essentialSet = <ReportData>{
    ReportData.sales,
    ReportData.salesDetail,
    ReportData.items,
    ReportData.lowInventory,
    ReportData.profitLoss,
    ReportData.cashUp,
  };

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  void _openReport(PosReport report) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SquareReportViewerScreen(report: report),
      ),
    );
  }

  IconData _iconForGroup(ReportGroup group) {
    return switch (group) {
      ReportGroup.graphical => Icons.bar_chart_rounded,
      ReportGroup.summary => Icons.summarize_outlined,
      ReportGroup.detailed => SqIcons.ticket,
      ReportGroup.inventory => Icons.inventory_2_outlined,
      ReportGroup.accounting => SqIcons.accounting,
      ReportGroup.operations => Icons.insights_rounded,
      ReportGroup.multiStore => SqIcons.store,
    };
  }

  String _subtitleForGroup(ReportGroup group, bool sw, int storeCount) {
    return switch (group) {
      ReportGroup.graphical => sw
          ? 'Chati za pau, mistari na duara za kulinganisha'
          : 'Interactive bar, line & donut charts',
      ReportGroup.summary => sw
          ? 'Mauzo, makundi, bidhaa, wahudumu na kodi'
          : 'Sales, categories, items, staff & taxes',
      ReportGroup.detailed => sw
          ? 'Risiti moja moja, wateja na wasambazaji'
          : 'Line-by-line receipts, customers & suppliers',
      ReportGroup.inventory => sw
          ? 'Hali ya stoo, bidhaa chache na tarehe za kuisha'
          : 'Stock levels, low stock & expiry alerts',
      ReportGroup.accounting => sw
          ? 'Faida na hasara, mizania, leja na zamu za droo'
          : 'P&L, balance sheet, trial balance & shifts',
      ReportGroup.operations => sw
          ? 'Mauzo kwa saa, siku, mikopo na thamani ya stoo'
          : 'Hourly, weekday, average basket & credit',
      ReportGroup.multiStore => sw
          ? 'Linganisha mauzo, stoo na faida ($storeCount maduka)'
          : 'Cross-branch sales, stock & scorecards ($storeCount ${storeCount == 1 ? 'store' : 'stores'})',
    };
  }

  String _shortChipLabel(ReportGroup group, bool sw) {
    return switch (group) {
      ReportGroup.graphical => sw ? 'Chati' : 'Charts',
      ReportGroup.summary => sw ? 'Muhtasari' : 'Summary',
      ReportGroup.detailed => sw ? 'Maelezo' : 'Detailed',
      ReportGroup.inventory => sw ? 'Stoo' : 'Inventory',
      ReportGroup.accounting => sw ? 'Uhasibu' : 'Accounting',
      ReportGroup.operations => sw ? 'Uendeshaji' : 'Operations',
      ReportGroup.multiStore => sw ? 'Maduka mengi' : 'Multi-Store',
    };
  }

  IconData _iconForReport(PosReport report) {
    if (report.chart && report.group == ReportGroup.graphical) {
      return Icons.bar_chart_rounded;
    }
    return switch (report.data) {
      ReportData.sales ||
      ReportData.hourly ||
      ReportData.weekdays ||
      ReportData.monthly ||
      ReportData.averageBasket =>
        Icons.trending_up_rounded,
      ReportData.categories || ReportData.stockByCategory =>
        Icons.category_outlined,
      ReportData.items || ReportData.itemDetail || ReportData.discountedItems =>
        SqIcons.items,
      ReportData.inventory ||
      ReportData.lowInventory ||
      ReportData.expiringStock ||
      ReportData.outOfStock ||
      ReportData.stockValue =>
        Icons.inventory_2_outlined,
      ReportData.customers ||
      ReportData.customerDetail ||
      ReportData.creditSales ||
      ReportData.newCustomers ||
      ReportData.balances =>
        SqIcons.customers,
      ReportData.suppliers ||
      ReportData.supplierDetail ||
      ReportData.receivings =>
        SqIcons.suppliers,
      ReportData.employees || ReportData.employeeDetail => SqIcons.staff,
      ReportData.expenses ||
      ReportData.expenseDetail ||
      ReportData.expensePayments =>
        SqIcons.expenses,
      ReportData.payments || ReportData.location => SqIcons.cash,
      ReportData.discounts || ReportData.discountDetail => SqIcons.discount,
      ReportData.taxes || ReportData.salesTaxes || ReportData.taxCompliance =>
        Icons.receipt_outlined,
      ReportData.profitLoss ||
      ReportData.balanceSheet ||
      ReportData.trialBalance ||
      ReportData.cashFlow ||
      ReportData.bank ||
      ReportData.reconciliation ||
      ReportData.assets =>
        SqIcons.accounting,
      ReportData.cashUp || ReportData.shifts || ReportData.registers =>
        SqIcons.register,
      ReportData.salesDetail => SqIcons.ticket,
      _ => SqIcons.store,
    };
  }

  String _subtitleForReport(PosReport report, bool sw) {
    if (report.chart && report.group == ReportGroup.graphical) {
      return sw ? 'Mwonekano wa chati ya uchambuzi' : 'Visual chart breakdown';
    }
    return switch (report.data) {
      ReportData.sales => sw
          ? 'Jumla ya mauzo, punguzo na kodi'
          : 'Gross, net, discounts & tax',
      ReportData.salesDetail => sw
          ? 'Kila risiti na bidhaa zilizouzwa'
          : 'Every completed & refunded receipt',
      ReportData.items => sw
          ? 'Idadi zilizouzwa, mapato na faida'
          : 'Units sold, revenue & profit margin',
      ReportData.itemDetail => sw
          ? 'Miamala ya kina kwa kila bidhaa'
          : 'Item-by-item line history',
      ReportData.categories => sw
          ? 'Ulinganisho wa mapato kwa kundi'
          : 'Revenue & margin by category',
      ReportData.lowInventory => sw
          ? 'Bidhaa zilizofikia kiwango cha kuongeza'
          : 'Items at or below stock threshold',
      ReportData.outOfStock => sw
          ? 'Bidhaa zenye stoo 0 zinazohitaji kuagizwa'
          : 'Zero-stock items needing restock',
      ReportData.expiringStock => sw
          ? 'Bidhaa zilizokwisha au zinazokaribia kuisha'
          : 'Expired & expiring soon inventory',
      ReportData.inventory || ReportData.stockValue => sw
          ? 'Thamani ya ununuzi na mauzo ya stoo'
          : 'Cost & retail valuation on hand',
      ReportData.stockByCategory => sw
          ? 'Mgawanyo wa stoo kwa makundi'
          : 'Stock units & value by category',
      ReportData.profitLoss => sw
          ? 'Mapato, gharama za bidhaa na faida halisi'
          : 'Revenue, COGS, expenses & net profit',
      ReportData.balanceSheet => sw
          ? 'Mali, madeni na mtaji wa biashara'
          : 'Assets, liabilities & equity position',
      ReportData.trialBalance => sw
          ? 'Salio la debit na credit kwenye akaunti'
          : 'Debit & credit ledger balances',
      ReportData.cashFlow => sw
          ? 'Mtiririko wa fedha zinazoingia na kutoka'
          : 'Operating & cash movement summary',
      ReportData.bank || ReportData.reconciliation => sw
          ? 'Ulinganisho wa benki, simu na kadi'
          : 'Bank, mobile money & card matching',
      ReportData.assets => sw
          ? 'Mali za kudumu na uchakavu wake'
          : 'Registered assets & depreciation',
      ReportData.taxCompliance ||
      ReportData.taxes ||
      ReportData.salesTaxes =>
        sw ? 'Kodi iliyokusanywa na kodi ya matumizi' : 'Collected VAT & tax breakdown',
      ReportData.cashUp || ReportData.shifts || ReportData.registers => sw
          ? 'Hesabu ya droo, tofauti na zamu'
          : 'Shift floats, drops & cash variance',
      ReportData.expenses ||
      ReportData.expenseDetail ||
      ReportData.expensePayments =>
        sw ? 'Matumizi ya uendeshaji kwa kundi/njia' : 'Operating spend by category & method',
      ReportData.customers ||
      ReportData.customerDetail ||
      ReportData.newCustomers =>
        sw ? 'Wateja wanaonunua zaidi na historia' : 'Top buyers, spend & order history',
      ReportData.balances || ReportData.creditSales => sw
          ? 'Daftari la mikopo na madeni ya wateja'
          : 'Customer credit ledger & unpaid balances',
      ReportData.suppliers ||
      ReportData.supplierDetail ||
      ReportData.receivings =>
        sw ? 'Manunuzi na mizigo kutoka wasambazaji' : 'Supplier deliveries & purchase totals',
      ReportData.employees || ReportData.employeeDetail => sw
          ? 'Utendaji wa mauzo kwa kila mhudumu'
          : 'Sales & order count per staff member',
      ReportData.discounts ||
      ReportData.discountDetail ||
      ReportData.discountedItems =>
        sw ? 'Punguzo zilizotolewa kwa mauzo' : 'Discounts applied across receipts',
      ReportData.payments => sw
          ? 'Taslimu, Simu, Kadi na Mikopo'
          : 'Cash, mobile money, card & credit mix',
      ReportData.location => sw
          ? 'Mapato na faida ya tawi hili'
          : 'Store-level sales & profit summary',
      ReportData.hourly ||
      ReportData.weekdays ||
      ReportData.monthly =>
        sw ? 'Muda wenye mauzo mengi zaidi' : 'Peak sales hours, days & months',
      ReportData.averageBasket => sw
          ? 'Wastani wa thamani na idadi kwa risiti'
          : 'Average receipt value & items/sale',
      _ => report.isMultiStore
          ? (sw ? 'Ulinganisho wa matawi yote' : 'Compare across all branches')
          : '',
    };
  }

  String? _trailingForReport(
    PosReport report,
    PosLocalStore store,
    bool sw,
    int lowCount,
    int outCount,
    int expiringCount,
    double todaySales,
    String currency,
  ) {
    if (report.group == ReportGroup.graphical) {
      return sw ? 'Chati' : 'Chart';
    }
    return switch (report.data) {
      ReportData.sales => formatMoney(todaySales, currency),
      ReportData.lowInventory => '$lowCount',
      ReportData.outOfStock => '$outCount',
      ReportData.expiringStock => '$expiringCount',
      ReportData.items || ReportData.inventory => '${store.inventory.length}',
      ReportData.balances => '${store.debtorCount}',
      _ => report.isMultiStore
          ? '${store.stores.length}'
          : null,
    };
  }

  @override
  Widget build(BuildContext context) {
    SqThemeScope.watch(context);
    final store = context.watch<PosLocalStore>();
    final strings = AppStrings.of(store.languageCode);
    final sw = strings.isSwahili;
    final currency = store.profile.currency;
    final storeCount = store.stores.length;

    final q = _query.trim().toLowerCase();

    final now = DateTime.now();
    var todaySales = 0.0;
    for (final o in store.orders) {
      if (o.isReversed) continue;
      final dt = DateTime.tryParse(o.dateTime);
      if (dt != null &&
          dt.year == now.year &&
          dt.month == now.month &&
          dt.day == now.day) {
        todaySales += o.total;
      }
    }
    final threshold = store.storePreferences.lowStockThreshold;
    var lowCount = 0;
    var outCount = 0;
    var expiringCount = 0;
    for (final item in store.inventory) {
      if (item.trackStock && !item.isAmountOnly) {
        if (item.stockCount <= 0) {
          outCount++;
        } else if (item.stockCount <= threshold) {
          lowCount++;
        }
      }
      if (item.isExpired || item.isExpiringSoon) {
        expiringCount++;
      }
    }
    final openCredit = store.customers.fold<double>(
      0,
      (sum, c) => sum + (c.debitBalance > 0 ? c.debitBalance : 0),
    );

    final sections = <({String id, ReportGroup group, String label})>[
      for (final group in ReportGroup.values)
        (
          id: switch (group) {
            ReportGroup.graphical => 'graphical',
            ReportGroup.summary => 'summary',
            ReportGroup.detailed => 'detailed',
            ReportGroup.inventory => 'inventory',
            ReportGroup.accounting => 'accounting',
            ReportGroup.operations => 'operations',
            ReportGroup.multiStore => 'multistore',
          },
          group: group,
          label: strings.text(group.label),
        ),
    ];

    final essentialReports = <PosReport>[
      for (final r in posReports)
        if (_essentialSet.contains(r.data) && !r.chart) r,
    ];

    bool matchesQuery(PosReport r) {
      if (q.isEmpty) return true;
      return r.title.toLowerCase().contains(q) ||
          strings.text(r.title).toLowerCase().contains(q) ||
          r.group.label.toLowerCase().contains(q) ||
          strings.text(r.group.label).toLowerCase().contains(q) ||
          _subtitleForReport(r, sw).toLowerCase().contains(q);
    }

    // Filtered flat list used only when searching or inside a chosen category chip.
    final List<PosReport> filteredReports;
    if (q.isNotEmpty) {
      filteredReports = [
        for (final r in posReports)
          if ((_selectedChip == 'all' ||
                  (_selectedChip == 'essential' &&
                      _essentialSet.contains(r.data) &&
                      !r.chart) ||
                  sections.any(
                    (s) => s.id == _selectedChip && r.group == s.group,
                  )) &&
              matchesQuery(r))
            r,
      ];
    } else if (_selectedChip == 'essential') {
      filteredReports = essentialReports;
    } else if (_selectedChip != 'all') {
      final needle = _selectedChip.toLowerCase();
      final match = sections.where((s) => s.id == needle);
      filteredReports = match.isEmpty
          ? const <PosReport>[]
          : posReports.where((r) => r.group == match.first.group).toList();
    } else {
      filteredReports = const <PosReport>[];
    }

    final isHubOverview = _selectedChip == 'all' && q.isEmpty;
    final allGroupsExpanded = sections.every((s) => _expandedGroups.contains(s.id));

    Widget buildReportRow(
      PosReport report, {
      required bool showDivider,
      bool includeGroupPrefix = false,
    }) {
      final desc = _subtitleForReport(report, sw);
      final subtitle = includeGroupPrefix
          ? '${strings.text(report.group.label)} · $desc'
          : desc;
      return _ReportHubRow(
        title: strings.text(report.title),
        subtitle: subtitle,
        icon: _iconForReport(report),
        trailingText: _trailingForReport(
          report,
          store,
          sw,
          lowCount,
          outCount,
          expiringCount,
          todaySales,
          currency,
        ),
        showDivider: showDivider,
        onTap: () => _openReport(report),
      );
    }

    return Scaffold(
      backgroundColor: SqColors.canvas,
      body: Column(
        children: [
          SqTopBar(
            title: sw ? 'Ripoti zote' : 'All Reports',
            showBack: true,
            showDivider: false,
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
            child: SqSearchField(
              controller: _searchCtrl,
              hintText: sw
                  ? 'Tafuta ripoti (${posReports.length})'
                  : 'Search ${posReports.length} reports',
              onChanged: (v) => setState(() => _query = v),
              onClear: () => setState(() => _query = ''),
            ),
          ),
          SizedBox(
            height: SqSize.chipBarHeight,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              children: [
                SqFilterChip(
                  label: sw ? 'Zote' : 'All',
                  selected: _selectedChip == 'all',
                  onTap: () => setState(() => _selectedChip = 'all'),
                ),
                const SizedBox(width: 8),
                SqFilterChip(
                  label: sw ? 'Muhimu' : 'Essential',
                  selected: _selectedChip == 'essential',
                  onTap: () => setState(() => _selectedChip = 'essential'),
                ),
                const SizedBox(width: 8),
                for (final sec in sections) ...[
                  SqFilterChip(
                    label: _shortChipLabel(sec.group, sw),
                    selected: _selectedChip == sec.id,
                    onTap: () => setState(() => _selectedChip = sec.id),
                  ),
                  const SizedBox(width: 8),
                ],
              ],
            ),
          ),
          Divider(height: 1, thickness: 1, color: SqColors.divider),
          Expanded(
            child: isHubOverview
                ? ListView(
                    padding: const EdgeInsets.only(bottom: 32),
                    children: [
                      // 1. Live snapshot strip
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
                        child: _ReportsSnapshotStrip(
                          sw: sw,
                          currency: currency,
                          todaySales: todaySales,
                          lowAndOutCount: lowCount + outCount,
                          openCredit: openCredit,
                          onTapSales: () => _openReport(
                            posReports.firstWhere(
                              (r) =>
                                  r.data == ReportData.sales && !r.chart,
                            ),
                          ),
                          onTapLowStock: () => _openReport(
                            posReports.firstWhere(
                              (r) => r.data == ReportData.lowInventory,
                            ),
                          ),
                          onTapCredit: () => _openReport(
                            posReports.firstWhere(
                              (r) => r.data == ReportData.balances,
                            ),
                          ),
                        ),
                      ),

                      // 2. Essential quick-access reports
                      SqSectionHeader(
                        title: sw ? 'RIPOTI MUHIMU' : 'ESSENTIAL REPORTS',
                        subtleBackground: true,
                      ),
                      for (var i = 0; i < essentialReports.length; i++)
                        buildReportRow(
                          essentialReports[i],
                          showDivider: i < essentialReports.length - 1,
                        ),

                      // 3. Collapsible report group sections
                      SqSectionHeader(
                        title: sw ? 'MAKUNDI YA RIPOTI' : 'BROWSE BY CATEGORY',
                        subtleBackground: true,
                        trailingWidget: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            TextButton(
                              style: TextButton.styleFrom(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: SqSpace.sm,
                                  vertical: 2,
                                ),
                                minimumSize: Size.zero,
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              ),
                              onPressed: () {
                                setState(() {
                                  if (allGroupsExpanded) {
                                    _expandedGroups.clear();
                                  } else {
                                    _expandedGroups
                                        .addAll(sections.map((s) => s.id));
                                  }
                                });
                              },
                              child: Text(
                                allGroupsExpanded
                                    ? (sw ? 'Kunja zote' : 'Collapse all')
                                    : (sw ? 'Panua zote' : 'Expand all'),
                                style: SqText.caption.copyWith(
                                  color: SqColors.accentBlue,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            const SizedBox(width: SqSpace.xs),
                            Text(
                              '${posReports.length}',
                              style: SqText.sectionLabel,
                            ),
                          ],
                        ),
                      ),
                      for (var i = 0; i < sections.length; i++)
                        Builder(
                          builder: (_) {
                            final sec = sections[i];
                            final groupReports = posReports
                                .where((r) => r.group == sec.group)
                                .toList();
                            final expanded = _expandedGroups.contains(sec.id);
                            return _CollapsibleReportGroupSection(
                              title: sec.label,
                              subtitle: _subtitleForGroup(
                                sec.group,
                                sw,
                                storeCount,
                              ),
                              icon: _iconForGroup(sec.group),
                              count: groupReports.length,
                              expanded: expanded,
                              sw: sw,
                              showBottomDivider: i < sections.length - 1,
                              onToggle: () {
                                setState(() {
                                  if (expanded) {
                                    _expandedGroups.remove(sec.id);
                                  } else {
                                    _expandedGroups.add(sec.id);
                                  }
                                });
                              },
                              children: [
                                for (var j = 0; j < groupReports.length; j++)
                                  buildReportRow(
                                    groupReports[j],
                                    showDivider: j < groupReports.length - 1,
                                  ),
                              ],
                            );
                          },
                        ),
                    ],
                  )
                : filteredReports.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              sw ? 'Hakuna ripoti' : 'No matching reports',
                              style: SqText.rowSubtitle.copyWith(fontSize: 15),
                            ),
                            if (_selectedChip != 'all' || q.isNotEmpty) ...[
                              const SizedBox(height: 8),
                              TextButton(
                                onPressed: () {
                                  _searchCtrl.clear();
                                  setState(() {
                                    _query = '';
                                    _selectedChip = 'all';
                                  });
                                },
                                child: Text(
                                  sw
                                      ? 'Onyesha ripoti zote'
                                      : 'Show all categories',
                                ),
                              ),
                            ],
                          ],
                        ),
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.only(bottom: 28),
                        itemCount: filteredReports.length +
                            (_selectedChip != 'all' && q.isEmpty ? 1 : 0),
                        itemBuilder: (context, index) {
                          if (_selectedChip != 'all' &&
                              q.isEmpty &&
                              index == 0) {
                            final headerLabel = _selectedChip == 'essential'
                                ? (sw ? 'RIPOTI MUHIMU' : 'ESSENTIAL REPORTS')
                                : sections
                                    .firstWhere((s) => s.id == _selectedChip)
                                    .label
                                    .toUpperCase();
                            return SqSectionHeader(
                              title: headerLabel,
                              subtleBackground: true,
                              trailing: '${filteredReports.length}',
                            );
                          }
                          final itemIdx = (_selectedChip != 'all' && q.isEmpty)
                              ? index - 1
                              : index;
                          return buildReportRow(
                            filteredReports[itemIdx],
                            showDivider: itemIdx < filteredReports.length - 1,
                            includeGroupPrefix: q.isNotEmpty,
                          );
                        },
                      ),
          ),
        ],
      ),
    );
  }
}

class _ReportsSnapshotStrip extends StatelessWidget {
  const _ReportsSnapshotStrip({
    required this.sw,
    required this.currency,
    required this.todaySales,
    required this.lowAndOutCount,
    required this.openCredit,
    required this.onTapSales,
    required this.onTapLowStock,
    required this.onTapCredit,
  });

  final bool sw;
  final String currency;
  final double todaySales;
  final int lowAndOutCount;
  final double openCredit;
  final VoidCallback onTapSales;
  final VoidCallback onTapLowStock;
  final VoidCallback onTapCredit;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: SqColors.surface,
        borderRadius: BorderRadius.circular(SqRadius.md),
        border: Border.all(color: SqColors.border),
      ),
      child: IntrinsicHeight(
        child: Row(
          children: [
            Expanded(
              child: _SnapshotTile(
                label: sw ? 'Leo' : 'Today',
                value: formatMoney(todaySales, currency),
                onTap: onTapSales,
              ),
            ),
            VerticalDivider(width: 1, thickness: 1, color: SqColors.divider),
            Expanded(
              child: _SnapshotTile(
                label: sw ? 'Stoo ndogo' : 'Low stock',
                value: '$lowAndOutCount',
                valueColor:
                    lowAndOutCount > 0 ? SqColors.warningFg : SqColors.ink,
                onTap: onTapLowStock,
              ),
            ),
            VerticalDivider(width: 1, thickness: 1, color: SqColors.divider),
            Expanded(
              child: _SnapshotTile(
                label: sw ? 'Mikopo' : 'Credit',
                value: formatMoney(openCredit, currency),
                onTap: onTapCredit,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SnapshotTile extends StatelessWidget {
  const _SnapshotTile({
    required this.label,
    required this.value,
    this.valueColor,
    required this.onTap,
  });

  final String label;
  final String value;
  final Color? valueColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 11),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: SqText.caption,
            ),
            const SizedBox(height: 3),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                value,
                maxLines: 1,
                style: SqText.rowAmount.copyWith(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: valueColor ?? SqColors.ink,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ReportHubRow extends StatelessWidget {
  const _ReportHubRow({
    required this.title,
    required this.subtitle,
    required this.icon,
    this.trailingText,
    this.showDivider = true,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final String? trailingText;
  final bool showDivider;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return SqRow(
      minHeight: 58,
      leading: Icon(icon, size: 20, color: SqColors.inkSecondary),
      title: title,
      subtitle: subtitle.isNotEmpty ? subtitle : null,
      trailingText: trailingText,
      showDivider: showDivider,
      showChevron: true,
      onTap: onTap,
    );
  }
}

class _CollapsibleReportGroupSection extends StatelessWidget {
  const _CollapsibleReportGroupSection({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.count,
    required this.expanded,
    required this.sw,
    required this.showBottomDivider,
    required this.onToggle,
    required this.children,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final int count;
  final bool expanded;
  final bool sw;
  final bool showBottomDivider;
  final VoidCallback onToggle;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    SqThemeScope.watch(context);
    final tooltip = expanded
        ? (sw ? 'Kunja kundi' : 'Collapse section')
        : (sw ? 'Panua kundi' : 'Expand section');

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SqRow(
          minHeight: 62,
          backgroundColor: expanded ? SqColors.surfaceSubtle : null,
          leading: Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: SqColors.controlFill,
              borderRadius: BorderRadius.circular(SqRadius.md),
            ),
            alignment: Alignment.center,
            child: Icon(icon, size: 19, color: SqColors.ink),
          ),
          title: title,
          subtitle: subtitle,
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('$count', style: SqText.rowSubtitle),
              const SizedBox(width: SqSpace.sm),
              Tooltip(
                message: tooltip,
                child: AnimatedRotation(
                  turns: expanded ? 0.5 : 0.0,
                  duration: SqMotion.medium,
                  curve: SqMotion.curve,
                  child: Icon(
                    Icons.keyboard_arrow_down_rounded,
                    size: 20,
                    color: SqColors.inkMuted,
                  ),
                ),
              ),
            ],
          ),
          showChevron: false,
          showDivider: expanded || showBottomDivider,
          onTap: onToggle,
        ),
        AnimatedSize(
          duration: SqMotion.medium,
          curve: SqMotion.curve,
          alignment: Alignment.topCenter,
          child: expanded
              ? Container(
                  color: SqColors.surfaceSubtle,
                  padding: const EdgeInsets.only(left: SqSpace.md),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      ...children,
                      if (showBottomDivider)
                        Divider(
                          height: 1,
                          thickness: 1,
                          color: SqColors.divider,
                        ),
                    ],
                  ),
                )
              : const SizedBox.shrink(),
        ),
      ],
    );
  }
}
