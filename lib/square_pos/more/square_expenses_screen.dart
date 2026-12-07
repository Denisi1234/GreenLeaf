import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';

import '../../service/expense_model.dart';
import '../../service/pos_local_store.dart';
import '../../ui/reports/pos_report_data.dart';
import '../../ui/widgets/app_image.dart';
import '../../utils/currency_formatter.dart';
import '../core/square_core.dart';
import '../reports/square_report_export.dart';

enum _ExpPeriod { today, week, month, all }

/// 100% Square POS Mobile Expenses screen:
/// - Add & Edit Expense with Date picker, Input Tax, Receipt photo, Approval Status
/// - Period, Category, and Payment Method filters
/// - Export filtered expenses (PDF / CSV / Excel) via SquareReportExporter
class SquareExpensesScreen extends StatefulWidget {
  const SquareExpensesScreen({super.key});

  @override
  State<SquareExpensesScreen> createState() => _SquareExpensesScreenState();
}

class _SquareExpensesScreenState extends State<SquareExpensesScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  String _query = '';
  _ExpPeriod _period = _ExpPeriod.month;
  String? _categoryFilter;
  String? _methodFilter;

  static const _categories = <String>[
    'Supplies',
    'Rent',
    'Utilities',
    'Transport',
    'Salaries',
    'Maintenance',
    'Other',
  ];

  static const _methods = <String>['Cash', 'Mobile Money', 'Card', 'Bank'];

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<String?> _pickReceiptImage(ImageSource source) async {
    final picked = await ImagePicker().pickImage(
      source: source,
      maxWidth: 1200,
      imageQuality: 85,
    );
    if (picked == null) return null;
    try {
      final dir = await getApplicationDocumentsDirectory();
      final folder = Directory(p.join(dir.path, 'expense_receipts'));
      if (!await folder.exists()) await folder.create(recursive: true);
      final dest = p.join(
        folder.path,
        'exp_${DateTime.now().millisecondsSinceEpoch}${p.extension(picked.path)}',
      );
      await File(picked.path).copy(dest);
      return dest;
    } catch (_) {
      return picked.path;
    }
  }

  Future<void> _openExpenseForm([Expense? existing]) async {
    final store = context.read<PosLocalStore>();
    final sw = store.languageCode == 'sw';
    final currency = store.profile.currency;
    final showTaxField =
        store.taxSettings.trackExpenseTax || (existing?.taxAmount ?? 0) > 0;

    final titleCtrl = TextEditingController(text: existing?.title ?? '');
    final amountCtrl = TextEditingController(
      text: existing != null ? existing.amount.toStringAsFixed(0) : '',
    );
    final taxCtrl = TextEditingController(
      text: existing != null && existing.taxAmount > 0
          ? existing.taxAmount.toStringAsFixed(0)
          : '',
    );
    final vendorCtrl = TextEditingController(text: existing?.vendor ?? '');
    final notesCtrl = TextEditingController(text: existing?.notes ?? '');
    String category = existing != null && _categories.contains(existing.category)
        ? existing.category
        : _categories.first;
    String method = existing != null && _methods.contains(existing.paymentMethod)
        ? existing.paymentMethod
        : _methods.first;
    DateTime date = existing?.date ?? DateTime.now();
    ExpenseStatus status = existing?.status ?? ExpenseStatus.approved;
    String? receiptPath = existing?.receiptPath;

    final saved = await showModalBottomSheet<Expense>(
      context: context,
      isScrollControlled: true,
      backgroundColor: SqColors.surface,
      builder: (sheetCtx) => SqSheetScope(
        disposables: [titleCtrl, amountCtrl, taxCtrl, vendorCtrl, notesCtrl],
        builder: (sheetCtx) => StatefulBuilder(
        builder: (sheetCtx, setSheet) {
          final bottomInset = MediaQuery.viewInsetsOf(sheetCtx).bottom;
          return Padding(
            padding: EdgeInsets.only(bottom: bottomInset),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.sizeOf(sheetCtx).height * 0.90,
              ),
              child: SafeArea(
                top: false,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SqModalHeader(
                      title: existing == null
                          ? (sw ? 'Ongeza matumizi' : 'Add expense')
                          : (sw ? 'Hariri matumizi' : 'Edit expense'),
                      actionLabel: sw ? 'Hifadhi' : 'Save',
                      onAction: () {
                        final title = titleCtrl.text.trim();
                        final amt = double.tryParse(
                              amountCtrl.text.trim().replaceAll(',', ''),
                            ) ??
                            0;
                        final taxAmt = double.tryParse(
                              taxCtrl.text.trim().replaceAll(',', ''),
                            ) ??
                            0;
                        if (title.isEmpty || amt <= 0) {
                          showSqToast(
                            sheetCtx,
                            sw
                                ? 'Weka kichwa na kiasi sahihi'
                                : 'Enter title and valid amount',
                            isError: true,
                          );
                          return;
                        }
                        Navigator.of(sheetCtx).pop(
                          Expense(
                            id: existing?.id,
                            title: title,
                            amount: amt,
                            category: category,
                            paymentMethod: method,
                            date: date,
                            vendor: vendorCtrl.text.trim(),
                            taxAmount: taxAmt < 0 ? 0 : taxAmt,
                            receiptPath: receiptPath,
                            status: status,
                            notes: notesCtrl.text.trim().isEmpty
                                ? null
                                : notesCtrl.text.trim(),
                            createdAt: existing?.createdAt,
                          ),
                        );
                      },
                    ),
                    Flexible(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            TextField(
                              controller: titleCtrl,
                              autofocus: existing == null,
                              textInputAction: TextInputAction.next,
                              decoration: InputDecoration(
                                labelText:
                                    sw ? 'Maelezo *' : 'Expense title *',
                                hintText: sw
                                    ? 'Mfano: Umeme, Usafiri'
                                    : 'e.g., Electricity bill',
                              ),
                            ),
                            const SizedBox(height: 12),
                            Row(
                              children: [
                                Expanded(
                                  child: TextField(
                                    controller: amountCtrl,
                                    keyboardType:
                                        const TextInputType.numberWithOptions(
                                      decimal: true,
                                    ),
                                    style:
                                        SqText.rowAmount.copyWith(fontSize: 16),
                                    decoration: InputDecoration(
                                      labelText: sw ? 'Kiasi *' : 'Amount *',
                                      prefixText: '$currency ',
                                    ),
                                  ),
                                ),
                                if (showTaxField) ...[
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: TextField(
                                      controller: taxCtrl,
                                      keyboardType:
                                          const TextInputType.numberWithOptions(
                                        decimal: true,
                                      ),
                                      style: SqText.rowAmount,
                                      decoration: InputDecoration(
                                        labelText: sw
                                            ? 'Kodi (VAT)'
                                            : 'Input tax',
                                        prefixText: '$currency ',
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                            const SizedBox(height: 12),
                            SqRow(
                              minHeight: 50,
                              title: sw ? 'Tarehe' : 'Date',
                              trailingText:
                                  DateFormat('MMM d, yyyy').format(date),
                              showChevron: true,
                              onTap: () async {
                                final picked = await showDatePicker(
                                  context: sheetCtx,
                                  initialDate: date,
                                  firstDate: DateTime(2020),
                                  lastDate: DateTime.now().add(
                                    const Duration(days: 30),
                                  ),
                                );
                                if (picked != null) {
                                  setSheet(() => date = picked);
                                }
                              },
                            ),
                            const SizedBox(height: 14),
                            Text(sw ? 'KUNDI' : 'CATEGORY',
                                style: SqText.sectionLabel),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                for (final c in _categories)
                                  SqFilterChip(
                                    label: c,
                                    selected: category == c,
                                    onTap: () => setSheet(() => category = c),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 14),
                            Text(sw ? 'NJIA YA MALIPO' : 'PAYMENT METHOD',
                                style: SqText.sectionLabel),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                for (final m in _methods)
                                  SqFilterChip(
                                    label: m,
                                    selected: method == m,
                                    onTap: () => setSheet(() => method = m),
                                  ),
                              ],
                            ),
                            if (existing != null &&
                                existing.status != ExpenseStatus.approved) ...[
                              const SizedBox(height: 14),
                              Text(sw ? 'HALI' : 'STATUS',
                                  style: SqText.sectionLabel),
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: [
                                  for (final st in ExpenseStatus.values)
                                    SqFilterChip(
                                      label: st.localized(sw),
                                      selected: status == st,
                                      onTap: () => setSheet(() => status = st),
                                    ),
                                ],
                              ),
                            ],
                            const SizedBox(height: 14),
                            TextField(
                              controller: vendorCtrl,
                              decoration: InputDecoration(
                                labelText: sw
                                    ? 'Muuzaji / Mlipwaji'
                                    : 'Vendor (optional)',
                              ),
                            ),
                            const SizedBox(height: 10),
                            TextField(
                              controller: notesCtrl,
                              decoration: InputDecoration(
                                labelText: sw
                                    ? 'Maelezo zaidi'
                                    : 'Notes (optional)',
                              ),
                            ),
                            const SizedBox(height: 14),
                            Row(
                              children: [
                                Expanded(
                                  child: SqOutlinedActionButton(
                                    height: 42,
                                    label: receiptPath != null
                                        ? (sw
                                            ? 'Badili risiti'
                                            : 'Change receipt photo')
                                        : (sw
                                            ? '+ Ambatanisha risiti'
                                            : '+ Attach receipt'),
                                    onPressed: () async {
                                      final path = await _pickReceiptImage(
                                        ImageSource.gallery,
                                      );
                                      if (path != null) {
                                        setSheet(() => receiptPath = path);
                                      }
                                    },
                                  ),
                                ),
                                if (receiptPath != null) ...[
                                  const SizedBox(width: 8),
                                  SqCircleButton(
                                    icon: SqIcons.delete,
                                    iconColor: SqColors.negativeFg,
                                    onTap: () =>
                                        setSheet(() => receiptPath = null),
                                  ),
                                ],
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
          );
        },
      ),
      ),
    );

    if (saved != null && mounted) {
      if (existing?.id != null) {
        await store.updateExpense(saved);
        if (mounted) {
          showSqToast(
            context,
            sw ? 'Matumizi yamesasishwa' : 'Expense updated',
          );
        }
      } else {
        await store.addExpense(saved);
        if (mounted) {
          showSqToast(
            context,
            sw ? 'Matumizi yamehifadhiwa' : 'Expense recorded',
          );
        }
      }
    }
  }

  Future<void> _openExpenseDetail(
    Expense expense,
    bool sw,
    String? currency,
  ) async {
    final store = context.read<PosLocalStore>();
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
                title: expense.title,
                actionLabel: expense.id != null ? (sw ? 'Hariri' : 'Edit') : null,
                onAction: expense.id != null
                    ? () {
                        Navigator.of(sheetCtx).pop();
                        _openExpenseForm(expense);
                      }
                    : null,
              ),
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              formatMoney(expense.amount, currency),
                              style: SqText.displayAmount.copyWith(fontSize: 30),
                            ),
                          ),
                          SqStatusPill(
                            label: expense.status.localized(sw),
                            tone: expense.status == ExpenseStatus.approved ||
                                    expense.status == ExpenseStatus.reimbursed
                                ? SqTone.positive
                                : SqTone.neutral,
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '${expense.category} · ${expense.paymentMethod} · ${DateFormat('MMM d, yyyy').format(expense.date)}',
                        style: SqText.rowSubtitle,
                      ),
                      if (expense.taxAmount > 0) ...[
                        const SizedBox(height: 6),
                        Text(
                          '${sw ? 'Kodi (Input tax)' : 'Input tax'}: ${formatMoney(expense.taxAmount, currency)}',
                          style: SqText.rowSubtitle,
                        ),
                      ],
                      if (expense.vendor.trim().isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Text(
                          '${sw ? 'Mlipwaji' : 'Vendor'}: ${expense.vendor}',
                          style: SqText.rowTitle.copyWith(fontSize: 14),
                        ),
                      ],
                      if (expense.notes?.trim().isNotEmpty == true) ...[
                        const SizedBox(height: 6),
                        Text(expense.notes!, style: SqText.rowSubtitle),
                      ],
                      if (expense.receiptPath?.trim().isNotEmpty == true) ...[
                        const SizedBox(height: 14),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(SqRadius.md),
                          child: Image(
                            image: appImageProvider(
                              sheetCtx,
                              expense.receiptPath!,
                            ),
                            height: 180,
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                          ),
                        ),
                      ],
                      if (expense.id != null) ...[
                        const SizedBox(height: 22),
                        SqSecondaryPillButton(
                          label: sw ? 'Futa matumizi' : 'Delete expense',
                          destructive: true,
                          onPressed: () async {
                            Navigator.of(sheetCtx).pop();
                            await store.deleteExpense(expense.id!);
                            if (mounted) {
                              showSqToast(
                                context,
                                sw ? 'Matumizi yamefutwa' : 'Expense deleted',
                              );
                            }
                          },
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _exportExpenses(List<Expense> items, bool sw) async {
    final table = ReportTable(
      [
        ReportColumn(sw ? 'Tarehe' : 'Date'),
        ReportColumn(sw ? 'Kichwa' : 'Title'),
        ReportColumn(sw ? 'Kundi' : 'Category'),
        ReportColumn(sw ? 'Malipo' : 'Payment'),
        ReportColumn(sw ? 'Mlipwaji' : 'Vendor'),
        ReportColumn(sw ? 'Hali' : 'Status'),
        ReportColumn(sw ? 'Kodi' : 'Tax', money: true),
        ReportColumn(sw ? 'Kiasi' : 'Amount', money: true),
      ],
      [
        for (final e in items)
          [
            DateFormat('yyyy-MM-dd').format(e.date),
            e.title,
            e.category,
            e.paymentMethod,
            e.vendor,
            e.status.localized(sw),
            e.taxAmount,
            e.amount,
          ],
      ],
    );
    await SquareReportExporter.showTableExportSheet(
      context,
      table: table,
      title: sw ? 'Matumizi ya Biashara' : 'Expenses',
      filterSummary: [
        if (_categoryFilter != null) _categoryFilter!,
        if (_methodFilter != null) _methodFilter!,
      ].join(' · '),
    );
  }

  @override
  Widget build(BuildContext context) {
    SqThemeScope.watch(context);
    final store = context.watch<PosLocalStore>();
    final sw = store.languageCode == 'sw';
    final currency = store.profile.currency;

    final now = DateTime.now();
    final todayStart = DateTime(now.year, now.month, now.day);
    final DateTime? cutoff = switch (_period) {
      _ExpPeriod.today => todayStart,
      _ExpPeriod.week => todayStart.subtract(const Duration(days: 6)),
      _ExpPeriod.month => todayStart.subtract(const Duration(days: 29)),
      _ExpPeriod.all => null,
    };

    final q = _query.trim().toLowerCase();
    final filtered = store.expenses.where((e) {
      if (cutoff != null && e.date.toLocal().isBefore(cutoff)) return false;
      if (_categoryFilter != null && e.category != _categoryFilter) {
        return false;
      }
      if (_methodFilter != null && e.paymentMethod != _methodFilter) {
        return false;
      }
      if (q.isEmpty) return true;
      return e.title.toLowerCase().contains(q) ||
          e.category.toLowerCase().contains(q) ||
          e.vendor.toLowerCase().contains(q);
    }).toList()
      ..sort((a, b) => b.date.compareTo(a.date));

    final total = filtered.fold<double>(0, (s, e) => s + e.amount);

    return Scaffold(
      backgroundColor: SqColors.canvas,
      body: Column(
        children: [
          SqTopBar(
            title: sw ? 'Matumizi' : 'Expenses',
            showBack: true,
            showDivider: false,
            actions: [
              if (filtered.isNotEmpty) ...[
                SqCircleButton(
                  icon: SqIcons.share,
                  tooltip: sw ? 'Hamisha' : 'Export',
                  onTap: () => _exportExpenses(filtered, sw),
                ),
                const SizedBox(width: 8),
              ],
              FilledButton(
                onPressed: () => _openExpenseForm(),
                style: FilledButton.styleFrom(
                  backgroundColor: SqColors.primary,
                  foregroundColor: SqColors.onPrimary,
                  minimumSize: const Size(0, 36),
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  shape: const StadiumBorder(),
                  textStyle: SqText.button.copyWith(fontSize: 13),
                ),
                child: Text(sw ? 'Ongeza' : 'Add expense'),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
            child: SqSearchField(
              controller: _searchCtrl,
              hintText: sw ? 'Tafuta matumizi' : 'Search expenses',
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
                  label: sw ? 'Leo' : 'Today',
                  selected: _period == _ExpPeriod.today,
                  onTap: () => setState(() => _period = _ExpPeriod.today),
                ),
                const SizedBox(width: 8),
                SqFilterChip(
                  label: '7D',
                  selected: _period == _ExpPeriod.week,
                  onTap: () => setState(() => _period = _ExpPeriod.week),
                ),
                const SizedBox(width: 8),
                SqFilterChip(
                  label: '30D',
                  selected: _period == _ExpPeriod.month,
                  onTap: () => setState(() => _period = _ExpPeriod.month),
                ),
                const SizedBox(width: 8),
                SqFilterChip(
                  label: sw ? 'Zote' : 'All',
                  selected: _period == _ExpPeriod.all,
                  onTap: () => setState(() => _period = _ExpPeriod.all),
                ),
                const SizedBox(width: 8),
                PopupMenuButton<String>(
                  position: PopupMenuPosition.under,
                  onSelected: (v) => setState(
                    () => _categoryFilter = v == '__all__' ? null : v,
                  ),
                  itemBuilder: (_) => [
                    CheckedPopupMenuItem(
                      value: '__all__',
                      checked: _categoryFilter == null,
                      child: Text(sw ? 'Makundi yote' : 'All categories'),
                    ),
                    for (final c in _categories)
                      CheckedPopupMenuItem(
                        value: c,
                        checked: _categoryFilter == c,
                        child: Text(c),
                      ),
                  ],
                  child: IgnorePointer(
                    child: SqFilterChip(
                      label: _categoryFilter ?? (sw ? 'Kundi' : 'Category'),
                      trailingIcon: SqIcons.chevronDown,
                      selected: _categoryFilter != null,
                      onTap: () {},
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                PopupMenuButton<String>(
                  position: PopupMenuPosition.under,
                  onSelected: (v) => setState(
                    () => _methodFilter = v == '__all__' ? null : v,
                  ),
                  itemBuilder: (_) => [
                    CheckedPopupMenuItem(
                      value: '__all__',
                      checked: _methodFilter == null,
                      child: Text(sw ? 'Malipo yote' : 'All methods'),
                    ),
                    for (final m in _methods)
                      CheckedPopupMenuItem(
                        value: m,
                        checked: _methodFilter == m,
                        child: Text(m),
                      ),
                  ],
                  child: IgnorePointer(
                    child: SqFilterChip(
                      label: _methodFilter ?? (sw ? 'Malipo' : 'Payment'),
                      trailingIcon: SqIcons.chevronDown,
                      selected: _methodFilter != null,
                      onTap: () {},
                    ),
                  ),
                ),
              ],
            ),
          ),
          Divider(height: 1, thickness: 1, color: SqColors.divider),
          IntrinsicHeight(
            child: Row(
              children: [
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
                        Text(sw ? 'JUMLA YA MATUMIZI' : 'TOTAL EXPENSES',
                            style: SqText.sectionLabel),
                        const SizedBox(height: 4),
                        Text(
                          formatMoney(total, currency),
                          style: SqText.kpiValue,
                        ),
                      ],
                    ),
                  ),
                ),
                VerticalDivider(
                  width: 1,
                  thickness: 1,
                  color: SqColors.divider,
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(sw ? 'REKODI' : 'ENTRIES',
                            style: SqText.sectionLabel),
                        const SizedBox(height: 4),
                        Text('${filtered.length}', style: SqText.kpiValue),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          Divider(height: 1, thickness: 1, color: SqColors.divider),
          Expanded(
            child: filtered.isEmpty
                ? Center(
                    child: Text(
                      sw ? 'Hakuna matumizi' : 'No expenses recorded',
                      style: SqText.rowSubtitle.copyWith(fontSize: 15),
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.only(bottom: 24),
                    itemCount: filtered.length,
                    itemBuilder: (context, index) {
                      final e = filtered[index];
                      return SqRow(
                        minHeight: 64,
                        title: e.title,
                        subtitle:
                            '${e.category} · ${e.paymentMethod} · ${DateFormat('MMM d').format(e.date)}',
                        trailing: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              formatMoney(e.amount, currency),
                              style: SqText.rowAmount,
                            ),
                            if (e.status != ExpenseStatus.approved) ...[
                              const SizedBox(height: 2),
                              SqStatusPill(label: e.status.localized(sw)),
                            ],
                          ],
                        ),
                        showChevron: true,
                        onTap: () => _openExpenseDetail(e, sw, currency),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
