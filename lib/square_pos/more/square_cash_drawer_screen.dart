import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:printing/printing.dart';
import 'package:provider/provider.dart';

import '../../service/pos_local_store.dart';
import '../../service/register_shift_model.dart';
import '../../service/report_pdf/report_pdf_layout.dart';
import '../../service/thermal_printer_service.dart';
import '../../ui/reports/pos_report_data.dart';
import '../../utils/currency_formatter.dart';
import '../core/square_core.dart';

/// 100% Square POS Mobile Cash Drawer & Register Shifts screen with:
/// - Interactive Bill & Coin Denomination Counter when closing shifts
/// - 1-tap Pay In / Pay Out drawer adjustments
/// - Monochrome Shift Z-Report PDF Print & Share (current or closed shifts)
class SquareCashDrawerScreen extends StatelessWidget {
  const SquareCashDrawerScreen({super.key});

  static const List<int> _defaultDenominations = <int>[
    50000,
    10000,
    5000,
    2000,
    1000,
    500,
    200,
    100,
    50,
  ];

  Future<void> _startShift(BuildContext context, PosLocalStore store) async {
    final sw = store.languageCode == 'sw';
    final currency = store.profile.currency;
    final floatCtrl = TextEditingController(text: '0');
    final registerCtrl = TextEditingController(
      text: store.storePreferences.defaultRegisterName,
    );

    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: SqColors.surface,
      builder: (ctx) => SqSheetScope(
        disposables: [floatCtrl, registerCtrl],
        builder: (ctx) => Padding(
          padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SqModalHeader(
                  title: sw ? 'Anza zamu' : 'Start shift',
                  actionLabel: sw ? 'Anza' : 'Start',
                  onAction: () => Navigator.of(ctx).pop(true),
                ),
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      TextField(
                        controller: registerCtrl,
                        decoration: InputDecoration(
                          labelText: sw ? 'Rejista' : 'Register name',
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: floatCtrl,
                        autofocus: true,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        style: SqText.rowAmount,
                        decoration: InputDecoration(
                          labelText:
                              sw ? 'Fedha ya kuanzia' : 'Starting cash',
                          prefixText: '$currency ',
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    final reg = registerCtrl.text.trim().isEmpty
        ? 'Register 1'
        : registerCtrl.text.trim();
    final opening =
        double.tryParse(floatCtrl.text.trim().replaceAll(',', '')) ?? 0;

    if (ok == true && context.mounted) {
      final user = store.currentUser?.name.isNotEmpty == true
          ? store.currentUser!.name
          : (store.profile.ownerName.isNotEmpty
              ? store.profile.ownerName
              : 'Cashier');
      await store.startShift(
        register: reg,
        openedBy: user,
        openingFloat: opening,
      );
      if (context.mounted) {
        showSqToast(context, sw ? 'Zamu imeanza' : 'Shift started');
      }
    }
  }

  /// Opens the Pay In or Pay Out modal sheet and records a drawer cash movement.
  static Future<void> recordMovement(
    BuildContext context,
    PosLocalStore store,
    CashMovementType type,
  ) async {
    final sw = store.languageCode == 'sw';
    final currency = store.profile.currency;
    final amtCtrl = TextEditingController();
    final reasonCtrl = TextEditingController();

    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: SqColors.surface,
      builder: (ctx) => SqSheetScope(
        disposables: [amtCtrl, reasonCtrl],
        builder: (ctx) => Padding(
          padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SqModalHeader(
                  title: type.localized(sw),
                  actionLabel: sw ? 'Hifadhi' : 'Save',
                  onAction: () => Navigator.of(ctx).pop(true),
                ),
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      TextField(
                        controller: amtCtrl,
                        autofocus: true,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        style: SqText.rowAmount,
                        decoration: InputDecoration(
                          labelText: sw ? 'Kiasi' : 'Amount',
                          prefixText: '$currency ',
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: reasonCtrl,
                        decoration: InputDecoration(
                          labelText: sw ? 'Sababu' : 'Description / Reason',
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    final amount =
        double.tryParse(amtCtrl.text.trim().replaceAll(',', '')) ?? 0;
    final reason = reasonCtrl.text.trim();

    if (ok == true && amount > 0 && context.mounted) {
      final user = store.currentUser?.name ?? store.profile.ownerName;
      await store.addCashMovement(
        type: type,
        amount: amount,
        reason: reason,
        recordedBy: user,
      );
      if (context.mounted) {
        showSqToast(context, sw ? 'Imerekodiwa' : 'Cash movement recorded');
      }
    }
  }

  static Future<void> printOrShareShiftZReport(
    BuildContext context,
    PosLocalStore store,
    RegisterShift shift,
  ) async {
    final sw = store.languageCode == 'sw';
    final currency = store.profile.currency;
    final summary = store.cashUpFor(shift);
    final fmt = DateFormat('yyyy-MM-dd HH:mm');
    final varianceLabel = summary.isBalanced
        ? (sw ? 'Sawa (0)' : 'Balanced (0)')
        : '${summary.variance > 0 ? '+' : '−'}${formatMoney(summary.variance.abs(), currency)} (${summary.variance > 0 ? (sw ? 'Ziada' : 'Over') : (sw ? 'Upungufu' : 'Short')})';

    final details = <MapEntry<String, String>>[
      MapEntry(sw ? 'Rejista' : 'Register', shift.register),
      MapEntry(sw ? 'Aliyefungua' : 'Opened by', shift.openedBy),
      MapEntry(sw ? 'Muda wa kuanza' : 'Opened at', fmt.format(shift.openedAt)),
      MapEntry(
        sw ? 'Hali' : 'Status',
        shift.isOpen
            ? (sw ? 'Zamu iko wazi' : 'Shift open')
            : '${sw ? 'Imefungwa' : 'Closed'} (${fmt.format(shift.closedAt!)})',
      ),
      if (!shift.isOpen && shift.closedBy.trim().isNotEmpty)
        MapEntry(sw ? 'Aliyefunga' : 'Closed by', shift.closedBy),
    ];

    final cashSummary = <MapEntry<String, String>>[
      MapEntry(
        sw ? 'Fedha ya kuanzia' : 'Starting cash',
        formatMoney(summary.openingFloat, currency),
      ),
      MapEntry(
        sw ? 'Mauzo taslimu' : 'Cash sales',
        formatMoney(summary.cashSales, currency),
      ),
      MapEntry(
        sw ? 'Pesa iliyoingia' : 'Paid in',
        formatMoney(summary.cashIn, currency),
      ),
      MapEntry(
        sw ? 'Pesa iliyotoka' : 'Paid out',
        '−${formatMoney(summary.cashOut, currency)}',
      ),
      MapEntry(
        sw ? 'Inayotarajiwa kwenye droo' : 'Expected in drawer',
        formatMoney(summary.expected, currency),
      ),
      if (!shift.isOpen) ...[
        MapEntry(
          sw ? 'Fedha iliyohesabiwa' : 'Actual counted cash',
          formatMoney(summary.counted, currency),
        ),
        MapEntry(sw ? 'Tofauti (Over / Short)' : 'Variance', varianceLabel),
      ],
    ];

    final movementTable = ReportTable(
      [
        ReportColumn(sw ? 'Muda' : 'Time'),
        ReportColumn(sw ? 'Aina' : 'Type'),
        ReportColumn(sw ? 'Sababu' : 'Reason'),
        ReportColumn(sw ? 'Kiasi' : 'Amount', money: true),
      ],
      [
        for (final m in shift.movements)
          [
            DateFormat('HH:mm').format(m.at),
            m.type.localized(sw),
            m.reason.trim().isEmpty ? '—' : m.reason.trim(),
            m.signedAmount,
          ],
      ],
      note: shift.notes.trim().isNotEmpty ? shift.notes.trim() : null,
    );

    final action = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: SqColors.surface,
      builder: (ctx) => SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SqModalHeader(
              title: sw ? 'Ripoti ya Zamu (Z-Report)' : 'Shift Z-Report',
              subtitle: '${shift.register} · ${fmt.format(shift.openedAt)}',
            ),
            SqRow(
              leading: Icon(SqIcons.print, size: 21, color: SqColors.ink),
              title: sw ? 'Chapisha PDF ya Zamu' : 'Print Shift Z-Report PDF',
              showChevron: true,
              onTap: () => Navigator.of(ctx).pop('print'),
            ),
            SqRow(
              leading: Icon(SqIcons.share, size: 21, color: SqColors.ink),
              title: sw ? 'Shiriki PDF ya Zamu' : 'Share Shift Z-Report PDF',
              showChevron: true,
              showDivider: false,
              onTap: () => Navigator.of(ctx).pop('share'),
            ),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
    if (action == null || !context.mounted) return;

    try {
      final pdfCtx = ReportPdfContext.fromStore(
        store,
        period: '${fmt.format(shift.openedAt)} – ${fmt.format(shift.endsAt)}',
      );
      final bytes = await ReportPdfLayout.tableDocument(
        title: sw ? 'Ripoti ya Droo ya Fedha' : 'Cash Drawer Z-Report',
        subtitle: shift.register,
        table: movementTable,
        context: pdfCtx,
        details: details,
        summary: cashSummary,
      );
      final name =
          'cash_drawer_z_report_${DateFormat('yyyyMMdd_HHmm').format(shift.openedAt)}.pdf';
      if (action == 'print') {
        await Printing.layoutPdf(name: name, onLayout: (_) async => bytes);
      } else {
        await Printing.sharePdf(bytes: bytes, filename: name);
      }
    } catch (e) {
      if (context.mounted) {
        showSqToast(
          context,
          '${sw ? 'Imeshindikana kutengeneza PDF' : 'Z-Report failed'}: $e',
          isError: true,
        );
      }
    }
  }

  Future<void> _endShift(
    BuildContext context,
    PosLocalStore store,
    RegisterShift shift,
  ) async {
    final sw = store.languageCode == 'sw';
    final currency = store.profile.currency;
    final summary = store.cashUpFor(shift);
    final countedCtrl = TextEditingController(
      text: summary.expected.toStringAsFixed(0),
    );
    final notesCtrl = TextEditingController();
    bool useDenomCounter = false;
    final counts = <int, int>{
      for (final d in _defaultDenominations) d: 0,
    };

    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: SqColors.surface,
      builder: (ctx) => SqSheetScope(
        disposables: [countedCtrl, notesCtrl],
        builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) {
          final countedVal = double.tryParse(
                countedCtrl.text.trim().replaceAll(',', ''),
              ) ??
              0;
          final liveDiff = countedVal - summary.expected;
          final diffColor = liveDiff.abs() < 0.5
              ? SqColors.positiveFg
              : SqColors.negativeFg;
          final denomTotal = counts.entries.fold<double>(
            0,
            (s, e) => s + (e.key * e.value),
          );

          void syncFromDenoms() {
            final total = counts.entries.fold<int>(
              0,
              (s, e) => s + (e.key * e.value),
            );
            countedCtrl.text = '$total';
          }

          return Padding(
            padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
            child: SafeArea(
              top: false,
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.sizeOf(ctx).height * 0.86,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SqModalHeader(
                      title: sw ? 'Funga zamu' : 'End shift',
                      actionLabel: sw ? 'Funga' : 'End shift',
                      onAction: () => Navigator.of(ctx).pop(true),
                    ),
                    Flexible(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: SqColors.surfaceSubtle,
                                borderRadius:
                                    BorderRadius.circular(SqRadius.md),
                                border: Border.all(color: SqColors.border),
                              ),
                              child: Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        sw ? 'INAYOTARAJIWA' : 'EXPECTED',
                                        style: SqText.sectionLabel,
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        formatMoney(summary.expected, currency),
                                        style: SqText.rowAmount,
                                      ),
                                    ],
                                  ),
                                  Column(
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    children: [
                                      Text(
                                        sw ? 'TOFAUTI' : 'OVER / SHORT',
                                        style: SqText.sectionLabel,
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        liveDiff.abs() < 0.5
                                            ? (sw ? 'Sawa' : 'Balanced')
                                            : '${liveDiff >= 0 ? '+' : '−'}${formatMoney(liveDiff.abs(), currency)}',
                                        style: SqText.rowAmount
                                            .copyWith(color: diffColor),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 12),
                            TextField(
                              controller: countedCtrl,
                              autofocus: !useDenomCounter,
                              onChanged: (_) => setSheet(() {}),
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                      decimal: true),
                              style: SqText.rowAmount,
                              decoration: InputDecoration(
                                labelText: sw
                                    ? 'Fedha iliyohesabiwa'
                                    : 'Actual cash counted',
                                prefixText: '$currency ',
                              ),
                            ),
                            const SizedBox(height: 8),
                            SwitchListTile.adaptive(
                              contentPadding: EdgeInsets.zero,
                              title: Text(
                                sw
                                    ? 'Hesabu noti na sarafu'
                                    : 'Count by bills & coins',
                                style: SqText.rowTitle,
                              ),
                              subtitle: useDenomCounter
                                  ? Text(
                                      '${sw ? 'Jumla ya noti' : 'Denomination total'}: ${formatMoney(denomTotal, currency)}',
                                      style: SqText.caption,
                                    )
                                  : null,
                              value: useDenomCounter,
                              onChanged: (v) {
                                setSheet(() {
                                  useDenomCounter = v;
                                  if (v && denomTotal == 0) {
                                    countedCtrl.text = '0';
                                  }
                                });
                              },
                            ),
                            if (useDenomCounter) ...[
                              Divider(height: 1, color: SqColors.hairline),
                              for (final d in _defaultDenominations)
                                Padding(
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 6),
                                  child: Row(
                                    children: [
                                      SizedBox(
                                        width: 110,
                                        child: Text(
                                          formatMoney(d.toDouble(), currency),
                                          style: SqText.rowAmount
                                              .copyWith(fontSize: 13.5),
                                        ),
                                      ),
                                      SqCircleButton(
                                        size: 30,
                                        iconSize: 16,
                                        icon: SqIcons.remove,
                                        onTap: (counts[d] ?? 0) > 0
                                            ? () {
                                                HapticFeedback.selectionClick();
                                                setSheet(() {
                                                  counts[d] =
                                                      (counts[d] ?? 0) - 1;
                                                  syncFromDenoms();
                                                });
                                              }
                                            : null,
                                      ),
                                      SizedBox(
                                        width: 42,
                                        child: Text(
                                          '${counts[d] ?? 0}',
                                          textAlign: TextAlign.center,
                                          style: SqText.rowAmount,
                                        ),
                                      ),
                                      SqCircleButton(
                                        size: 30,
                                        iconSize: 16,
                                        icon: SqIcons.add,
                                        onTap: () {
                                          HapticFeedback.selectionClick();
                                          setSheet(() {
                                            counts[d] = (counts[d] ?? 0) + 1;
                                            syncFromDenoms();
                                          });
                                        },
                                      ),
                                      const Spacer(),
                                      Text(
                                        formatMoney(
                                          (d * (counts[d] ?? 0)).toDouble(),
                                          currency,
                                        ),
                                        style: SqText.rowSubtitle,
                                      ),
                                    ],
                                  ),
                                ),
                              Divider(height: 12, color: SqColors.hairline),
                            ],
                            const SizedBox(height: 8),
                            TextField(
                              controller: notesCtrl,
                              decoration: InputDecoration(
                                labelText:
                                    sw ? 'Maelezo' : 'Notes (optional)',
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
    final counted =
        double.tryParse(countedCtrl.text.trim().replaceAll(',', '')) ?? 0;
    final notes = notesCtrl.text.trim();

    if (ok == true && shift.id != null && context.mounted) {
      final user = store.currentUser?.name ?? store.profile.ownerName;
      await store.closeShift(
        shift.id!,
        countedCash: counted,
        closedBy: user,
        notes: notes,
      );
      if (context.mounted) {
        showSqToast(context, sw ? 'Zamu imefungwa' : 'Shift closed');
      }
    }
  }

  Future<void> _kickDrawer(BuildContext context, PosLocalStore store) async {
    final sw = store.languageCode == 'sw';
    final address = store.storePreferences.thermalPrinterAddress.trim();
    if (address.isEmpty) {
      showSqToast(
        context,
        sw ? 'Unganisha printa ya Bluetooth kwanza' : 'Connect a thermal printer first',
        isError: true,
      );
      return;
    }
    try {
      await ThermalPrinterService.instance.openCashDrawer(address: address);
      if (context.mounted) {
        showSqToast(context, sw ? 'Droo imefunguliwa' : 'Cash drawer opened');
      }
    } catch (e) {
      if (context.mounted) showSqToast(context, e.toString(), isError: true);
    }
  }

  Future<void> _confirmDeleteMovement(
    BuildContext context,
    PosLocalStore store,
    CashMovement movement,
  ) async {
    if (movement.id == null) return;
    final sw = store.languageCode == 'sw';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dCtx) => AlertDialog(
        title: Text(sw ? 'Futa mwendo huu?' : 'Delete movement?'),
        content: Text(
          sw
              ? 'Ondoa "${movement.type.localized(sw)}" (${formatMoney(movement.amount, store.profile.currency)}) kwenye zamu hii?'
              : 'Remove "${movement.type.localized(sw)}" (${formatMoney(movement.amount, store.profile.currency)}) from this shift?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dCtx).pop(false),
            child: Text(sw ? 'Ghairi' : 'Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dCtx).pop(true),
            child: Text(
              sw ? 'Futa' : 'Delete',
              style: TextStyle(color: SqColors.negativeFg),
            ),
          ),
        ],
      ),
    );
    if (confirmed == true && context.mounted) {
      await store.deleteCashMovement(movement.id!);
      if (context.mounted) {
        showSqToast(context, sw ? 'Mwendo umefutwa' : 'Movement removed');
      }
    }
  }

  Future<void> _showClosedShiftDetail(
    BuildContext context,
    PosLocalStore store,
    RegisterShift shift,
  ) async {
    final sw = store.languageCode == 'sw';
    final currency = store.profile.currency;
    final summary = store.cashUpFor(shift);
    final fmt = DateFormat('MMM d, y · h:mm a');
    final canReopen = shift.id != null && store.openShift == null;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: SqColors.surface,
      builder: (sheetCtx) => ConstrainedBox(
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
                title: shift.register,
                subtitle: '${fmt.format(shift.openedAt)} · ${shift.openedBy}',
              ),
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  padding: const EdgeInsets.only(bottom: 20),
                  children: [
                    SqRow(
                      minHeight: 48,
                      title: sw ? 'Fedha ya kuanzia' : 'Starting cash',
                      trailingText: formatMoney(summary.openingFloat, currency),
                    ),
                    SqRow(
                      minHeight: 48,
                      title: sw ? 'Mauzo taslimu' : 'Cash sales',
                      trailingText: formatMoney(summary.cashSales, currency),
                    ),
                    SqRow(
                      minHeight: 48,
                      title: sw ? 'Inayotarajiwa' : 'Expected',
                      trailingText: formatMoney(summary.expected, currency),
                    ),
                    SqRow(
                      minHeight: 48,
                      title: sw ? 'Iliyohesabiwa' : 'Actual counted',
                      trailingText: formatMoney(summary.counted, currency),
                    ),
                    SqRow(
                      minHeight: 48,
                      title: sw ? 'Tofauti (Over / Short)' : 'Variance',
                      trailing: SqStatusPill(
                        label: summary.isBalanced
                            ? (sw ? 'Sawa' : 'Balanced')
                            : '${summary.variance > 0 ? '+' : '−'}${formatMoney(summary.variance.abs(), currency)}',
                        tone: summary.isBalanced
                            ? SqTone.positive
                            : SqTone.negative,
                      ),
                    ),
                    if (shift.notes.trim().isNotEmpty)
                      SqRow(
                        minHeight: 48,
                        title: sw ? 'Maelezo' : 'Notes',
                        subtitle: shift.notes.trim(),
                      ),
                    if (shift.movements.isNotEmpty) ...[
                      SqSectionHeader(
                        title: sw
                            ? 'MIENENDO YA FEDHA (${shift.movements.length})'
                            : 'CASH MOVEMENTS (${shift.movements.length})',
                        subtleBackground: true,
                      ),
                      for (final m in shift.movements)
                        SqRow(
                          minHeight: 54,
                          title: m.type.localized(sw),
                          subtitle: [
                            DateFormat('h:mm a').format(m.at),
                            if (m.reason.trim().isNotEmpty) m.reason.trim(),
                          ].join(' · '),
                          trailing: Text(
                            '${m.type.isOutflow ? '−' : '+'}${formatMoney(m.amount, currency)}',
                            style: SqText.rowAmount.copyWith(
                              color: m.type.isOutflow
                                  ? SqColors.negativeFg
                                  : SqColors.positiveFg,
                            ),
                          ),
                        ),
                    ],
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          SqPrimaryPillButton(
                            label: sw
                                ? 'Chapisha / Shiriki Z-Report PDF'
                                : 'Print / Share Z-Report PDF',
                            onPressed: () {
                              Navigator.of(sheetCtx).pop();
                              printOrShareShiftZReport(context, store, shift);
                            },
                          ),
                          if (canReopen) ...[
                            const SizedBox(height: 10),
                            SqSecondaryPillButton(
                              label: sw ? 'Fungua tena zamu hii' : 'Reopen shift',
                              onPressed: () async {
                                Navigator.of(sheetCtx).pop();
                                await store.reopenShift(shift.id!);
                                if (context.mounted) {
                                  showSqToast(
                                    context,
                                    sw ? 'Zamu imefunguliwa tena' : 'Shift reopened',
                                  );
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
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    SqThemeScope.watch(context);
    final store = context.watch<PosLocalStore>();
    final sw = store.languageCode == 'sw';
    final currency = store.profile.currency;
    final open = store.openShift;
    final summary = open != null ? store.cashUpFor(open) : null;
    final closedShifts = store.registerShifts.where((s) => !s.isOpen).toList();
    final hasPrinter =
        store.storePreferences.thermalPrinterAddress.trim().isNotEmpty;

    return Scaffold(
      backgroundColor: SqColors.canvas,
      body: Column(
        children: [
          SqTopBar(
            title: sw ? 'Droo ya fedha' : 'Cash Drawer',
            showBack: true,
            actions: [
              if (hasPrinter)
                SqCircleButton(
                  icon: Icons.point_of_sale_rounded,
                  tooltip: sw ? 'Fungua droo (No Sale)' : 'Open drawer (No Sale)',
                  onTap: () => _kickDrawer(context, store),
                ),
              if (open != null) ...[
                if (hasPrinter) const SizedBox(width: 8),
                SqCircleButton(
                  icon: SqIcons.print,
                  tooltip: sw ? 'Ripoti ya Zamu PDF' : 'Shift Z-Report PDF',
                  onTap: () => printOrShareShiftZReport(context, store, open),
                ),
              ],
            ],
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.only(bottom: 32),
              children: [
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: open == null
                      ? Container(
                          padding: const EdgeInsets.all(18),
                          decoration: BoxDecoration(
                            color: SqColors.surfaceSubtle,
                            borderRadius: BorderRadius.circular(SqRadius.md),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Text(
                                sw
                                    ? 'Hakuna zamu iliyo wazi'
                                    : 'No open drawer shift',
                                style: SqText.modalTitle,
                              ),
                              const SizedBox(height: 6),
                              Text(
                                sw
                                    ? 'Anza zamu ili kufuatilia fedha inayoingia na kutoka kwenye droo.'
                                    : 'Start a drawer shift to track starting float, cash sales, and paid-outs.',
                                style: SqText.rowSubtitle,
                              ),
                              const SizedBox(height: 16),
                              SqPrimaryPillButton(
                                label: sw ? 'Anza zamu' : 'Start shift',
                                onPressed: () => _startShift(context, store),
                              ),
                            ],
                          ),
                        )
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              children: [
                                Container(
                                  width: 8,
                                  height: 8,
                                  decoration: BoxDecoration(
                                    color: SqColors.positiveFg,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    '${open.register} · ${sw ? 'Wazi' : 'Open'}',
                                    style: SqText.modalTitle,
                                  ),
                                ),
                                Text(
                                  DateFormat('h:mm a').format(open.openedAt),
                                  style: SqText.rowSubtitle,
                                ),
                              ],
                            ),
                            const SizedBox(height: 14),
                            Container(
                              decoration: BoxDecoration(
                                border: Border.all(color: SqColors.border),
                                borderRadius:
                                    BorderRadius.circular(SqRadius.md),
                              ),
                              child: Column(
                                children: [
                                  IntrinsicHeight(
                                    child: Row(
                                      children: [
                                        Expanded(
                                          child: _DrawerStat(
                                            label: sw
                                                ? 'FEDHA YA KUANZIA'
                                                : 'STARTING CASH',
                                            value: formatMoney(
                                                open.openingFloat, currency),
                                          ),
                                        ),
                                        VerticalDivider(
                                            width: 1,
                                            thickness: 1,
                                            color: SqColors.divider),
                                        Expanded(
                                          child: _DrawerStat(
                                            label: sw
                                                ? 'MAUZO TASLIMU'
                                                : 'CASH SALES',
                                            value: formatMoney(
                                                summary!.cashSales, currency),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Divider(
                                      height: 1,
                                      thickness: 1,
                                      color: SqColors.divider),
                                  IntrinsicHeight(
                                    child: Row(
                                      children: [
                                        Expanded(
                                          child: _DrawerStat(
                                            label: sw
                                                ? 'KUINGIA / KUTOKA'
                                                : 'PAID IN / OUT',
                                            value: formatMoney(
                                                summary.cashIn -
                                                    summary.cashOut,
                                                currency),
                                          ),
                                        ),
                                        VerticalDivider(
                                            width: 1,
                                            thickness: 1,
                                            color: SqColors.divider),
                                        Expanded(
                                          child: _DrawerStat(
                                            label: sw
                                                ? 'INAYOTARAJIWA'
                                                : 'EXPECTED',
                                            value: formatMoney(
                                                summary.expected, currency),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 14),
                            Row(
                              children: [
                                Expanded(
                                  child: SqSecondaryPillButton(
                                    height: 44,
                                    label: sw ? 'Kuingia' : 'Pay in',
                                    onPressed: () => recordMovement(
                                      context,
                                      store,
                                      CashMovementType.cashIn,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: SqSecondaryPillButton(
                                    height: 44,
                                    label: sw ? 'Kutoka' : 'Pay out',
                                    onPressed: () => recordMovement(
                                      context,
                                      store,
                                      CashMovementType.payout,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: SqSecondaryPillButton(
                                    height: 44,
                                    label: sw ? 'Benki' : 'Drop',
                                    onPressed: () => recordMovement(
                                      context,
                                      store,
                                      CashMovementType.drop,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            SqPrimaryPillButton(
                              label: sw ? 'Funga zamu' : 'End shift',
                              onPressed: () => _endShift(context, store, open),
                            ),
                          ],
                        ),
                ),
                if (open != null && open.movements.isNotEmpty) ...[
                  SqSectionHeader(
                    title: sw
                        ? 'MIENENDO YA ZAMU HII (${open.movements.length})'
                        : 'CURRENT SHIFT MOVEMENTS (${open.movements.length})',
                    subtleBackground: true,
                  ),
                  for (final m in open.movements)
                    SqRow(
                      minHeight: 58,
                      title: m.type.localized(sw),
                      subtitle: [
                        DateFormat('h:mm a').format(m.at),
                        if (m.reason.trim().isNotEmpty) m.reason.trim(),
                        if (m.recordedBy.trim().isNotEmpty) m.recordedBy.trim(),
                      ].join(' · '),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            '${m.type.isOutflow ? '−' : '+'}${formatMoney(m.amount, currency)}',
                            style: SqText.rowAmount.copyWith(
                              color: m.type.isOutflow
                                  ? SqColors.negativeFg
                                  : SqColors.positiveFg,
                            ),
                          ),
                          if (m.id != null) ...[
                            const SizedBox(width: 8),
                            SqCircleButton(
                              size: 30,
                              iconSize: 15,
                              icon: SqIcons.delete,
                              iconColor: SqColors.negativeFg,
                              onTap: () =>
                                  _confirmDeleteMovement(context, store, m),
                            ),
                          ],
                        ],
                      ),
                    ),
                ],
                SqSectionHeader(
                  title: sw ? 'HISTORIA YA ZAMU' : 'SHIFT HISTORY',
                  subtleBackground: true,
                ),
                if (closedShifts.isEmpty)
                  Padding(
                    padding: const EdgeInsets.all(24),
                    child: Center(
                      child: Text(
                        sw ? 'Hakuna zamu zilizofungwa' : 'No closed shifts yet',
                        style: SqText.rowSubtitle,
                      ),
                    ),
                  )
                else
                  for (final s in closedShifts.take(20))
                    Builder(
                      builder: (_) {
                        final cs = store.cashUpFor(s);
                        return SqRow(
                          minHeight: 66,
                          title: s.register,
                          subtitle:
                              '${DateFormat('MMM d, h:mm a').format(s.openedAt)} · ${s.openedBy}',
                          trailing: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                formatMoney(s.countedCash, currency),
                                style: SqText.rowAmount,
                              ),
                              const SizedBox(height: 3),
                              SqStatusPill(
                                label: cs.isBalanced
                                    ? (sw ? 'Sawa' : 'Balanced')
                                    : '${cs.variance > 0 ? '+' : '−'}${formatMoney(cs.variance.abs(), currency)}',
                                tone: cs.isBalanced
                                    ? SqTone.positive
                                    : SqTone.negative,
                              ),
                            ],
                          ),
                          showChevron: true,
                          onTap: () => _showClosedShiftDetail(context, store, s),
                        );
                      },
                    ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _DrawerStat extends StatelessWidget {
  const _DrawerStat({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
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
