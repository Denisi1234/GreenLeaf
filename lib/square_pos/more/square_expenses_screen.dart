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
    final saved = await Navigator.of(context).push<Expense>(
      MaterialPageRoute<Expense>(
        builder: (_) => SquareExpenseFormScreen(
          existing: existing,
          categories: _categories,
          methods: _methods,
          onPickReceipt: _pickReceiptImage,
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

class ExpenseExtraDetails {
  const ExpenseExtraDetails({
    required this.date,
    required this.vendor,
    required this.taxAmount,
    required this.notes,
    required this.receiptPath,
    required this.status,
  });

  final DateTime date;
  final String vendor;
  final String taxAmount;
  final String notes;
  final String? receiptPath;
  final ExpenseStatus status;
}

/// Clean, minimal Add / Edit Expense screen:
/// Keeps Title, Amount, Category, and Payment Method upfront so recording an
/// everyday shop expense takes 3 seconds. Date, Vendor, Input tax, Notes,
/// Receipt photo, and Status live on `SquareExpenseMoreScreen`.
class SquareExpenseFormScreen extends StatefulWidget {
  const SquareExpenseFormScreen({
    super.key,
    this.existing,
    required this.categories,
    required this.methods,
    required this.onPickReceipt,
  });

  final Expense? existing;
  final List<String> categories;
  final List<String> methods;
  final Future<String?> Function(ImageSource source) onPickReceipt;

  @override
  State<SquareExpenseFormScreen> createState() =>
      _SquareExpenseFormScreenState();
}

class _SquareExpenseFormScreenState extends State<SquareExpenseFormScreen> {
  late final TextEditingController _titleCtrl;
  late final TextEditingController _amountCtrl;
  late String _category;
  late String _method;
  late DateTime _date;
  late String _vendor;
  late String _taxAmount;
  late String _notes;
  String? _receiptPath;
  late ExpenseStatus _status;

  bool get _isEdit => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _titleCtrl = TextEditingController(text: e?.title ?? '');
    _amountCtrl = TextEditingController(
      text: e != null ? e.amount.toStringAsFixed(0) : '',
    );
    _category = e != null && widget.categories.contains(e.category)
        ? e.category
        : widget.categories.first;
    _method = e != null && widget.methods.contains(e.paymentMethod)
        ? e.paymentMethod
        : widget.methods.first;
    _date = e?.date ?? DateTime.now();
    _vendor = e?.vendor ?? '';
    _taxAmount =
        e != null && e.taxAmount > 0 ? e.taxAmount.toStringAsFixed(0) : '';
    _notes = e?.notes ?? '';
    _receiptPath = e?.receiptPath;
    _status = e?.status ?? ExpenseStatus.approved;
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _amountCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickOption({
    required String title,
    required List<String> options,
    required String current,
    required ValueChanged<String> onPicked,
  }) async {
    final picked = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: SqColors.surface,
      builder: (sheetCtx) => SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SqModalHeader(title: title),
            for (var i = 0; i < options.length; i++)
              SqRow(
                title: options[i],
                trailing: current == options[i]
                    ? Icon(SqIcons.check, size: 20, color: SqColors.ink)
                    : null,
                showDivider: i < options.length - 1,
                onTap: () => Navigator.of(sheetCtx).pop(options[i]),
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (picked != null && mounted) {
      onPicked(picked);
    }
  }

  Future<void> _openMoreDetails(bool showTaxField) async {
    final res = await Navigator.of(context).push<ExpenseExtraDetails>(
      MaterialPageRoute<ExpenseExtraDetails>(
        builder: (_) => SquareExpenseMoreScreen(
          initial: ExpenseExtraDetails(
            date: _date,
            vendor: _vendor,
            taxAmount: _taxAmount,
            notes: _notes,
            receiptPath: _receiptPath,
            status: _status,
          ),
          showTaxField: showTaxField,
          showStatusField:
              _isEdit && widget.existing!.status != ExpenseStatus.approved,
          onPickReceipt: widget.onPickReceipt,
        ),
      ),
    );
    if (res == null || !mounted) return;
    setState(() {
      _date = res.date;
      _vendor = res.vendor;
      _taxAmount = res.taxAmount;
      _notes = res.notes;
      _receiptPath = res.receiptPath;
      _status = res.status;
    });
  }

  String _moreSummary(bool sw) {
    final parts = <String>[DateFormat('MMM d, y').format(_date)];
    if (_vendor.trim().isNotEmpty) parts.add(_vendor.trim());
    if (_receiptPath != null) {
      parts.add(sw ? 'Risiti imeambatanishwa' : 'Receipt attached');
    }
    if (_notes.trim().isNotEmpty) parts.add(_notes.trim());
    return parts.join(' · ');
  }

  void _save(bool sw) {
    final title = _titleCtrl.text.trim();
    final amt =
        double.tryParse(_amountCtrl.text.trim().replaceAll(',', '')) ?? 0;
    final taxAmt =
        double.tryParse(_taxAmount.trim().replaceAll(',', '')) ?? 0;
    if (title.isEmpty || amt <= 0) {
      showSqToast(
        context,
        sw ? 'Weka kichwa na kiasi sahihi' : 'Enter title and valid amount',
        isError: true,
      );
      return;
    }
    Navigator.of(context).pop(
      Expense(
        id: widget.existing?.id,
        title: title,
        amount: amt,
        category: _category,
        paymentMethod: _method,
        date: _date,
        vendor: _vendor.trim(),
        taxAmount: taxAmt < 0 ? 0 : taxAmt,
        receiptPath: _receiptPath,
        status: _status,
        notes: _notes.trim().isEmpty ? null : _notes.trim(),
        createdAt: widget.existing?.createdAt,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    SqThemeScope.watch(context);
    final store = context.watch<PosLocalStore>();
    final sw = store.languageCode == 'sw';
    final currency = store.profile.currency;
    final showTaxField = store.taxSettings.trackExpenseTax ||
        (widget.existing?.taxAmount ?? 0) > 0;

    return Scaffold(
      backgroundColor: SqColors.canvas,
      body: Column(
        children: [
          SqModalHeader(
            title: _isEdit
                ? (sw ? 'Hariri matumizi' : 'Edit expense')
                : (sw ? 'Ongeza matumizi' : 'Add expense'),
            actionLabel: sw ? 'Hifadhi' : 'Save',
            onAction: () => _save(sw),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.only(bottom: 24),
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 18, 16, 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      TextField(
                        controller: _titleCtrl,
                        autofocus: !_isEdit,
                        textCapitalization: TextCapitalization.sentences,
                        textInputAction: TextInputAction.next,
                        decoration: InputDecoration(
                          labelText: sw ? 'Maelezo *' : 'Expense title *',
                          hintText: sw
                              ? 'Mfano: Umeme, Usafiri'
                              : 'e.g., Electricity bill',
                        ),
                      ),
                      const SizedBox(height: 14),
                      TextField(
                        controller: _amountCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        textInputAction: TextInputAction.done,
                        style: SqText.rowAmount.copyWith(fontSize: 16),
                        decoration: InputDecoration(
                          labelText: sw ? 'Kiasi *' : 'Amount *',
                          prefixText: '$currency ',
                        ),
                      ),
                    ],
                  ),
                ),
                Divider(height: 1, thickness: 1, color: SqColors.hairline),
                SqRow(
                  leading: Icon(
                    Icons.folder_outlined,
                    size: 20,
                    color: SqColors.ink,
                  ),
                  title: sw ? 'Kundi' : 'Category',
                  trailing: Text(_category, style: SqText.rowSubtitle),
                  showChevron: true,
                  onTap: () => _pickOption(
                    title: sw ? 'Chagua kundi' : 'Category',
                    options: widget.categories,
                    current: _category,
                    onPicked: (v) => setState(() => _category = v),
                  ),
                ),
                SqRow(
                  leading: Icon(
                    SqIcons.cash,
                    size: 20,
                    color: SqColors.ink,
                  ),
                  title: sw ? 'Njia ya malipo' : 'Payment method',
                  trailing: Text(_method, style: SqText.rowSubtitle),
                  showChevron: true,
                  onTap: () => _pickOption(
                    title: sw ? 'Njia ya malipo' : 'Payment method',
                    options: widget.methods,
                    current: _method,
                    onPicked: (v) => setState(() => _method = v),
                  ),
                ),
                SqRow(
                  minHeight: 64,
                  leading: Icon(
                    Icons.tune_rounded,
                    size: 20,
                    color: SqColors.ink,
                  ),
                  title: sw ? 'Maelezo zaidi' : 'More details',
                  subtitle: _moreSummary(sw),
                  showChevron: true,
                  showDivider: false,
                  onTap: () => _openMoreDetails(showTaxField),
                ),
              ],
            ),
          ),
          Container(
            decoration: BoxDecoration(
              color: SqColors.canvas,
              border: Border(top: BorderSide(color: SqColors.divider)),
            ),
            child: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
                child: SqPrimaryPillButton(
                  label: _isEdit
                      ? (sw ? 'Hifadhi mabadiliko' : 'Save changes')
                      : (sw ? 'Hifadhi matumizi' : 'Save expense'),
                  onPressed: () => _save(sw),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Dedicated supporting screen for optional expense fields:
/// Date, Vendor, Input tax, Notes, Receipt photo, and Approval status.
class SquareExpenseMoreScreen extends StatefulWidget {
  const SquareExpenseMoreScreen({
    super.key,
    required this.initial,
    required this.showTaxField,
    required this.showStatusField,
    required this.onPickReceipt,
  });

  final ExpenseExtraDetails initial;
  final bool showTaxField;
  final bool showStatusField;
  final Future<String?> Function(ImageSource source) onPickReceipt;

  @override
  State<SquareExpenseMoreScreen> createState() =>
      _SquareExpenseMoreScreenState();
}

class _SquareExpenseMoreScreenState extends State<SquareExpenseMoreScreen> {
  late DateTime _date;
  late final TextEditingController _vendorCtrl;
  late final TextEditingController _taxCtrl;
  late final TextEditingController _notesCtrl;
  String? _receiptPath;
  late ExpenseStatus _status;

  @override
  void initState() {
    super.initState();
    _date = widget.initial.date;
    _vendorCtrl = TextEditingController(text: widget.initial.vendor);
    _taxCtrl = TextEditingController(text: widget.initial.taxAmount);
    _notesCtrl = TextEditingController(text: widget.initial.notes);
    _receiptPath = widget.initial.receiptPath;
    _status = widget.initial.status;
  }

  @override
  void dispose() {
    _vendorCtrl.dispose();
    _taxCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  void _done() {
    Navigator.of(context).pop(
      ExpenseExtraDetails(
        date: _date,
        vendor: _vendorCtrl.text.trim(),
        taxAmount: _taxCtrl.text.trim(),
        notes: _notesCtrl.text.trim(),
        receiptPath: _receiptPath,
        status: _status,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    SqThemeScope.watch(context);
    final store = context.watch<PosLocalStore>();
    final sw = store.languageCode == 'sw';
    final currency = store.profile.currency;

    return Scaffold(
      backgroundColor: SqColors.canvas,
      body: Column(
        children: [
          SqModalHeader(
            title: sw ? 'Maelezo zaidi' : 'More details',
            useBack: true,
            actionLabel: sw ? 'Tayari' : 'Done',
            onAction: _done,
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.only(bottom: 32),
              children: [
                SqRow(
                  minHeight: 54,
                  title: sw ? 'Tarehe' : 'Date',
                  trailingText: DateFormat('MMM d, yyyy').format(_date),
                  showChevron: true,
                  onTap: () async {
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: _date,
                      firstDate: DateTime(2020),
                      lastDate: DateTime.now().add(const Duration(days: 30)),
                    );
                    if (picked != null && mounted) {
                      setState(() => _date = picked);
                    }
                  },
                ),
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (widget.showTaxField) ...[
                        TextField(
                          controller: _taxCtrl,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          style: SqText.rowAmount,
                          decoration: InputDecoration(
                            labelText: sw ? 'Kodi (VAT)' : 'Input tax',
                            prefixText: '$currency ',
                          ),
                        ),
                        const SizedBox(height: 12),
                      ],
                      TextField(
                        controller: _vendorCtrl,
                        decoration: InputDecoration(
                          labelText:
                              sw ? 'Muuzaji / Mlipwaji' : 'Vendor (optional)',
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _notesCtrl,
                        maxLines: 2,
                        decoration: InputDecoration(
                          labelText:
                              sw ? 'Maelezo zaidi' : 'Notes (optional)',
                        ),
                      ),
                      if (widget.showStatusField) ...[
                        const SizedBox(height: 16),
                        Text(sw ? 'HALI' : 'STATUS', style: SqText.sectionLabel),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (final st in ExpenseStatus.values)
                              SqFilterChip(
                                label: st.localized(sw),
                                selected: _status == st,
                                onTap: () => setState(() => _status = st),
                              ),
                          ],
                        ),
                      ],
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Expanded(
                            child: SqOutlinedActionButton(
                              height: 42,
                              label: _receiptPath != null
                                  ? (sw
                                      ? 'Badili picha ya risiti'
                                      : 'Change receipt photo')
                                  : (sw
                                      ? '+ Ambatanisha risiti'
                                      : '+ Attach receipt'),
                              onPressed: () async {
                                final path = await widget.onPickReceipt(
                                  ImageSource.gallery,
                                );
                                if (path != null && mounted) {
                                  setState(() => _receiptPath = path);
                                }
                              },
                            ),
                          ),
                          if (_receiptPath != null) ...[
                            const SizedBox(width: 8),
                            SqCircleButton(
                              icon: SqIcons.delete,
                              iconColor: SqColors.negativeFg,
                              onTap: () => setState(() => _receiptPath = null),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Container(
            decoration: BoxDecoration(
              color: SqColors.canvas,
              border: Border(top: BorderSide(color: SqColors.divider)),
            ),
            child: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
                child: SqPrimaryPillButton(
                  label: sw ? 'Tumia maelezo' : 'Apply details',
                  onPressed: _done,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
