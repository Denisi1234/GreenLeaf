import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../service/debit_statement_service.dart';
import '../../service/pos_local_store.dart';
import '../../ui/models/customer_data.dart';
import '../../utils/currency_formatter.dart';
import '../core/square_core.dart';
import 'square_customer_detail_screen.dart';
import 'square_customer_form_screen.dart';

/// Unified 100% Square POS Mobile "Add Customer" / "Customers & Credit" screen.
/// Replaces both legacy CustomersPage and DebtorsPage:
/// - `All`, `Credit due`, `VIP`, `Wholesale`, `Retail`, `Credit` filters + sort toggle
/// - Receivable summary strip when credit exists + aging badges
/// - Shared 1-tap `Collect` payment sheet with payment method & partial presets
class SquareCustomersScreen extends StatefulWidget {
  const SquareCustomersScreen({
    super.key,
    this.isSelectionMode = false,
  });

  final bool isSelectionMode;

  /// Reusable Credit Payment Collection sheet (shared by Customers list & detail).
  static Future<void> showCollectPaymentSheet(
    BuildContext context,
    PosLocalStore store,
    CustomerData customer,
  ) =>
      _showDebitLedgerSheet(context, store, customer, isCharge: false);

  /// Records a standalone customer debit without a POS sale.
  static Future<void> showRecordDebitSheet(
    BuildContext context,
    PosLocalStore store,
    CustomerData customer,
  ) =>
      _showDebitLedgerSheet(context, store, customer, isCharge: true);

  static Future<void> _showDebitLedgerSheet(
    BuildContext context,
    PosLocalStore store,
    CustomerData customer, {
    required bool isCharge,
  }) async {
    final sw = store.languageCode == 'sw';
    final currency = store.profile.currency;
    final balance = customer.debitBalance;
    final amtCtrl = TextEditingController(
      text: isCharge ? '' : balance.toStringAsFixed(0),
    );
    final paidUpfrontCtrl = TextEditingController();
    final noteCtrl = TextEditingController();
    String method = 'Cash';

    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: SqColors.surface,
      builder: (sheetCtx) => SqSheetScope(
        disposables: [amtCtrl, paidUpfrontCtrl, noteCtrl],
        builder: (sheetCtx) => StatefulBuilder(
          builder: (sheetCtx, setSheet) {
            final currentAmt =
                double.tryParse(amtCtrl.text.trim().replaceAll(',', '')) ?? 0;
            final currentPaid = (double.tryParse(
                        paidUpfrontCtrl.text.trim().replaceAll(',', '')) ??
                    0)
                .clamp(0.0, currentAmt > 0 ? currentAmt : 0.0)
                .toDouble();
            final netCredit =
                ((currentAmt - currentPaid).clamp(0.0, currentAmt) * 100)
                        .round() /
                    100;
            final halfAmt = currentAmt > 0
                ? ((currentAmt / 2) * 100).round() / 100
                : 0.0;

            return Padding(
              padding: EdgeInsets.only(
                bottom: MediaQuery.viewInsetsOf(sheetCtx).bottom,
              ),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.sizeOf(sheetCtx).height * 0.85,
                ),
                child: SafeArea(
                  top: false,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SqModalHeader(
                        title: isCharge
                            ? (sw ? 'Rekodi deni' : 'Add debit')
                            : (sw
                                ? 'Pokea malipo ya deni'
                                : 'Collect credit payment'),
                        subtitle: customer.name,
                        actionLabel: sw ? 'Hifadhi' : 'Record',
                        onAction: () => Navigator.of(sheetCtx).pop(true),
                      ),
                      Flexible(
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${sw ? 'Salio la sasa' : 'Current balance'}: ${formatMoney(balance, currency)}',
                                style: SqText.rowAmount.copyWith(
                                  color: balance > 0
                                      ? SqColors.negativeFg
                                      : SqColors.inkMuted,
                                ),
                              ),
                              if (!isCharge) ...[
                                const SizedBox(height: 10),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 8,
                                  children: [
                                    for (final pct in const [25, 50, 100])
                                      SqFilterChip(
                                        label: pct == 100
                                            ? (sw ? 'Yote (100%)' : 'Full')
                                            : '$pct%',
                                        selected: false,
                                        onTap: () {
                                          final v =
                                              ((balance * pct / 100) * 100)
                                                      .round() /
                                                  100;
                                          setSheet(() {
                                            amtCtrl.text = v.toStringAsFixed(0);
                                          });
                                        },
                                      ),
                                  ],
                                ),
                              ],
                              const SizedBox(height: 12),
                              TextField(
                                controller: amtCtrl,
                                autofocus: true,
                                keyboardType:
                                    const TextInputType.numberWithOptions(
                                  decimal: true,
                                ),
                                style: SqText.rowAmount,
                                decoration: InputDecoration(
                                  labelText: isCharge
                                      ? (sw ? 'Kiasi cha deni' : 'Debit amount')
                                      : (sw
                                          ? 'Kiasi kilicholipwa'
                                          : 'Amount received'),
                                  prefixText: '$currency ',
                                ),
                                onChanged: isCharge
                                    ? (_) => setSheet(() {})
                                    : null,
                              ),
                              if (isCharge) ...[
                                const SizedBox(height: 12),
                                Row(
                                  children: [
                                    Expanded(
                                      child: TextField(
                                        controller: paidUpfrontCtrl,
                                        keyboardType: const TextInputType
                                            .numberWithOptions(
                                          decimal: true,
                                        ),
                                        decoration: InputDecoration(
                                          labelText: sw
                                              ? 'Imelipwa sasa (hiari)'
                                              : 'Paid now (optional)',
                                          prefixText: '$currency ',
                                        ),
                                        onChanged: (_) => setSheet(() {}),
                                      ),
                                    ),
                                    if (halfAmt > 0) ...[
                                      const SizedBox(width: 8),
                                      SqFilterChip(
                                        label:
                                            sw ? 'Nusu (50%)' : 'Half (50%)',
                                        selected: (currentPaid - halfAmt).abs() <
                                            0.01,
                                        onTap: () => setSheet(() {
                                          paidUpfrontCtrl.text =
                                              halfAmt.toStringAsFixed(0);
                                        }),
                                      ),
                                    ],
                                  ],
                                ),
                                if (currentPaid > 0 && currentAmt > 0) ...[
                                  const SizedBox(height: 8),
                                  Text(
                                    sw
                                        ? 'Deni linalorekodiwa: ${formatMoney(netCredit, currency)}'
                                        : 'Remaining on credit: ${formatMoney(netCredit, currency)}',
                                    style: SqText.rowSubtitle.copyWith(
                                      color: SqColors.negativeFg,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ],
                              if (!isCharge) ...[
                                const SizedBox(height: 14),
                                Text(
                                  sw ? 'NJIA YA MALIPO' : 'PAYMENT METHOD',
                                  style: SqText.sectionLabel,
                                ),
                                const SizedBox(height: 8),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 8,
                                  children: [
                                    for (final m in const [
                                      'Cash',
                                      'Mobile Money',
                                      'Bank',
                                    ])
                                      SqFilterChip(
                                        label: m,
                                        selected: method == m,
                                        onTap: () => setSheet(() => method = m),
                                      ),
                                  ],
                                ),
                              ],
                              const SizedBox(height: 12),
                              TextField(
                                controller: noteCtrl,
                                decoration: InputDecoration(
                                  labelText: isCharge
                                      ? (sw
                                          ? 'Maelezo / Sababu (hiari)'
                                          : 'Note / reason (optional)')
                                      : (sw
                                          ? 'Maelezo (hiari)'
                                          : 'Note (optional)'),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
    final amt =
        double.tryParse(amtCtrl.text.trim().replaceAll(',', '')) ?? 0;
    final rawPaidUpfront =
        double.tryParse(paidUpfrontCtrl.text.trim().replaceAll(',', '')) ?? 0;
    final paidUpfront = rawPaidUpfront.clamp(0.0, amt > 0 ? amt : 0.0).toDouble();
    final rawNote = noteCtrl.text.trim();

    if (ok == true && amt > 0 && context.mounted) {
      final actor = store.currentUser?.name ?? store.profile.ownerName;
      if (isCharge) {
        final remainingCredit = ((amt - paidUpfront) * 100).round() / 100;
        if (remainingCredit <= 0.005) {
          showSqToast(
            context,
            sw
                ? 'Kiasi chote kimelipwa — hakuna deni lililobaki'
                : 'Full amount paid — no remaining credit',
          );
          return;
        }
        await store.recordDebtCharge(
          customerId: customer.id,
          amount: amt,
          note: rawNote,
          recordedBy: actor,
        );
        if (paidUpfront > 0.005) {
          await store.recordDebtPayment(
            customerId: customer.id,
            amount: paidUpfront,
            note: rawNote.isEmpty
                ? (sw ? 'Malipo ya awali' : 'Upfront payment')
                : '${sw ? 'Awali' : 'Upfront'} · $rawNote',
            recordedBy: actor,
          );
        }
        if (context.mounted) {
          showSqToast(
            context,
            sw
                ? 'Deni la ${customer.name} limerekodiwa'
                : 'Recorded debit for ${customer.name}',
          );
        }
      } else {
        final combinedNote = rawNote.isEmpty ? method : '$method · $rawNote';
        await store.recordDebtPayment(
          customerId: customer.id,
          amount: amt,
          note: combinedNote,
          recordedBy: actor,
        );
        if (context.mounted) {
          showSqToast(
            context,
            sw
                ? 'Malipo ya ${customer.name} yamerekodiwa'
                : 'Recorded payment for ${customer.name}',
          );
        }
      }
    }
  }

  @override
  State<SquareCustomersScreen> createState() => _SquareCustomersScreenState();
}

class _SquareCustomersScreenState extends State<SquareCustomersScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  String _query = '';
  String _filter = 'all';
  String _sortBy = 'az'; // az | balance

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _openCreate() async {
    final created = await Navigator.of(context).push<CustomerData>(
      MaterialPageRoute<CustomerData>(
        builder: (_) => const SquareCustomerFormScreen(),
      ),
    );
    if (created != null && mounted && widget.isSelectionMode) {
      Navigator.of(context).pop(created.name);
    }
  }

  @override
  Widget build(BuildContext context) {
    SqThemeScope.watch(context);
    final store = context.watch<PosLocalStore>();
    final sw = store.languageCode == 'sw';
    final currency = store.profile.currency;

    final all = List<CustomerData>.from(store.customers);
    final q = _query.trim().toLowerCase();
    final filtered = all.where((c) {
      final matchesQ = q.isEmpty ||
          c.name.toLowerCase().contains(q) ||
          c.phone.toLowerCase().contains(q) ||
          c.email.toLowerCase().contains(q);
      final matchesFilter = switch (_filter) {
        'debtors' => c.debitBalance > 0,
        'vip' => c.tags.any((t) => t.toLowerCase() == 'vip'),
        'wholesale' => c.tags.any((t) => t.toLowerCase() == 'wholesale'),
        'retail' => c.tags.any((t) => t.toLowerCase() == 'retail'),
        'credit' => c.tags.any((t) => t.toLowerCase() == 'credit'),
        _ => true,
      };
      return matchesQ && matchesFilter;
    }).toList();
    if (_sortBy == 'balance') {
      filtered.sort((a, b) => b.debitBalance.compareTo(a.debitBalance));
    } else {
      filtered.sort(
        (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
      );
    }

    // Group alphabetically (A, B, C...) when sorted A-Z
    final entries = <Object>[];
    if (_sortBy == 'balance') {
      entries.addAll(filtered);
    } else {
      String? lastLetter;
      for (final c in filtered) {
        final trimmed = c.name.trim();
        final first = trimmed.isNotEmpty ? trimmed[0].toUpperCase() : '#';
        final letter = RegExp(r'[A-Z]').hasMatch(first) ? first : '#';
        if (letter != lastLetter) {
          entries.add(letter);
          lastLetter = letter;
        }
        entries.add(c);
      }
    }

    final outstanding = store.outstandingDebit;
    final collectedMonth = store.debitCollectedSince(
      DateTime(DateTime.now().year, DateTime.now().month, 1),
    );
    final debtorCount = store.debtorCount;

    return Scaffold(
      backgroundColor: SqColors.canvas,
      body: Column(
        children: [
          widget.isSelectionMode
              ? SqModalHeader(
                  title: sw ? 'Chagua mteja' : 'Add Customer',
                  actionLabel: sw ? 'Ongeza' : 'Create',
                  onAction: _openCreate,
                )
              : SqTopBar(
                  title: sw ? 'Wateja na Madeni' : 'Customers',
                  showBack: true,
                  showDivider: false,
                  actions: [
                    SqCircleButton(
                      icon: Icons.swap_vert_rounded,
                      tooltip: _sortBy == 'balance'
                          ? (sw ? 'Panga A–Z' : 'Sort A–Z')
                          : (sw ? 'Panga kwa deni' : 'Sort by balance'),
                      onTap: () => setState(
                        () => _sortBy = _sortBy == 'az' ? 'balance' : 'az',
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilledButton(
                      onPressed: _openCreate,
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(0, 36),
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        shape: SqRadius.actionShape,
                        textStyle: SqText.button.copyWith(fontSize: 13.5),
                      ),
                      child: Text(sw ? 'Ongeza' : 'Create'),
                    ),
                  ],
                ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SqSearchField(
                  controller: _searchCtrl,
                  hintText: sw ? 'Tafuta wateja' : 'Search customers',
                  onChanged: (v) => setState(() => _query = v),
                  onClear: () => setState(() => _query = ''),
                ),
                const SizedBox(height: 10),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      SqFilterChip(
                        label: sw
                            ? 'Wote (${all.length})'
                            : 'All (${all.length})',
                        selected: _filter == 'all',
                        onTap: () => setState(() => _filter = 'all'),
                      ),
                      const SizedBox(width: 8),
                      SqFilterChip(
                        label: sw
                            ? 'Madeni ($debtorCount)'
                            : 'Balance due ($debtorCount)',
                        dotColor: debtorCount > 0 ? SqColors.negativeFg : null,
                        selected: _filter == 'debtors',
                        onTap: () => setState(() => _filter = 'debtors'),
                      ),
                      const SizedBox(width: 8),
                      SqFilterChip(
                        label: 'VIP',
                        selected: _filter == 'vip',
                        onTap: () => setState(() => _filter = 'vip'),
                      ),
                      const SizedBox(width: 8),
                      SqFilterChip(
                        label: sw ? 'Jumla' : 'Wholesale',
                        selected: _filter == 'wholesale',
                        onTap: () => setState(() => _filter = 'wholesale'),
                      ),
                      const SizedBox(width: 8),
                      SqFilterChip(
                        label: sw ? 'Rejareja' : 'Retail',
                        selected: _filter == 'retail',
                        onTap: () => setState(() => _filter = 'retail'),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (!widget.isSelectionMode &&
              (outstanding > 0 || collectedMonth > 0)) ...[
            Divider(height: 1, thickness: 1, color: SqColors.divider),
            IntrinsicHeight(
              child: Row(
                children: [
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 11),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(sw ? 'MADENI YOTE' : 'RECEIVABLE',
                              style: SqText.sectionLabel),
                          const SizedBox(height: 3),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Text(
                              formatMoney(outstanding, currency),
                              style: SqText.kpiValue.copyWith(
                                fontSize: 17,
                                color: outstanding > 0
                                    ? SqColors.negativeFg
                                    : SqColors.ink,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  VerticalDivider(
                      width: 1, thickness: 1, color: SqColors.divider),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 11),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(sw ? 'YALIYOKUSANYWA' : 'COLLECTED (MO)',
                              style: SqText.sectionLabel),
                          const SizedBox(height: 3),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Text(
                              formatMoney(collectedMonth, currency),
                              style: SqText.kpiValue.copyWith(
                                fontSize: 17,
                                color: SqColors.positiveFg,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          Divider(height: 1, thickness: 1, color: SqColors.divider),
          Expanded(
            child: entries.isEmpty
                ? Center(
                    child: Text(
                      sw ? 'Hakuna wateja' : 'No customers found',
                      style: SqText.rowSubtitle.copyWith(fontSize: 15),
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.only(bottom: 24),
                    itemCount: entries.length,
                    itemBuilder: (context, index) {
                      final entry = entries[index];
                      if (entry is String) {
                        return SqSectionHeader(
                          title: entry,
                          subtleBackground: true,
                        );
                      }
                      final c = entry as CustomerData;
                      final hasDebt = c.debitBalance > 0;
                      final aging = hasDebt
                          ? DebitStatementService.getAgingCategory(c, store)
                          : DebtAgingCategory.settled;
                      final agingLabel = switch (aging) {
                        DebtAgingCategory.critical =>
                          sw ? 'Imechelewa 30d+' : 'Overdue 30d+',
                        DebtAgingCategory.overdue =>
                          sw ? 'Imechelewa 16d+' : 'Overdue 16d+',
                        DebtAgingCategory.attention =>
                          sw ? 'Siku 8–15' : '8–15d',
                        _ => '',
                      };
                      final sub = [
                        if (c.phone.trim().isNotEmpty) c.phone.trim(),
                        if (agingLabel.isNotEmpty) agingLabel,
                        if (agingLabel.isEmpty && c.email.trim().isNotEmpty)
                          c.email.trim(),
                      ].join(' · ');
                      return SqRow(
                        minHeight: 62,
                        leading: SqAvatar(name: c.name, size: 40),
                        title: c.name,
                        subtitle: sub,
                        trailing: hasDebt
                            ? Text(
                                formatMoney(c.debitBalance, currency),
                                style: SqText.rowAmount.copyWith(
                                  fontSize: 13.5,
                                  color: SqColors.negativeFg,
                                ),
                              )
                            : null,
                        showChevron: !widget.isSelectionMode,
                        onTap: () {
                          if (widget.isSelectionMode) {
                            Navigator.of(context).pop(c.name);
                            return;
                          }
                          Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) =>
                                  SquareCustomerDetailScreen(customerId: c.id),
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
}
