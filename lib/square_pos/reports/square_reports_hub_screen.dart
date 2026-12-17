import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../l10n/app_strings.dart';
import '../../service/pos_local_store.dart';
import '../../ui/reports/pos_report_catalog.dart';
import '../../utils/currency_formatter.dart';
import '../core/square_core.dart';
import 'square_report_viewer_screen.dart';

/// Clean, calm "All Reports" directory designed for immediate first-time clarity:
/// - Instant search across every report
/// - 5 plain-language Essential Reports upfront (Sales, Items, Low stock, Profit & Loss, Cash Up)
/// - Clean category navigation rows that each open a dedicated `SquareReportCategoryScreen`
///   (instead of dumping 60+ reports or giant accordions onto one screen)
/// - Automatically hides Multi-Store branch reports for single-shop dukas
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

  static const Set<ReportData> _essentialSet = <ReportData>{
    ReportData.sales,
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

  static ReportGroup? _groupFromChip(String chip) {
    return switch (chip.trim().toLowerCase()) {
      'graphical' || 'charts' => ReportGroup.graphical,
      'summary' => ReportGroup.summary,
      'detailed' => ReportGroup.detailed,
      'inventory' => ReportGroup.inventory,
      'accounting' => ReportGroup.accounting,
      'operations' => ReportGroup.operations,
      'multistore' || 'multi-store' => ReportGroup.multiStore,
      _ => null,
    };
  }

  void _openReport(PosReport report) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SquareReportViewerScreen(report: report),
      ),
    );
  }

  void _openCategory(ReportGroup group) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SquareReportCategoryScreen(group: group),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final directGroup = _groupFromChip(widget.initialChip);
    if (directGroup != null) {
      return SquareReportCategoryScreen(group: directGroup);
    }

    SqThemeScope.watch(context);
    final store = context.watch<PosLocalStore>();
    final strings = AppStrings.of(store.languageCode);
    final sw = strings.isSwahili;
    final currency = store.profile.currency;
    final storeCount = store.stores.length;
    final stats = _ReportQuickStats.compute(store);
    final q = _query.trim().toLowerCase();

    final visibleGroups = <ReportGroup>[
      ReportGroup.summary,
      ReportGroup.inventory,
      ReportGroup.detailed,
      ReportGroup.graphical,
      ReportGroup.operations,
      ReportGroup.accounting,
      if (storeCount > 1) ReportGroup.multiStore,
    ];

    final essentialReports = <PosReport>[
      for (final r in posReports)
        if (_essentialSet.contains(r.data) && !r.chart) r,
    ];

    final searchResults = q.isEmpty
        ? const <PosReport>[]
        : posReports.where((r) {
            return r.title.toLowerCase().contains(q) ||
                strings.text(r.title).toLowerCase().contains(q) ||
                r.group.label.toLowerCase().contains(q) ||
                strings.text(r.group.label).toLowerCase().contains(q) ||
                _ReportHubMeta.subtitleForReport(r, sw).toLowerCase().contains(q);
          }).toList();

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
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            child: SqSearchField(
              controller: _searchCtrl,
              hintText: sw ? 'Tafuta ripoti' : 'Search reports',
              onChanged: (v) => setState(() => _query = v),
              onClear: () => setState(() => _query = ''),
            ),
          ),
          Divider(height: 1, thickness: 1, color: SqColors.divider),
          Expanded(
            child: q.isNotEmpty
                ? searchResults.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              sw ? 'Hakuna ripoti' : 'No matching reports',
                              style: SqText.rowSubtitle.copyWith(fontSize: 15),
                            ),
                            const SizedBox(height: 8),
                            TextButton(
                              onPressed: () {
                                _searchCtrl.clear();
                                setState(() => _query = '');
                              },
                              child: Text(
                                sw ? 'Ondoa utafutaji' : 'Clear search',
                              ),
                            ),
                          ],
                        ),
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.only(bottom: 32),
                        itemCount: searchResults.length,
                        itemBuilder: (_, index) {
                          final r = searchResults[index];
                          final desc = _ReportHubMeta.subtitleForReport(r, sw);
                          final subtitle = desc.isEmpty
                              ? strings.text(r.group.label)
                              : '${strings.text(r.group.label)} · $desc';
                          return _ReportHubRow(
                            title: strings.text(r.title),
                            subtitle: subtitle,
                            icon: _ReportHubMeta.iconForReport(r),
                            trailingText: _ReportHubMeta.trailingForReport(
                              r,
                              store,
                              sw,
                              stats,
                              currency,
                            ),
                            showDivider: index < searchResults.length - 1,
                            onTap: () => _openReport(r),
                          );
                        },
                      )
                : ListView(
                    padding: const EdgeInsets.only(bottom: 32),
                    children: [
                      SqSectionHeader(
                        title: sw ? 'RIPOTI MUHIMU' : 'ESSENTIAL REPORTS',
                        subtleBackground: true,
                      ),
                      for (var i = 0; i < essentialReports.length; i++)
                        _ReportHubRow(
                          title: strings.text(essentialReports[i].title),
                          subtitle: _ReportHubMeta.subtitleForReport(
                            essentialReports[i],
                            sw,
                          ),
                          icon: _ReportHubMeta.iconForReport(
                            essentialReports[i],
                          ),
                          trailingText: _ReportHubMeta.trailingForReport(
                            essentialReports[i],
                            store,
                            sw,
                            stats,
                            currency,
                          ),
                          showDivider: i < essentialReports.length - 1,
                          onTap: () => _openReport(essentialReports[i]),
                        ),
                      SqSectionHeader(
                        title: sw ? 'MAKUNDI YA RIPOTI' : 'BROWSE BY CATEGORY',
                        subtleBackground: true,
                      ),
                      for (var i = 0; i < visibleGroups.length; i++) ...[
                        Builder(
                          builder: (_) {
                            final group = visibleGroups[i];
                            final count = posReports
                                .where((r) => r.group == group)
                                .length;
                            return SqRow(
                              minHeight: 62,
                              leading: Container(
                                width: 34,
                                height: 34,
                                decoration: BoxDecoration(
                                  color: SqColors.controlFill,
                                  borderRadius:
                                      BorderRadius.circular(SqRadius.md),
                                ),
                                child: Icon(
                                  _ReportHubMeta.iconForGroup(group),
                                  size: 18,
                                  color: SqColors.ink,
                                ),
                              ),
                              title: strings.text(group.label),
                              subtitle: _ReportHubMeta.subtitleForGroup(
                                group,
                                sw,
                                storeCount,
                              ),
                              trailing: Text(
                                '$count',
                                style: SqText.rowSubtitle,
                              ),
                              showChevron: true,
                              showDivider: i < visibleGroups.length - 1,
                              onTap: () => _openCategory(group),
                            );
                          },
                        ),
                      ],
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}

/// Dedicated supporting screen showing reports for a single category cleanly
/// without overwhelming the user with the full 60+ report catalog.
class SquareReportCategoryScreen extends StatefulWidget {
  const SquareReportCategoryScreen({super.key, required this.group});

  final ReportGroup group;

  @override
  State<SquareReportCategoryScreen> createState() =>
      _SquareReportCategoryScreenState();
}

class _SquareReportCategoryScreenState
    extends State<SquareReportCategoryScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    SqThemeScope.watch(context);
    final store = context.watch<PosLocalStore>();
    final strings = AppStrings.of(store.languageCode);
    final sw = strings.isSwahili;
    final currency = store.profile.currency;
    final stats = _ReportQuickStats.compute(store);

    final allInGroup =
        posReports.where((r) => r.group == widget.group).toList();
    final q = _query.trim().toLowerCase();
    final visible = q.isEmpty
        ? allInGroup
        : allInGroup.where((r) {
            return r.title.toLowerCase().contains(q) ||
                strings.text(r.title).toLowerCase().contains(q) ||
                _ReportHubMeta.subtitleForReport(r, sw)
                    .toLowerCase()
                    .contains(q);
          }).toList();

    return Scaffold(
      backgroundColor: SqColors.canvas,
      body: Column(
        children: [
          SqTopBar(
            title: strings.text(widget.group.label),
            subtitle: _ReportHubMeta.subtitleForGroup(
              widget.group,
              sw,
              store.stores.length,
            ),
            showBack: true,
            showDivider: allInGroup.length <= 6,
          ),
          if (allInGroup.length > 6) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
              child: SqSearchField(
                controller: _searchCtrl,
                hintText: sw ? 'Tafuta katika kundi hili' : 'Search category',
                onChanged: (v) => setState(() => _query = v),
                onClear: () => setState(() => _query = ''),
              ),
            ),
            Divider(height: 1, thickness: 1, color: SqColors.divider),
          ],
          Expanded(
            child: visible.isEmpty
                ? Center(
                    child: Text(
                      sw ? 'Hakuna ripoti' : 'No matching reports',
                      style: SqText.rowSubtitle.copyWith(fontSize: 15),
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.only(bottom: 32),
                    itemCount: visible.length,
                    itemBuilder: (_, index) {
                      final r = visible[index];
                      return _ReportHubRow(
                        title: strings.text(r.title),
                        subtitle: _ReportHubMeta.subtitleForReport(r, sw),
                        icon: _ReportHubMeta.iconForReport(r),
                        trailingText: _ReportHubMeta.trailingForReport(
                          r,
                          store,
                          sw,
                          stats,
                          currency,
                        ),
                        showDivider: index < visible.length - 1,
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) =>
                                SquareReportViewerScreen(report: r),
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

class _ReportQuickStats {
  const _ReportQuickStats({
    required this.todaySales,
    required this.lowCount,
    required this.outCount,
    required this.expiringCount,
  });

  final double todaySales;
  final int lowCount;
  final int outCount;
  final int expiringCount;

  static _ReportQuickStats compute(PosLocalStore store) {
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
    return _ReportQuickStats(
      todaySales: todaySales,
      lowCount: lowCount,
      outCount: outCount,
      expiringCount: expiringCount,
    );
  }
}

class _ReportHubMeta {
  static IconData iconForGroup(ReportGroup group) {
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

  static String subtitleForGroup(ReportGroup group, bool sw, int storeCount) {
    return switch (group) {
      ReportGroup.graphical => sw
          ? 'Chati za pau, mistari na duara'
          : 'Visual bar, line & donut charts',
      ReportGroup.summary => sw
          ? 'Mauzo, makundi, bidhaa, wahudumu na kodi'
          : 'Sales, categories, items, staff & taxes',
      ReportGroup.detailed => sw
          ? 'Risiti moja moja, wateja na wasambazaji'
          : 'Line-by-line receipts, customers & suppliers',
      ReportGroup.inventory => sw
          ? 'Hali ya stoo, bidhaa chache na kuisha muda'
          : 'Stock levels, low stock & expiry alerts',
      ReportGroup.accounting => sw
          ? 'Faida na hasara, mizania, leja na zamu'
          : 'P&L, balance sheet, trial balance & shifts',
      ReportGroup.operations => sw
          ? 'Saa za kilele, siku, mikopo na wastani wa kapu'
          : 'Peak hours, weekdays, average basket & credit',
      ReportGroup.multiStore => sw
          ? 'Linganisha mauzo, stoo na faida ($storeCount maduka)'
          : 'Compare sales, stock & profit ($storeCount stores)',
    };
  }

  static IconData iconForReport(PosReport report) {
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

  static String subtitleForReport(PosReport report, bool sw) {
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
        sw
            ? 'Kodi iliyokusanywa na kodi ya matumizi'
            : 'Collected VAT & tax breakdown',
      ReportData.cashUp || ReportData.shifts || ReportData.registers => sw
          ? 'Hesabu ya droo, tofauti na zamu'
          : 'Drawer totals, variance & shifts',
      ReportData.customers || ReportData.customerDetail => sw
          ? 'Historia ya manunuzi na salio la mteja'
          : 'Customer spend, visits & history',
      ReportData.balances || ReportData.creditSales => sw
          ? 'Madeni ya wateja na mauzo ya mkopo'
          : 'Open balances & credit sales',
      ReportData.newCustomers => sw
          ? 'Wateja wapya waliosajiliwa'
          : 'New customers added in period',
      ReportData.suppliers ||
      ReportData.supplierDetail ||
      ReportData.receivings =>
        sw
            ? 'Mizigo iliyopokelewa na madeni ya wasambazaji'
            : 'Goods received & payables by supplier',
      ReportData.employees || ReportData.employeeDetail => sw
          ? 'Mauzo na utendaji wa kila mhudumu'
          : 'Sales & ticket performance by staff',
      ReportData.expenses ||
      ReportData.expenseDetail ||
      ReportData.expensePayments =>
        sw
            ? 'Matumizi kwa kundi na njia ya malipo'
            : 'Spending by category & payment method',
      ReportData.payments => sw
          ? 'Fedha taslimu, pesa za simu, kadi na mkopo'
          : 'Cash, mobile money, card & credit split',
      ReportData.discounts ||
      ReportData.discountDetail ||
      ReportData.discountedItems =>
        sw ? 'Punguzo zilizotolewa kwa oda na bidhaa' : 'Discounts given across orders',
      ReportData.hourly || ReportData.weekdays || ReportData.monthly => sw
          ? 'Muda wenye mauzo mengi zaidi'
          : 'Peak sales hours, days & months',
      ReportData.averageBasket => sw
          ? 'Wastani wa thamani na idadi kwa risiti'
          : 'Average receipt value & items/sale',
      _ => report.isMultiStore
          ? (sw ? 'Ulinganisho wa matawi yote' : 'Compare across all branches')
          : '',
    };
  }

  static String? trailingForReport(
    PosReport report,
    PosLocalStore store,
    bool sw,
    _ReportQuickStats stats,
    String currency,
  ) {
    if (report.group == ReportGroup.graphical) {
      return sw ? 'Chati' : 'Chart';
    }
    return switch (report.data) {
      ReportData.sales => formatMoney(stats.todaySales, currency),
      ReportData.lowInventory => '${stats.lowCount}',
      ReportData.outOfStock => '${stats.outCount}',
      ReportData.expiringStock => '${stats.expiringCount}',
      ReportData.items || ReportData.inventory => '${store.inventory.length}',
      ReportData.balances => '${store.debtorCount}',
      _ => report.isMultiStore ? '${store.stores.length}' : null,
    };
  }
}

class _ReportHubRow extends StatelessWidget {
  const _ReportHubRow({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.showDivider,
    required this.onTap,
    this.trailingText,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final bool showDivider;
  final VoidCallback onTap;
  final String? trailingText;

  @override
  Widget build(BuildContext context) {
    return SqRow(
      minHeight: 60,
      leading: Container(
        width: 34,
        height: 34,
        decoration: BoxDecoration(
          color: SqColors.controlFill,
          borderRadius: BorderRadius.circular(SqRadius.md),
        ),
        child: Icon(icon, size: 18, color: SqColors.ink),
      ),
      title: title,
      subtitle: subtitle.isEmpty ? null : subtitle,
      trailing: trailingText == null
          ? null
          : Text(
              trailingText!,
              style: SqText.rowAmount.copyWith(
                fontSize: 13,
                color: SqColors.inkSecondary,
              ),
            ),
      showChevron: true,
      showDivider: showDivider,
      onTap: onTap,
    );
  }
}
