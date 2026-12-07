import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../l10n/app_strings.dart';
import '../../service/debit_statement_service.dart';
import '../../service/pos_local_store.dart';
import '../../service/pos_order_models.dart';
import '../../ui/models/customer_data.dart';
import '../../utils/currency_formatter.dart';
import '../core/square_core.dart';
import '../transactions/square_transaction_detail_screen.dart';
import 'square_customer_form_screen.dart';
import 'square_customers_screen.dart';

/// Brand-new 100% Square POS Mobile Customer Detail & Credit Ledger screen.
class SquareCustomerDetailScreen extends StatelessWidget {
  const SquareCustomerDetailScreen({
    super.key,
    required this.customerId,
  });

  final String customerId;

  Future<void> _launchPhone(String phone, String scheme) async {
    final cleaned = phone.replaceAll(RegExp(r'[^0-9+]'), '');
    if (cleaned.isEmpty) return;
    final uri = Uri.parse('$scheme:$cleaned');
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  Future<void> _collectPayment(
    BuildContext context,
    PosLocalStore store,
    CustomerData customer,
  ) =>
      SquareCustomersScreen.showCollectPaymentSheet(context, store, customer);

  Future<void> _openStatementActions(
    BuildContext context,
    PosLocalStore store,
    CustomerData customer,
  ) async {
    final sw = store.languageCode == 'sw';
    final strings = AppStrings.of(store.languageCode);
    final action = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: SqColors.surface,
      builder: (sheetCtx) => SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SqModalHeader(
              title: sw ? 'Taarifa ya akaunti (PDF)' : 'Statement of account',
              subtitle: customer.name,
            ),
            SqRow(
              leading: Icon(SqIcons.print, size: 20, color: SqColors.ink),
              title: sw ? 'Chapisha PDF' : 'Print Statement PDF',
              showChevron: true,
              onTap: () => Navigator.of(sheetCtx).pop('print'),
            ),
            SqRow(
              leading: Icon(SqIcons.share, size: 20, color: SqColors.ink),
              title: sw ? 'Shiriki PDF' : 'Share Statement PDF',
              showChevron: true,
              showDivider: false,
              onTap: () => Navigator.of(sheetCtx).pop('share'),
            ),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
    if (action == null || !context.mounted) return;
    if (action == 'print') {
      await DebitStatementService.printStatementPdf(
        customer: customer,
        store: store,
        strings: strings,
      );
    } else {
      await DebitStatementService.generateAndSharePdf(
        customer: customer,
        store: store,
        strings: strings,
      );
    }
  }

  Future<void> _confirmDelete(
    BuildContext context,
    PosLocalStore store,
    CustomerData customer,
  ) async {
    final sw = store.languageCode == 'sw';
    final confirmed = await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: SqColors.surface,
      builder: (ctx) => SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SqDragHandle(),
              const SizedBox(height: 14),
              Text(
                sw ? 'Futa mteja huyu?' : 'Delete customer?',
                style: SqText.modalTitle,
              ),
              const SizedBox(height: 8),
              Text(
                sw
                    ? 'Ondoa ${customer.name} kwenye orodha ya wateja. Oda za zamani zitabaki.'
                    : 'Remove ${customer.name} from your directory. Past transactions will remain intact.',
                style: SqText.rowSubtitle,
              ),
              const SizedBox(height: 20),
              SqPrimaryPillButton(
                label: sw ? 'Futa mteja' : 'Delete customer',
                backgroundColor: SqColors.destructiveFill,
                onPressed: () => Navigator.of(ctx).pop(true),
              ),
              const SizedBox(height: 10),
              SqSecondaryPillButton(
                label: sw ? 'Ghairi' : 'Cancel',
                onPressed: () => Navigator.of(ctx).pop(false),
              ),
            ],
          ),
        ),
      ),
    );
    if (confirmed == true && context.mounted) {
      await store.deleteCustomer(customer.id);
      if (context.mounted) {
        showSqToast(
          context,
          sw ? 'Mteja amefutwa' : 'Customer deleted',
        );
        Navigator.of(context).pop();
      }
    }
  }

  DateTime? _latestOrderDate(List<CompletedOrder> orders) {
    DateTime? latest;
    for (final o in orders) {
      final d = DateTime.tryParse(o.dateTime);
      if (d == null) continue;
      if (latest == null || d.isAfter(latest)) latest = d;
    }
    return latest;
  }

  @override
  Widget build(BuildContext context) {
    SqThemeScope.watch(context);
    final store = context.watch<PosLocalStore>();
    final canManagePayments = store.hasPermission('Manage Payments');
    final sw = store.languageCode == 'sw';
    final currency = store.profile.currency;

    CustomerData? customer;
    for (final c in store.customers) {
      if (c.id == customerId) {
        customer = c;
        break;
      }
    }

    if (customer == null) {
      return Scaffold(
        backgroundColor: SqColors.canvas,
        body: Column(
          children: [
            SqTopBar(title: sw ? 'Mteja' : 'Customer', showBack: true),
            Expanded(
              child: Center(
                child: Text(
                  sw ? 'Mteja hapatikani tena' : 'Customer no longer exists',
                  style: SqText.rowSubtitle,
                ),
              ),
            ),
          ],
        ),
      );
    }

    final c = customer;
    final orders = store.ordersForCustomer(c.name);
    final totalSpent = orders.fold<double>(0, (sum, o) => sum + o.total);
    final avgOrder = orders.isEmpty ? 0.0 : totalSpent / orders.length;
    final lastVisit = _latestOrderDate(orders);
    final ledger = store.debitEntriesFor(c.id);
    final hasDebt = c.debitBalance > 0;
    final agingDays =
        hasDebt ? DebitStatementService.getAgingDays(c, store) : 0;
    final agingCat = DebitStatementService.getAgingCategory(c, store);
    final canEditCustomer =
        store.hasPermission('View Sales') || canManagePayments;

    return Scaffold(
      backgroundColor: SqColors.canvas,
      body: Column(
        children: [
          SqTopBar(
            title: sw ? 'Wasifu wa mteja' : 'Customer',
            showBack: true,
            actions: [
              if (canEditCustomer)
                SqCircleButton(
                  icon: Icons.edit_outlined,
                  tooltip: sw ? 'Hariri' : 'Edit',
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<CustomerData>(
                      builder: (_) => SquareCustomerFormScreen(existing: c),
                    ),
                  ),
                ),
              if (canManagePayments) ...[
                const SizedBox(width: 8),
                SqCircleButton(
                  icon: Icons.delete_outline_rounded,
                  iconColor: SqColors.negativeFg,
                  tooltip: sw ? 'Futa' : 'Delete',
                  onTap: () => _confirmDelete(context, store, c),
                ),
              ],
            ],
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.only(bottom: 32),
              children: [
                // Identity header
                Container(
                  color: SqColors.canvas,
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          SqAvatar(name: c.name, size: 52),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(c.name, style: SqText.pageTitle),
                                if (c.phone.trim().isNotEmpty) ...[
                                  const SizedBox(height: 2),
                                  Text(c.phone.trim(),
                                      style: SqText.rowSubtitle),
                                ],
                                if (c.email.trim().isNotEmpty) ...[
                                  const SizedBox(height: 2),
                                  Text(c.email.trim(),
                                      style: SqText.rowSubtitle),
                                ],
                              ],
                            ),
                          ),
                        ],
                      ),
                      if (c.tags.isNotEmpty) ...[
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: c.tags
                              .map(
                                (t) => Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 10, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: SqColors.surfaceMuted,
                                    borderRadius: BorderRadius.circular(
                                        SqRadius.pill),
                                  ),
                                  child: Text(
                                    t,
                                    style: SqText.label.copyWith(fontSize: 12),
                                  ),
                                ),
                              )
                              .toList(),
                        ),
                      ],
                      if (c.phone.trim().isNotEmpty) ...[
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            Expanded(
                              child: SqSecondaryPillButton(
                                height: 40,
                                label: sw ? 'Piga simu' : 'Call',
                                onPressed: () => _launchPhone(c.phone, 'tel'),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: SqSecondaryPillButton(
                                height: 40,
                                label: 'SMS',
                                onPressed: () => hasDebt
                                    ? DebitStatementService.sendSmsReminder(
                                        customer: c,
                                        store: store,
                                        isSwahili: sw,
                                      )
                                    : _launchPhone(c.phone, 'sms'),
                              ),
                            ),
                            if (hasDebt && canManagePayments) ...[
                              const SizedBox(width: 8),
                              Expanded(
                                child: SqSecondaryPillButton(
                                  height: 40,
                                  label: 'WhatsApp',
                                  onPressed: () =>
                                      DebitStatementService.sendWhatsAppReminder(
                                    customer: c,
                                    store: store,
                                    isSwahili: sw,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ],
                    ],
                  ),
                ),

                // Credit Balance & Ledger
                if (hasDebt || ledger.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Container(
                    color: SqColors.canvas,
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Text(
                              sw ? 'SALIO LA MKOPO' : 'CREDIT BALANCE',
                              style: SqText.sectionLabel,
                            ),
                            const Spacer(),
                            if (hasDebt)
                              SqStatusPill(
                                label: agingDays > 0
                                    ? (sw ? 'Siku $agingDays' : '${agingDays}d overdue')
                                    : (sw ? 'Sasa' : 'Current'),
                                tone: agingCat == DebtAgingCategory.critical ||
                                        agingCat == DebtAgingCategory.overdue
                                    ? SqTone.negative
                                    : agingCat == DebtAgingCategory.attention
                                        ? SqTone.warning
                                        : SqTone.neutral,
                              ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          formatMoney(c.debitBalance, currency),
                          style: SqText.amountHero.copyWith(
                            fontSize: 28,
                            color: hasDebt
                                ? SqColors.negativeFg
                                : SqColors.positiveFg,
                          ),
                        ),
                        if (canManagePayments &&
                            (hasDebt || ledger.isNotEmpty)) ...[
                          const SizedBox(height: 14),
                          Row(
                            children: [
                              if (hasDebt) ...[
                                Expanded(
                                  child: SqPrimaryPillButton(
                                    height: 44,
                                    label: sw ? 'Pokea malipo' : 'Collect',
                                    onPressed: () =>
                                        _collectPayment(context, store, c),
                                  ),
                                ),
                                const SizedBox(width: 10),
                              ],
                              Expanded(
                                child: SqSecondaryPillButton(
                                  height: 44,
                                  label: sw ? 'Taarifa PDF' : 'Statement PDF',
                                  onPressed: () =>
                                      _openStatementActions(context, store, c),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                  if (ledger.isNotEmpty) ...[
                    Divider(
                        height: 1, thickness: 1, color: SqColors.divider),
                    Container(
                      color: SqColors.canvas,
                      child: Column(
                        children: [
                          for (final entry in ledger.take(15))
                            SqRow(
                              minHeight: 54,
                              title: entry.isPayment
                                  ? (sw ? 'Malipo ya deni' : 'Payment received')
                                  : (sw ? 'Mauzo ya mkopo' : 'Credit charge'),
                              subtitle: [
                                DateFormat('MMM d, y · h:mm a')
                                    .format(entry.createdAt),
                                if (entry.note.trim().isNotEmpty)
                                  entry.note.trim(),
                              ].join(' · '),
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    '${entry.isPayment ? '−' : '+'}${formatMoney(entry.amount, currency)}',
                                    style: SqText.rowAmount.copyWith(
                                      color: entry.isPayment
                                          ? SqColors.positiveFg
                                          : SqColors.negativeFg,
                                    ),
                                  ),
                                  if (canManagePayments && entry.isPayment) ...[
                                    const SizedBox(width: 8),
                                    SqCircleButton(
                                      size: 28,
                                      iconSize: 14,
                                      icon: SqIcons.delete,
                                      iconColor: SqColors.negativeFg,
                                      onTap: () async {
                                        final ok = await showDialog<bool>(
                                          context: context,
                                          builder: (dCtx) => AlertDialog(
                                            title: Text(
                                              sw
                                                  ? 'Futa rekodi ya malipo?'
                                                  : 'Reverse payment entry?',
                                            ),
                                            content: Text(
                                              sw
                                                  ? 'Kiasi cha ${formatMoney(entry.amount, currency)} kitarudishwa kwenye deni la mteja.'
                                                  : '${formatMoney(entry.amount, currency)} will be added back to the customer balance.',
                                            ),
                                            actions: [
                                              TextButton(
                                                onPressed: () =>
                                                    Navigator.of(dCtx)
                                                        .pop(false),
                                                child: Text(
                                                    sw ? 'Ghairi' : 'Cancel'),
                                              ),
                                              TextButton(
                                                onPressed: () =>
                                                    Navigator.of(dCtx)
                                                        .pop(true),
                                                child: Text(
                                                  sw ? 'Futa' : 'Reverse',
                                                  style: TextStyle(
                                                    color: SqColors.negativeFg,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        );
                                        if (ok == true && context.mounted) {
                                          await store
                                              .deleteDebitEntry(entry.id);
                                          if (context.mounted) {
                                            showSqToast(
                                              context,
                                              sw
                                                  ? 'Malipo yamefutwa'
                                                  : 'Payment reversed',
                                            );
                                          }
                                        }
                                      },
                                    ),
                                  ],
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ],

                // 2x2 KPI Grid
                const SizedBox(height: 12),
                Container(
                  color: SqColors.canvas,
                  child: Column(
                    children: [
                      IntrinsicHeight(
                        child: Row(
                          children: [
                            Expanded(
                              child: _CustomerKpi(
                                label: sw ? 'JUMLA ALIYONUNUA' : 'TOTAL SPENT',
                                value: formatMoney(totalSpent, currency),
                              ),
                            ),
                            VerticalDivider(
                                width: 1,
                                thickness: 1,
                                color: SqColors.divider),
                            Expanded(
                              child: _CustomerKpi(
                                label: sw ? 'ODA' : 'ORDERS',
                                value: '${orders.length}',
                              ),
                            ),
                          ],
                        ),
                      ),
                      Divider(
                          height: 1, thickness: 1, color: SqColors.divider),
                      IntrinsicHeight(
                        child: Row(
                          children: [
                            Expanded(
                              child: _CustomerKpi(
                                label: sw ? 'WASTANI WA ODA' : 'AVG ORDER',
                                value: formatMoney(avgOrder, currency),
                              ),
                            ),
                            VerticalDivider(
                                width: 1,
                                thickness: 1,
                                color: SqColors.divider),
                            Expanded(
                              child: _CustomerKpi(
                                label: sw ? 'ZIARA YA MWISHO' : 'LAST VISIT',
                                value: lastVisit == null
                                    ? '—'
                                    : DateFormat('MMM d, y').format(lastVisit),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                // Details
                if (c.address.trim().isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Container(
                    color: SqColors.canvas,
                    child: SqRow(
                      leading: Icon(Icons.location_on_outlined,
                          size: 20, color: SqColors.ink),
                      title: sw ? 'Anwani' : 'Address',
                      subtitle: c.address.trim(),
                      showDivider: false,
                    ),
                  ),
                ],

                // Recent Orders
                SqSectionHeader(
                  title: sw
                      ? 'HISTORIA YA ODA (${orders.length})'
                      : 'PURCHASE HISTORY (${orders.length})',
                  subtleBackground: true,
                ),
                Container(
                  color: SqColors.canvas,
                  child: orders.isEmpty
                      ? Padding(
                          padding: const EdgeInsets.all(24),
                          child: Center(
                            child: Text(
                              sw ? 'Hakuna oda bado' : 'No orders yet',
                              style: SqText.rowSubtitle,
                            ),
                          ),
                        )
                      : Column(
                          children: [
                            for (final order in orders.take(25))
                              SqRow(
                                minHeight: 58,
                                title: order.id,
                                subtitle:
                                    '${order.paymentMethod} · ${order.dateTime}',
                                trailingText:
                                    formatMoney(order.total, currency),
                                showChevron: true,
                                onTap: () => Navigator.of(context).push(
                                  MaterialPageRoute<void>(
                                    builder: (_) =>
                                        SquareTransactionDetailScreen(
                                      order: order,
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CustomerKpi extends StatelessWidget {
  const _CustomerKpi({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: SqText.sectionLabel),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(value, style: SqText.kpiValue.copyWith(fontSize: 17)),
          ),
        ],
      ),
    );
  }
}
