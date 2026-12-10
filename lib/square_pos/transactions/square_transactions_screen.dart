import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../service/barcode_scan_service.dart';
import '../../service/pos_local_store.dart';
import '../../service/pos_order_models.dart';
import '../../ui/reports/pos_report_data.dart';
import '../../utils/currency_formatter.dart';
import '../core/square_core.dart';
import '../reports/square_report_export.dart';
import 'square_transaction_detail_screen.dart';

/// 100% Real Square POS Mobile Transactions screen (Tab 2, ref: 06_transactions.png):
/// - Interactive `All orders ⌄` status selector header + calendar date button
/// - Pill `#F2F2F2` SqSearchField with barcode scan + payment method filter chips
/// - Bold date-grouped section headers (`Today`, `Thursday, Nov 23` + daily total right)
/// - Edge-to-edge 64px hairline rows matching real Square:
///   Left: receipt/customer/items + timestamp · payment method
///   Right: bold tabular amount + subtle status pill (when refunded) + `>`
class SquareTransactionsScreen extends StatefulWidget {
  const SquareTransactionsScreen({super.key, this.showBack = false});

  final bool showBack;

  @override
  State<SquareTransactionsScreen> createState() =>
      _SquareTransactionsScreenState();
}

class _SquareTransactionsScreenState extends State<SquareTransactionsScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  String _query = '';
  String _statusFilter = 'all'; // all | completed | voided
  String _methodFilter = 'all'; // all | cash | mobile | card | credit | split
  String _cashierFilter = 'all';
  String _datePreset = 'today'; // today | yesterday | d7 | d30 | all | custom
  DateTimeRange? _customRange;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  bool _isReversed(CompletedOrder o) => o.isReversed;

  DateTime? _parseOrderDate(CompletedOrder o) {
    final direct = DateTime.tryParse(o.dateTime);
    if (direct != null) return direct.toLocal();
    if (o.date.trim().isNotEmpty) {
      final combined = DateTime.tryParse(
        '${o.date.trim()} ${o.time.trim()}'.trim(),
      );
      if (combined != null) return combined.toLocal();
    }
    return null;
  }

  Future<void> _exportFiltered(List<CompletedOrder> orders, bool sw) async {
    final table = ReportTable(
      [
        ReportColumn(sw ? 'Risiti #' : 'Receipt #'),
        ReportColumn(sw ? 'Tarehe' : 'Date'),
        ReportColumn(sw ? 'Muda' : 'Time'),
        ReportColumn(sw ? 'Mteja' : 'Customer'),
        ReportColumn(sw ? 'Mhudumu' : 'Cashier'),
        ReportColumn(sw ? 'Rejista' : 'Register'),
        ReportColumn(sw ? 'Malipo' : 'Payment'),
        ReportColumn(sw ? 'Hali' : 'Status'),
        ReportColumn(sw ? 'Punguzo' : 'Discount', money: true),
        ReportColumn(sw ? 'Jumla' : 'Total', money: true),
      ],
      [
        for (final o in orders)
          [
            o.receiptNo,
            o.date,
            o.time,
            o.customerName ?? '',
            o.cashierName,
            o.register,
            o.paymentMethod,
            o.status,
            o.discountAmount ?? 0.0,
            o.total,
          ],
      ],
    );
    await SquareReportExporter.showTableExportSheet(
      context,
      table: table,
      title: sw ? 'Miamala ya Mauzo' : 'Transactions',
      range: _customRange,
      filterSummary: [
        _statusTitle(sw),
        if (_methodFilter != 'all') _methodFilter.toUpperCase(),
        if (_cashierFilter != 'all') _cashierFilter,
      ].join(' · '),
    );
  }

  Future<void> _scanReceipt() async {
    final code = await BarcodeScanService.instance.scan(context);
    if (code == null || !mounted) return;
    setState(() {
      _searchCtrl.text = code;
      _query = code;
    });
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(now.year - 5),
      lastDate: DateTime(now.year + 1),
      initialDateRange:
          _customRange ??
          DateTimeRange(start: now.subtract(const Duration(days: 6)), end: now),
    );
    if (picked != null && mounted) {
      setState(() {
        _customRange = picked;
        _datePreset = 'custom';
      });
    }
  }

  (DateTime, DateTime)? _activeDateBounds() {
    final now = DateTime.now();
    final todayStart = DateTime(now.year, now.month, now.day);
    final todayEnd = DateTime(now.year, now.month, now.day, 23, 59, 59);
    switch (_datePreset) {
      case 'today':
        return (todayStart, todayEnd);
      case 'yesterday':
        final y = todayStart.subtract(const Duration(days: 1));
        return (y, DateTime(y.year, y.month, y.day, 23, 59, 59));
      case 'd7':
        return (todayStart.subtract(const Duration(days: 6)), todayEnd);
      case 'd30':
        return (todayStart.subtract(const Duration(days: 29)), todayEnd);
      case 'custom':
        if (_customRange == null) return null;
        return (
          DateTime(
            _customRange!.start.year,
            _customRange!.start.month,
            _customRange!.start.day,
          ),
          DateTime(
            _customRange!.end.year,
            _customRange!.end.month,
            _customRange!.end.day,
            23,
            59,
            59,
          ),
        );
      default:
        return null;
    }
  }

  String _dayHeader(DateTime? d, bool sw, String lang) {
    if (d == null) return sw ? 'Zingine' : 'Earlier';
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final target = DateTime(d.year, d.month, d.day);
    if (target == today) return sw ? 'Leo' : 'Today';
    if (target == today.subtract(const Duration(days: 1))) {
      return sw ? 'Jana' : 'Yesterday';
    }
    try {
      return DateFormat('EEEE, MMMM d', lang).format(target);
    } catch (_) {
      return DateFormat('EEEE, MMMM d').format(target);
    }
  }

  IconData _methodIcon(String method) {
    final lower = method.toLowerCase();
    if (lower.contains('card')) return SqIcons.card;
    if (lower.contains('mobile')) return SqIcons.mobileMoney;
    if (lower.contains('credit') || lower.contains('debit')) {
      return SqIcons.credit;
    }
    return SqIcons.cash;
  }

  String _statusTitle(bool sw) => switch (_statusFilter) {
    'completed' => sw ? 'Zilizokamilika' : 'Completed orders',
    'voided' => sw ? 'Zilizorejeshwa' : 'Refunded orders',
    _ => sw ? 'Oda zote' : 'All orders',
  };

  @override
  Widget build(BuildContext context) {
    SqThemeScope.watch(context);
    final store = context.watch<PosLocalStore>();
    final sw = store.languageCode == 'sw';
    final currency = store.profile.currency;

    final q = _query.trim().toLowerCase();
    final bounds = _activeDateBounds();
    final cashiers =
        store.orders
            .map((o) => o.cashierName.trim())
            .where((name) => name.isNotEmpty)
            .toSet()
            .toList()
          ..sort();
    final filtered = store.orders.where((o) {
      if (bounds != null) {
        final d = _parseOrderDate(o);
        if (d == null || d.isBefore(bounds.$1) || d.isAfter(bounds.$2)) {
          return false;
        }
      }
      if (_statusFilter == 'completed' && _isReversed(o)) return false;
      if (_statusFilter == 'voided' && !_isReversed(o)) return false;
      if (_methodFilter != 'all' &&
          !o.paymentMethod.toLowerCase().contains(_methodFilter)) {
        return false;
      }
      if (_cashierFilter != 'all' && o.cashierName.trim() != _cashierFilter) {
        return false;
      }
      if (q.isEmpty) return true;
      return [
        o.id,
        o.receiptNo,
        o.customerName ?? '',
        o.cashierName,
        o.register,
        o.paymentMethod,
        o.total.toStringAsFixed(0),
        for (final line in o.lines) line.itemName,
      ].any((v) => v.toLowerCase().contains(q));
    }).toList();

    // Group by calendar day preserving chronological order
    final grouped = <String, List<CompletedOrder>>{};
    for (final o in filtered) {
      final parsed = _parseOrderDate(o);
      final label = _dayHeader(parsed, sw, store.languageCode);
      grouped.putIfAbsent(label, () => <CompletedOrder>[]).add(o);
    }

    // Flatten into header + row items for fast ListView.builder rendering
    final entries = <Object>[];
    for (final entry in grouped.entries) {
      final dayTotal = entry.value
          .where((o) => !_isReversed(o))
          .fold<double>(0, (sum, o) => sum + o.total);
      entries.add((entry.key, formatMoney(dayTotal, currency)));
      entries.addAll(entry.value);
    }

    final filteredNetTotal = filtered
        .where((o) => !_isReversed(o))
        .fold<double>(0, (sum, o) => sum + o.total);
    final filteredCount = filtered.length;

    final datePresets = <({String id, String label})>[
      (id: 'today', label: sw ? 'Leo' : 'Today'),
      (id: 'yesterday', label: sw ? 'Jana' : 'Yesterday'),
      (id: 'd7', label: sw ? 'Siku 7' : 'Last 7 days'),
      (id: 'd30', label: sw ? 'Siku 30' : 'Last 30 days'),
      (id: 'all', label: sw ? 'Tarehe zote' : 'All dates'),
    ];

    final methods = <({String id, String label})>[
      (id: 'all', label: sw ? 'Malipo yote' : 'All payments'),
      (id: 'cash', label: sw ? 'Taslimu' : 'Cash'),
      (id: 'mobile', label: 'Mobile Money'),
      (id: 'card', label: sw ? 'Kadi' : 'Card'),
      (id: 'credit', label: sw ? 'Mkopo' : 'Credit'),
      (id: 'split', label: sw ? 'Gawanyo' : 'Split'),
    ];

    return Scaffold(
      backgroundColor: SqColors.canvas,
      body: Column(
        children: [
          // Exact Square Transactions header with interactive `All orders ⌄` dropdown
          Container(
            color: SqColors.canvas,
            child: SafeArea(
              bottom: false,
              child: SizedBox(
                height: 54,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: SqSpace.lg),
                  child: Row(
                    children: [
                      if (widget.showBack) ...[
                        SqCircleButton(
                          icon: SqIcons.back,
                          tooltip: sw ? 'Rudi' : 'Back',
                          onTap: () => Navigator.of(context).maybePop(),
                        ),
                        const SizedBox(width: SqSpace.md),
                      ],
                      Expanded(
                        child: PopupMenuButton<String>(
                          tooltip: sw ? 'Chuja hali ya oda' : 'Filter status',
                          padding: EdgeInsets.zero,
                          position: PopupMenuPosition.under,
                          onSelected: (v) {
                            HapticFeedback.selectionClick();
                            setState(() => _statusFilter = v);
                          },
                          itemBuilder: (_) => [
                            CheckedPopupMenuItem(
                              value: 'all',
                              checked: _statusFilter == 'all',
                              child: Text(sw ? 'Oda zote' : 'All orders'),
                            ),
                            CheckedPopupMenuItem(
                              value: 'completed',
                              checked: _statusFilter == 'completed',
                              child: Text(sw ? 'Zilizokamilika' : 'Completed'),
                            ),
                            CheckedPopupMenuItem(
                              value: 'voided',
                              checked: _statusFilter == 'voided',
                              child: Text(sw ? 'Zilizorejeshwa' : 'Refunded'),
                            ),
                          ],
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Flexible(
                                child: Text(
                                  _statusTitle(sw),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: SqText.pageTitle,
                                ),
                              ),
                              const SizedBox(width: 4),
                              Icon(
                                SqIcons.chevronDown,
                                size: 22,
                                color: SqColors.ink,
                              ),
                            ],
                          ),
                        ),
                      ),
                      if (filtered.isNotEmpty) ...[
                        const SizedBox(width: 8),
                        SqCircleButton(
                          icon: Icons.ios_share_rounded,
                          tooltip: sw ? 'Hamisha miamala' : 'Export',
                          onTap: () => _exportFiltered(filtered, sw),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),

          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
            child: SqSearchField(
              controller: _searchCtrl,
              hintText: sw
                  ? 'Tafuta risiti, mteja au bidhaa'
                  : 'Search by receipt, customer, or item',
              onChanged: (v) => setState(() => _query = v),
              onClear: () => setState(() => _query = ''),
              onScanTap: _scanReceipt,
            ),
          ),

          SizedBox(
            height: 44,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              children: [
                _TransactionFilter(
                  label: sw ? 'Tarehe' : 'Date',
                  value: _datePreset,
                  choices: [
                    ...datePresets,
                    (
                      id: 'custom',
                      label: _datePreset == 'custom' && _customRange != null
                          ? '${DateFormat.MMMd(store.languageCode).format(_customRange!.start)} – ${DateFormat.MMMd(store.languageCode).format(_customRange!.end)}'
                          : (sw ? 'Chagua tarehe' : 'Custom range'),
                    ),
                  ],
                  onSelected: (value) {
                    if (value == 'custom') {
                      _pickDate();
                    } else {
                      setState(() => _datePreset = value);
                    }
                  },
                ),
                const SizedBox(width: 8),
                _TransactionFilter(
                  label: sw ? 'Njia ya malipo' : 'Payment method',
                  value: _methodFilter,
                  choices: methods,
                  onSelected: (v) => setState(() => _methodFilter = v),
                ),
                if (cashiers.length > 1 || _cashierFilter != 'all') ...[
                  const SizedBox(width: 8),
                  _TransactionFilter(
                    label: sw ? 'Mhudumu' : 'Cashier',
                    value: _cashierFilter,
                    choices: [
                      (id: 'all', label: sw ? 'Wahudumu wote' : 'All cashiers'),
                      for (final name in {
                        if (_cashierFilter != 'all') _cashierFilter,
                        ...cashiers,
                      })
                        (id: name, label: name),
                    ],
                    onSelected: (v) => setState(() => _cashierFilter = v),
                  ),
                ],
              ],
            ),
          ),
          if (filteredCount > 0)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              decoration: BoxDecoration(
                border: Border(top: BorderSide(color: SqColors.hairline)),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    sw
                        ? 'Risiti $filteredCount'
                        : '$filteredCount transaction${filteredCount == 1 ? '' : 's'}',
                    style: SqText.caption.copyWith(fontWeight: FontWeight.w500),
                  ),
                  Text(
                    formatMoney(filteredNetTotal, currency),
                    style: SqText.rowAmount.copyWith(fontSize: 13.5),
                  ),
                ],
              ),
            ),
          Divider(height: 1, thickness: 1, color: SqColors.divider),

          Expanded(
            child: entries.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            SqIcons.transactions,
                            size: 38,
                            color: SqColors.inkMuted,
                          ),
                          const SizedBox(height: 12),
                          Text(
                            _datePreset == 'today' &&
                                    _query.isEmpty &&
                                    _statusFilter == 'all' &&
                                    _methodFilter == 'all' &&
                                    _cashierFilter == 'all'
                                ? (sw
                                    ? 'Hakuna miamala ya leo'
                                    : 'No transactions today')
                                : (sw
                                    ? 'Hakuna miamala inayofanana'
                                    : 'No transactions found'),
                            style: SqText.modalTitle,
                          ),
                          if (_query.isNotEmpty ||
                              _statusFilter != 'all' ||
                              _methodFilter != 'all' ||
                              _cashierFilter != 'all' ||
                              (_datePreset != 'all' &&
                                  store.orders.isNotEmpty)) ...[
                            const SizedBox(height: 14),
                            SqSecondaryPillButton(
                              height: 42,
                              label: _query.isEmpty &&
                                      _statusFilter == 'all' &&
                                      _methodFilter == 'all' &&
                                      _cashierFilter == 'all' &&
                                      _datePreset != 'all'
                                  ? (sw
                                      ? 'Onyesha tarehe zote'
                                      : 'Show all dates')
                                  : (sw ? 'Ondoa vichujio' : 'Clear filters'),
                              onPressed: () => setState(() {
                                _searchCtrl.clear();
                                _query = '';
                                _statusFilter = 'all';
                                _methodFilter = 'all';
                                _cashierFilter = 'all';
                                _datePreset = 'all';
                                _customRange = null;
                              }),
                            ),
                          ],
                        ],
                      ),
                    ),
                  )
                : RefreshIndicator(
                    color: SqColors.primary,
                    onRefresh: () => store.refreshFromServer(),
                    child: ListView.builder(
                      padding: const EdgeInsets.only(bottom: 24),
                      itemCount: entries.length,
                      itemBuilder: (context, index) {
                        final entry = entries[index];
                        if (entry is (String, String)) {
                          return SqSectionHeader(
                            title: entry.$1,
                            trailing: entry.$2,
                            uppercase: false,
                          );
                        }
                        final o = entry as CompletedOrder;
                        final reversed = _isReversed(o);
                        final itemSummary = o.lines.length == 1
                            ? o.lines.first.itemName
                            : '${o.lines.length} ${sw ? 'bidhaa' : 'items'}';
                        final primaryTitle =
                            (o.customerName?.trim().isNotEmpty == true)
                            ? o.customerName!.trim()
                            : itemSummary;
                        final metaSub = [
                          o.time,
                          if (o.customerName?.trim().isNotEmpty == true)
                            itemSummary,
                          o.receiptNo,
                        ].where((s) => s.trim().isNotEmpty).join(' · ');

                        return SqRow(
                          minHeight: 64,
                          showChevron: true,
                          onTap: () {
                            Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) =>
                                    SquareTransactionDetailScreen(order: o),
                              ),
                            );
                          },
                          leading: Icon(
                            _methodIcon(o.paymentMethod),
                            size: 21,
                            color: reversed
                                ? SqColors.negativeFg
                                : SqColors.inkSecondary,
                          ),
                          title: primaryTitle,
                          titleColor: reversed
                              ? SqColors.inkMuted
                              : SqColors.ink,
                          subtitle: metaSub,
                          trailing: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                formatMoney(o.total, currency),
                                style: SqText.rowAmount.copyWith(
                                  color: reversed
                                      ? SqColors.inkMuted
                                      : SqColors.ink,
                                  decoration: reversed
                                      ? TextDecoration.lineThrough
                                      : null,
                                ),
                              ),
                              if (reversed) ...[
                                const SizedBox(height: 3),
                                SqStatusPill(
                                  label: o.status,
                                  tone: SqTone.negative,
                                ),
                              ],
                            ],
                          ),
                        );
                      },
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

class _TransactionFilter extends StatelessWidget {
  const _TransactionFilter({
    required this.label,
    required this.value,
    required this.choices,
    required this.onSelected,
  });

  final String label;
  final String value;
  final List<({String id, String label})> choices;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) {
    final active = choices.firstWhere((choice) => choice.id == value);
    final filtered = value != 'all';
    return PopupMenuButton<String>(
      tooltip: label,
      position: PopupMenuPosition.under,
      onSelected: onSelected,
      itemBuilder: (_) => [
        for (final choice in choices)
          CheckedPopupMenuItem(
            value: choice.id,
            checked: choice.id == value,
            child: Text(choice.label),
          ),
      ],
      child: Container(
        height: 36,
        padding: const EdgeInsets.symmetric(horizontal: 13),
        decoration: ShapeDecoration(
          color: filtered ? SqColors.primary : Colors.transparent,
          shape: StadiumBorder(
            side: filtered
                ? BorderSide.none
                : BorderSide(color: SqColors.border),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              active.label,
              style: SqText.label.copyWith(
                fontSize: 13,
                color: filtered ? SqColors.onPrimary : SqColors.ink,
              ),
            ),
            const SizedBox(width: 4),
            Icon(
              SqIcons.chevronDown,
              size: 16,
              color: filtered ? SqColors.onPrimary : SqColors.inkMuted,
            ),
          ],
        ),
      ),
    );
  }
}
