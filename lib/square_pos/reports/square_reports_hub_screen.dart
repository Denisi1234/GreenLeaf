import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../l10n/app_strings.dart';
import '../../service/pos_local_store.dart';
import '../../ui/reports/pos_report_catalog.dart';
import '../core/square_core.dart';
import 'square_report_viewer_screen.dart';

/// Complete 100% Square POS Mobile Reports Hub including every legacy report
/// section (`Essential`, `Graphical Charts`, `Summary`, `Detailed`,
/// `Inventory`, `Accounting & Register`, `Aza POS Operations`, and `Multi-Store`).
class SquareReportsHubScreen extends StatefulWidget {
  const SquareReportsHubScreen({super.key});

  @override
  State<SquareReportsHubScreen> createState() => _SquareReportsHubScreenState();
}

class _SquareReportsHubScreenState extends State<SquareReportsHubScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  String _query = '';
  String _selectedChip = 'all';

  static const Set<ReportData> _essentialSet = <ReportData>{
    ReportData.sales,
    ReportData.salesDetail,
    ReportData.items,
    ReportData.lowInventory,
    ReportData.profitLoss,
    ReportData.cashUp,
    ReportData.shifts,
    ReportData.expenses,
  };

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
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

  @override
  Widget build(BuildContext context) {
    SqThemeScope.watch(context);
    final store = context.watch<PosLocalStore>();
    final strings = AppStrings.of(store.languageCode);
    final sw = strings.isSwahili;
    final storeCount = store.stores.length;

    final q = _query.trim().toLowerCase();

    final essentialReports = <PosReport>[
      for (final r in posReports)
        if (_essentialSet.contains(r.data) && !r.chart) r,
    ];

    final sections = <({String id, ReportGroup group, String label})>[
      (
        id: 'graphical',
        group: ReportGroup.graphical,
        label: strings.text(ReportGroup.graphical.label).toUpperCase(),
      ),
      (
        id: 'summary',
        group: ReportGroup.summary,
        label: strings.text(ReportGroup.summary.label).toUpperCase(),
      ),
      (
        id: 'detailed',
        group: ReportGroup.detailed,
        label: strings.text(ReportGroup.detailed.label).toUpperCase(),
      ),
      (
        id: 'inventory',
        group: ReportGroup.inventory,
        label: strings.text(ReportGroup.inventory.label).toUpperCase(),
      ),
      (
        id: 'accounting',
        group: ReportGroup.accounting,
        label: strings.text(ReportGroup.accounting.label).toUpperCase(),
      ),
      (
        id: 'operations',
        group: ReportGroup.operations,
        label: strings.text(ReportGroup.operations.label).toUpperCase(),
      ),
      (
        id: 'multistore',
        group: ReportGroup.multiStore,
        label: strings.text(ReportGroup.multiStore.label).toUpperCase(),
      ),
    ];

    bool matchesQuery(PosReport r) {
      if (q.isEmpty) return true;
      return r.title.toLowerCase().contains(q) ||
          strings.text(r.title).toLowerCase().contains(q) ||
          r.group.label.toLowerCase().contains(q) ||
          strings.text(r.group.label).toLowerCase().contains(q);
    }

    final entries = <Object>[];

    if ((_selectedChip == 'all' || _selectedChip == 'essential') &&
        q.isEmpty &&
        essentialReports.isNotEmpty) {
      entries.add(sw ? 'RIPOTI MUHIMU' : 'ESSENTIAL REPORTS');
      entries.addAll(essentialReports);
    }

    if (_selectedChip != 'essential') {
      for (final sec in sections) {
        if (_selectedChip != 'all' && _selectedChip != sec.id) continue;
        final items = posReports
            .where((r) => r.group == sec.group && matchesQuery(r))
            .toList();
        if (items.isEmpty) continue;
        entries.add(sec.label);
        entries.addAll(items);
      }
    } else if (q.isNotEmpty) {
      final items = essentialReports.where(matchesQuery).toList();
      if (items.isNotEmpty) {
        entries.add(sw ? 'RIPOTI MUHIMU' : 'ESSENTIAL REPORTS');
        entries.addAll(items);
      }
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
              hintText: sw ? 'Tafuta ripoti' : 'Search reports',
              onChanged: (v) => setState(() => _query = v),
              onClear: () => setState(() => _query = ''),
            ),
          ),
          SizedBox(
            height: 44,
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
            child: entries.isEmpty
                ? Center(
                    child: Text(
                      sw ? 'Hakuna ripoti' : 'No matching reports',
                      style: SqText.rowSubtitle.copyWith(fontSize: 15),
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.only(bottom: 28),
                    itemCount: entries.length,
                    itemBuilder: (context, index) {
                      final entry = entries[index];
                      if (entry is String) {
                        return SqSectionHeader(
                          title: entry,
                          subtleBackground: true,
                          trailing: entry ==
                                  strings
                                      .text(ReportGroup.multiStore.label)
                                      .toUpperCase()
                              ? (sw
                                  ? '$storeCount maduka'
                                  : '$storeCount stores')
                              : null,
                        );
                      }
                      final report = entry as PosReport;
                      return _ReportHubRow(
                        report: report,
                        title: strings.text(report.title),
                        icon: _iconForReport(report),
                        sw: sw,
                        onTap: () {
                          Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) =>
                                  SquareReportViewerScreen(report: report),
                            ),
                          );
                        },
                      );
                    },
                  ),
          ),
        ],
      ),
    );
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
}

class _ReportHubRow extends StatelessWidget {
  const _ReportHubRow({
    required this.report,
    required this.title,
    required this.icon,
    required this.sw,
    required this.onTap,
  });

  final PosReport report;
  final String title;
  final IconData icon;
  final bool sw;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return SqRow(
      minHeight: 54,
      leading: Icon(icon, size: 20, color: SqColors.inkSecondary),
      title: title,
      showChevron: true,
      onTap: onTap,
    );
  }
}
