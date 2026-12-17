import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../service/barcode_scan_service.dart';
import '../../service/pos_local_store.dart';
import '../../service/supplier_model.dart';
import '../../ui/products/inventory_product_item.dart';
import '../../utils/currency_formatter.dart';
import '../../utils/quantity_formatter.dart';
import '../core/square_core.dart';
import 'square_supplier_detail_screen.dart';

/// Brand-new 100% Square POS Mobile Goods Received Register screen.
class SquareReceivingHistoryScreen extends StatefulWidget {
  const SquareReceivingHistoryScreen({super.key});

  /// Reusable delivery detail modal sheet (used by Receiving History & Supplier Detail).
  static Future<void> showReceivingDetail(
    BuildContext context,
    PosLocalStore store,
    Receiving rec,
  ) async {
    final sw = store.languageCode == 'sw';
    final currency = store.profile.currency;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: SqColors.surface,
      builder: (sheetCtx) => ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(sheetCtx).height * 0.84,
        ),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SqModalHeader(
                title: rec.supplierName,
                subtitle: [
                  DateFormat('MMM d, y · h:mm a').format(rec.date),
                  if (rec.invoiceNo.trim().isNotEmpty) '#${rec.invoiceNo.trim()}',
                ].join(' · '),
              ),
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  padding: const EdgeInsets.only(bottom: 16),
                  children: [
                    if (rec.receivedBy.trim().isNotEmpty)
                      SqRow(
                        minHeight: 46,
                        title: sw ? 'Imepokelewa na' : 'Received by',
                        trailingText: rec.receivedBy.trim(),
                      ),
                    if (rec.notes.trim().isNotEmpty)
                      SqRow(
                        minHeight: 46,
                        title: sw ? 'Maelezo' : 'Notes',
                        subtitle: rec.notes.trim(),
                      ),
                    for (final line in rec.lines)
                      SqRow(
                        minHeight: 54,
                        title: line.productName,
                        subtitle:
                            '${formatQuantity(line.quantity)} × ${formatMoney(line.unitCost, currency)}',
                        trailingText: formatMoney(line.total, currency),
                      ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
                      child: Row(
                        children: [
                          Text(sw ? 'Jumla' : 'Total', style: SqText.modalTitle),
                          const Spacer(),
                          Text(
                            formatMoney(rec.total, currency),
                            style: SqText.modalTitle,
                          ),
                        ],
                      ),
                    ),
                    if (rec.id != null) ...[
                      const SizedBox(height: 12),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: SqSecondaryPillButton(
                          label: sw ? 'Futa rekodi' : 'Delete record',
                          destructive: true,
                          onPressed: () async {
                            final confirmed = await showSqConfirmSheet(
                              sheetCtx,
                              title: sw
                                  ? 'Futa rekodi ya mzigo?'
                                  : 'Delete delivery?',
                              message: sw
                                  ? 'Rekodi itaondolewa. Kumbuka stoo iliyokwisha kuongezwa haitapunguzwa moja kwa moja.'
                                  : 'This removes the delivery record. Stock quantities previously added will not be automatically reversed.',
                              cancelLabel: sw ? 'Ghairi' : 'Cancel',
                              confirmLabel: sw ? 'Futa' : 'Delete',
                            );
                            if (!confirmed) return;
                            if (sheetCtx.mounted) Navigator.of(sheetCtx).pop();
                            await store.deleteReceiving(rec.id!);
                            if (context.mounted) {
                              showSqToast(
                                context,
                                sw ? 'Rekodi imefutwa' : 'Record deleted',
                              );
                            }
                          },
                        ),
                      ),
                    ],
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
  State<SquareReceivingHistoryScreen> createState() =>
      _SquareReceivingHistoryScreenState();
}

class _SquareReceivingHistoryScreenState
    extends State<SquareReceivingHistoryScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _showDetail(PosLocalStore store, Receiving rec) =>
      SquareReceivingHistoryScreen.showReceivingDetail(context, store, rec);

  @override
  Widget build(BuildContext context) {
    SqThemeScope.watch(context);
    final store = context.watch<PosLocalStore>();
    final sw = store.languageCode == 'sw';
    final currency = store.profile.currency;

    final all = List<Receiving>.from(store.receivings)
      ..sort((a, b) => b.date.compareTo(a.date));
    final q = _query.trim().toLowerCase();
    final filtered = q.isEmpty
        ? all
        : all
            .where((r) =>
                r.supplierName.toLowerCase().contains(q) ||
                r.invoiceNo.toLowerCase().contains(q) ||
                r.lines.any((l) => l.productName.toLowerCase().contains(q)))
            .toList();

    final totalValue = all.fold<double>(0, (sum, r) => sum + r.total);
    final totalUnits = roundQuantity(
      all.fold<double>(0, (sum, r) => sum + r.itemCount),
    );

    return Scaffold(
      backgroundColor: SqColors.canvas,
      body: Column(
        children: [
          SqTopBar(
            title: sw ? 'Mizigo iliyopokelewa' : 'Goods Received',
            showBack: true,
            showDivider: false,
            actions: [
              SizedBox(
                height: 36,
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: SqColors.primary,
                    foregroundColor: SqColors.onPrimary,
                    shape: const StadiumBorder(),
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    elevation: 0,
                  ),
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const SquareNewReceivingScreen(),
                    ),
                  ),
                  child: Text(
                    sw ? 'Pokea' : 'New delivery',
                    style: SqText.label.copyWith(color: SqColors.onPrimary),
                  ),
                ),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
            child: SqSearchField(
              controller: _searchCtrl,
              hintText: sw ? 'Tafuta msambazaji au bidhaa' : 'Search deliveries',
              onChanged: (v) => setState(() => _query = v),
              onClear: () => setState(() => _query = ''),
            ),
          ),
          Divider(height: 1, thickness: 1, color: SqColors.divider),
          IntrinsicHeight(
            child: Row(
              children: [
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(sw ? 'JUMLA YA THAMANI' : 'TOTAL VALUE',
                            style: SqText.sectionLabel),
                        const SizedBox(height: 4),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text(
                            formatMoney(totalValue, currency),
                            style: SqText.kpiValue.copyWith(fontSize: 18),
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
                        horizontal: 16, vertical: 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(sw ? 'VIPIMO VILIVYOINGIA' : 'UNITS RECEIVED',
                            style: SqText.sectionLabel),
                        const SizedBox(height: 4),
                        Text(
                          '${formatQuantity(totalUnits)} · ${all.length}',
                          style: SqText.kpiValue.copyWith(fontSize: 18),
                        ),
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
                      sw
                          ? 'Hakuna rekodi za upokeaji'
                          : 'No deliveries recorded',
                      style: SqText.rowSubtitle,
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.only(bottom: 24),
                    itemCount: filtered.length,
                    itemBuilder: (context, index) {
                      final r = filtered[index];
                      return SqRow(
                        minHeight: 62,
                        title: r.supplierName,
                        subtitle: [
                          DateFormat('MMM d, y').format(r.date),
                          if (r.invoiceNo.trim().isNotEmpty)
                            '#${r.invoiceNo.trim()}',
                          '${formatQuantity(r.itemCount)} ${sw ? 'vipimo' : 'units'}',
                        ].join(' · '),
                        trailingText: formatMoney(r.total, currency),
                        showChevron: true,
                        onTap: () => _showDetail(store, r),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

/// Brand-new 100% Square POS Mobile New Stock Delivery screen.
class SquareNewReceivingScreen extends StatefulWidget {
  const SquareNewReceivingScreen({super.key, this.presetSupplier});

  final Supplier? presetSupplier;

  @override
  State<SquareNewReceivingScreen> createState() =>
      _SquareNewReceivingScreenState();
}

class _SquareNewReceivingScreenState extends State<SquareNewReceivingScreen> {
  final TextEditingController _invoiceCtrl = TextEditingController();
  final TextEditingController _notesCtrl = TextEditingController();
  final List<ReceivingLine> _lines = [];
  DateTime _deliveryDate = DateTime.now();
  Supplier? _supplier;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _supplier = widget.presetSupplier;
  }

  @override
  void dispose() {
    _invoiceCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  double get _total => _lines.fold<double>(0, (sum, l) => sum + l.total);

  Future<void> _pickSupplier(PosLocalStore store) async {
    final sw = store.languageCode == 'sw';
    final picked = await showModalBottomSheet<Supplier>(
      context: context,
      isScrollControlled: true,
      backgroundColor: SqColors.surface,
      builder: (ctx) => SafeArea(
        top: false,
        child: SizedBox(
          height: MediaQuery.sizeOf(ctx).height * 0.65,
          child: Column(
            children: [
              SqModalHeader(
                title: sw ? 'Chagua msambazaji' : 'Select supplier',
                actionLabel: sw ? 'Mpya' : 'New',
                onAction: () async {
                  final created = await Navigator.of(ctx).push<Supplier>(
                    MaterialPageRoute<Supplier>(
                      builder: (_) => const SquareSupplierFormScreen(),
                    ),
                  );
                  if (created != null && ctx.mounted) {
                    Navigator.of(ctx).pop(created);
                  }
                },
              ),
              Expanded(
                child: store.suppliers.isEmpty
                    ? Center(
                        child: Text(
                          sw ? 'Hakuna wasambazaji' : 'No suppliers yet',
                          style: SqText.rowSubtitle,
                        ),
                      )
                    : ListView.builder(
                        itemCount: store.suppliers.length,
                        itemBuilder: (_, i) {
                          final s = store.suppliers[i];
                          return SqRow(
                            leading: SqMonogram(name: s.name, size: 36),
                            title: s.name,
                            subtitle: s.phone.trim().isNotEmpty
                                ? s.phone.trim()
                                : null,
                            onTap: () => Navigator.of(ctx).pop(s),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
    if (picked != null && mounted) setState(() => _supplier = picked);
  }

  Future<void> _addLine(PosLocalStore store) async {
    final sw = store.languageCode == 'sw';
    final currency = store.profile.currency;
    final searchCtrl = TextEditingController();
    final nameCtrl = TextEditingController();
    final qtyCtrl = TextEditingController(text: '1');
    final costCtrl = TextEditingController();
    final sellCtrl = TextEditingController();
    String pickerQuery = '';
    InventoryProductItem? matchedItem;
    bool costIsTotal = false;
    DateTime? expiryDate;

    void fillFromItem(InventoryProductItem item) {
      matchedItem = item;
      nameCtrl.text = item.name;
      if (item.purchasePrice > 0) {
        costCtrl.text = item.purchasePrice.toStringAsFixed(0);
      }
      if (item.sellingPrice > 0) {
        sellCtrl.text = item.sellingPrice.toStringAsFixed(0);
      }
      expiryDate = item.effectiveExpiryDate;
    }

    final line = await showModalBottomSheet<ReceivingLine>(
      context: context,
      isScrollControlled: true,
      backgroundColor: SqColors.surface,
      builder: (sheetCtx) => SqSheetScope(
        disposables: [searchCtrl, nameCtrl, qtyCtrl, costCtrl, sellCtrl],
        builder: (sheetCtx) => StatefulBuilder(
        builder: (sheetCtx, setSheet) {
          final q = pickerQuery.trim().toLowerCase();
          final matches = store.inventory.where((item) {
            if (q.isEmpty) return true;
            final bc = item.categoryData['barcode']?.toString().toLowerCase() ?? '';
            return item.name.toLowerCase().contains(q) ||
                item.code.toLowerCase().contains(q) ||
                bc.contains(q);
          }).toList();

          return Padding(
            padding: EdgeInsets.only(
              bottom: MediaQuery.viewInsetsOf(sheetCtx).bottom,
            ),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.sizeOf(sheetCtx).height * 0.88,
              ),
              child: SafeArea(
                top: false,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SqModalHeader(
                      title: sw ? 'Ongeza bidhaa' : 'Add received item',
                      actionLabel: sw ? 'Ongeza' : 'Add',
                      onAction: () {
                        final name = nameCtrl.text.trim();
                        final qty = double.tryParse(
                                qtyCtrl.text.trim().replaceAll(',', '')) ??
                            0;
                        final rawCost = double.tryParse(
                                costCtrl.text.trim().replaceAll(',', '')) ??
                            0;
                        final unitCost = (costIsTotal && qty > 0)
                            ? (rawCost / qty)
                            : rawCost;
                        final sell = double.tryParse(
                                sellCtrl.text.trim().replaceAll(',', '')) ??
                            0;
                        if (name.isEmpty || qty <= 0 || unitCost < 0) return;
                        Navigator.of(sheetCtx).pop(
                          ReceivingLine(
                            productName: name,
                            quantity: qty,
                            unitCost: unitCost,
                            sellingPrice: sell,
                            expiryDate: expiryDate,
                          ),
                        );
                      },
                    ),
                    Flexible(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (store.inventory.isNotEmpty) ...[
                              Text(
                                sw ? 'TAFUTA AU SKANI BIDHAA' : 'SEARCH OR SCAN ITEM',
                                style: SqText.sectionLabel,
                              ),
                              const SizedBox(height: 8),
                              SqSearchField(
                                controller: searchCtrl,
                                hintText: sw
                                    ? 'Tafuta bidhaa zote (${store.inventory.length})'
                                    : 'Search all ${store.inventory.length} items',
                                onChanged: (v) =>
                                    setSheet(() => pickerQuery = v),
                                onClear: () =>
                                    setSheet(() => pickerQuery = ''),
                                onScanTap: () async {
                                  final code = await BarcodeScanService.instance
                                      .scan(sheetCtx);
                                  if (code == null) return;
                                  final needle = code.trim().toLowerCase();
                                  for (final item in store.inventory) {
                                    final bc = item.categoryData['barcode']
                                            ?.toString()
                                            .trim()
                                            .toLowerCase() ??
                                        '';
                                    if (item.code.trim().toLowerCase() ==
                                            needle ||
                                        bc == needle) {
                                      setSheet(() {
                                        searchCtrl.text = item.name;
                                        pickerQuery = item.name;
                                        fillFromItem(item);
                                      });
                                      return;
                                    }
                                  }
                                  setSheet(() {
                                    searchCtrl.text = code;
                                    pickerQuery = code;
                                  });
                                },
                              ),
                              const SizedBox(height: 8),
                              SizedBox(
                                height: 38,
                                child: ListView.separated(
                                  scrollDirection: Axis.horizontal,
                                  itemCount: matches.length,
                                  separatorBuilder: (_, __) =>
                                      const SizedBox(width: 6),
                                  itemBuilder: (_, i) {
                                    final item = matches[i];
                                    return SqFilterChip(
                                      label: item.name,
                                      selected: matchedItem?.code == item.code,
                                      onTap: () =>
                                          setSheet(() => fillFromItem(item)),
                                    );
                                  },
                                ),
                              ),
                              const SizedBox(height: 12),
                            ],
                            TextField(
                              controller: nameCtrl,
                              textCapitalization: TextCapitalization.words,
                              decoration: InputDecoration(
                                labelText:
                                    sw ? 'Jina la bidhaa *' : 'Item name *',
                              ),
                            ),
                            if (matchedItem?.packSize != null &&
                                matchedItem!.packSize! > 1) ...[
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 8,
                                children: [
                                  for (final packs in const [1, 2, 5])
                                    SqFilterChip(
                                      label:
                                          '+$packs ${matchedItem!.packName?.isNotEmpty == true ? matchedItem!.packName! : 'Pack'} (${formatQuantity(matchedItem!.packSize! * packs)} ${matchedItem!.unit})',
                                      selected: false,
                                      onTap: () {
                                        final cur = double.tryParse(
                                              qtyCtrl.text
                                                  .trim()
                                                  .replaceAll(',', ''),
                                            ) ??
                                            0;
                                        qtyCtrl.text = formatQuantity(
                                          cur + matchedItem!.packSize! * packs,
                                        );
                                        setSheet(() {});
                                      },
                                    ),
                                ],
                              ),
                            ],
                            const SizedBox(height: 12),
                            Row(
                              children: [
                                Expanded(
                                  child: TextField(
                                    controller: qtyCtrl,
                                    onChanged: (_) => setSheet(() {}),
                                    keyboardType:
                                        const TextInputType.numberWithOptions(
                                      decimal: true,
                                    ),
                                    style: SqText.rowAmount,
                                    decoration: InputDecoration(
                                      labelText: matchedItem?.isAmountOnly == true
                                          ? (sw
                                              ? 'Idadi ya ndoo/kopo *'
                                              : 'Batches / buckets *')
                                          : (sw ? 'Idadi *' : 'Quantity *'),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: TextField(
                                    controller: costCtrl,
                                    onChanged: (_) => setSheet(() {}),
                                    keyboardType:
                                        const TextInputType.numberWithOptions(
                                      decimal: true,
                                    ),
                                    style: SqText.rowAmount,
                                    decoration: InputDecoration(
                                      labelText: costIsTotal
                                          ? (sw
                                              ? 'Jumla ya bei ($currency)'
                                              : 'Total batch cost ($currency)')
                                          : matchedItem?.isAmountOnly == true
                                              ? (sw
                                                  ? 'Gharama ya 1 ($currency)'
                                                  : 'Cost per batch ($currency)')
                                              : (sw
                                                  ? 'Bei ya kununua'
                                                  : 'Unit cost ($currency)'),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                SqFilterChip(
                                  label: sw
                                      ? 'Gharama ni jumla ya zote (÷ idadi)'
                                      : 'Cost is total for all (÷ qty)',
                                  selected: costIsTotal,
                                  onTap: () => setSheet(
                                    () => costIsTotal = !costIsTotal,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            TextField(
                              controller: sellCtrl,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                decimal: true,
                              ),
                              style: SqText.rowAmount,
                              decoration: InputDecoration(
                                labelText: matchedItem?.isAmountOnly == true
                                    ? (sw
                                        ? 'Makadirio ya mauzo ya 1 (hiari)'
                                        : 'Expected sales per batch (optional)')
                                    : (sw
                                        ? 'Bei ya kuuza (hiari)'
                                        : 'Selling price (optional)'),
                                prefixText: '$currency ',
                              ),
                            ),
                            const SizedBox(height: 12),
                            SqRow(
                              minHeight: 52,
                              showDivider: false,
                              title: sw
                                  ? 'Mwisho wa matumizi (hiari)'
                                  : 'Expiry date (optional)',
                              trailingText: expiryDate == null
                                  ? (sw ? 'Chagua' : 'Set date')
                                  : DateFormat('MMM d, y').format(expiryDate!),
                              showChevron: true,
                              onTap: () async {
                                final now = DateTime.now();
                                final picked = await showDatePicker(
                                  context: sheetCtx,
                                  initialDate: expiryDate ??
                                      now.add(const Duration(days: 90)),
                                  firstDate: DateTime(2020),
                                  lastDate: DateTime(now.year + 15),
                                );
                                if (picked != null) {
                                  setSheet(() {
                                    expiryDate = DateTime(
                                      picked.year,
                                      picked.month,
                                      picked.day,
                                    );
                                  });
                                }
                              },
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

    if (line != null && mounted) setState(() => _lines.add(line));
  }

  Future<void> _save() async {
    if (_saving) return;
    final store = context.read<PosLocalStore>();
    final sw = store.languageCode == 'sw';

    if (_supplier?.id == null) {
      showSqToast(
        context,
        sw ? 'Chagua msambazaji kwanza' : 'Select a supplier first',
        isError: true,
      );
      return;
    }
    if (_lines.isEmpty) {
      showSqToast(
        context,
        sw ? 'Ongeza angalau bidhaa moja' : 'Add at least one item',
        isError: true,
      );
      return;
    }

    setState(() => _saving = true);
    try {
      await store.saveReceiving(
        Receiving(
          supplierId: _supplier!.id,
          supplierName: _supplier!.name,
          date: _deliveryDate,
          invoiceNo: _invoiceCtrl.text.trim(),
          total: _total,
          receivedBy: store.currentUser?.name ?? store.profile.ownerName,
          notes: _notesCtrl.text.trim(),
          lines: List<ReceivingLine>.from(_lines),
        ),
      );
      if (!mounted) return;
      showSqToast(
        context,
        sw
            ? 'Mizigo imehifadhiwa na stoo imeongezwa'
            : 'Delivery saved and stock updated',
      );
      Navigator.of(context).pop();
    } catch (e) {
      if (mounted) showSqToast(context, e.toString(), isError: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _openDeliveryDetails() async {
    final res = await Navigator.of(context).push<ReceivingExtraDetails>(
      MaterialPageRoute<ReceivingExtraDetails>(
        builder: (_) => SquareReceivingDetailsScreen(
          initial: ReceivingExtraDetails(
            deliveryDate: _deliveryDate,
            invoiceNo: _invoiceCtrl.text.trim(),
            notes: _notesCtrl.text.trim(),
          ),
        ),
      ),
    );
    if (res != null && mounted) {
      setState(() {
        _deliveryDate = res.deliveryDate;
        _invoiceCtrl.text = res.invoiceNo;
        _notesCtrl.text = res.notes;
      });
    }
  }

  String _detailsSummary(bool sw) {
    final parts = <String>[DateFormat('MMM d, y').format(_deliveryDate)];
    if (_invoiceCtrl.text.trim().isNotEmpty) {
      parts.add('#${_invoiceCtrl.text.trim()}');
    }
    if (_notesCtrl.text.trim().isNotEmpty) {
      parts.add(_notesCtrl.text.trim());
    }
    return parts.join(' · ');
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
            title: sw ? 'Pokea mzigo mpya' : 'Receive stock',
            actionLabel: _saving
                ? (sw ? 'Inahifadhi…' : 'Saving…')
                : (sw ? 'Hifadhi' : 'Save'),
            onAction: _saving ? null : _save,
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.only(bottom: 24),
              children: [
                // 1. Core supplier selector
                SqRow(
                  minHeight: 60,
                  leading: Icon(SqIcons.suppliers, size: 20, color: SqColors.ink),
                  title: sw ? 'Msambazaji' : 'Supplier',
                  subtitle: _supplier?.name ??
                      (sw ? 'Bonyeza kuchagua' : 'Tap to choose'),
                  showChevron: true,
                  onTap: () => _pickSupplier(store),
                ),

                // 2. Core received items list front and center
                SqSectionHeader(
                  title: sw
                      ? 'BIDHAA ZILIZOPOKELEWA (${_lines.length})'
                      : 'ITEMS RECEIVED (${_lines.length})',
                  subtleBackground: true,
                ),
                Container(
                  color: SqColors.canvas,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (var i = 0; i < _lines.length; i++)
                        SqRow(
                          minHeight: 58,
                          title: _lines[i].productName,
                          subtitle:
                              '${formatQuantity(_lines[i].quantity)} × ${formatMoney(_lines[i].unitCost, currency)}',
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                formatMoney(_lines[i].total, currency),
                                style: SqText.rowAmount,
                              ),
                              const SizedBox(width: 8),
                              GestureDetector(
                                onTap: () =>
                                    setState(() => _lines.removeAt(i)),
                                child: Icon(Icons.close_rounded,
                                    size: 18, color: SqColors.inkSecondary),
                              ),
                            ],
                          ),
                        ),
                      Padding(
                        padding: const EdgeInsets.all(16),
                        child: SqSecondaryPillButton(
                          height: 44,
                          label: sw ? '+ Ongeza bidhaa' : '+ Add item',
                          onPressed: () => _addLine(store),
                        ),
                      ),
                    ],
                  ),
                ),

                Divider(height: 1, thickness: 1, color: SqColors.hairline),

                // 3. Optional delivery metadata on supporting screen
                SqRow(
                  minHeight: 64,
                  leading: Icon(Icons.tune_rounded, size: 20, color: SqColors.ink),
                  title: sw ? 'Maelezo ya mzigo' : 'Delivery details',
                  subtitle: _detailsSummary(sw),
                  showChevron: true,
                  showDivider: false,
                  onTap: _openDeliveryDetails,
                ),
              ],
            ),
          ),
          Container(
            decoration: BoxDecoration(
              color: SqColors.canvas,
              border: Border(top: BorderSide(color: SqColors.divider)),
            ),
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
            child: SafeArea(
              top: false,
              child: SqPrimaryPillButton(
                label: _saving
                    ? (sw ? 'Inahifadhi…' : 'Saving…')
                    : '${sw ? 'Hifadhi na ongeza stoo' : 'Save & add to stock'} · ${formatMoney(_total, currency)}',
                onPressed: _saving ? null : _save,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class ReceivingExtraDetails {
  const ReceivingExtraDetails({
    required this.deliveryDate,
    required this.invoiceNo,
    required this.notes,
  });

  final DateTime deliveryDate;
  final String invoiceNo;
  final String notes;
}

/// Supporting screen for optional stock receiving metadata (Date, Invoice #, Notes).
class SquareReceivingDetailsScreen extends StatefulWidget {
  const SquareReceivingDetailsScreen({super.key, required this.initial});

  final ReceivingExtraDetails initial;

  @override
  State<SquareReceivingDetailsScreen> createState() =>
      _SquareReceivingDetailsScreenState();
}

class _SquareReceivingDetailsScreenState
    extends State<SquareReceivingDetailsScreen> {
  late DateTime _date;
  late final TextEditingController _invoiceCtrl;
  late final TextEditingController _notesCtrl;

  @override
  void initState() {
    super.initState();
    _date = widget.initial.deliveryDate;
    _invoiceCtrl = TextEditingController(text: widget.initial.invoiceNo);
    _notesCtrl = TextEditingController(text: widget.initial.notes);
  }

  @override
  void dispose() {
    _invoiceCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  void _done() {
    Navigator.of(context).pop(
      ReceivingExtraDetails(
        deliveryDate: _date,
        invoiceNo: _invoiceCtrl.text.trim(),
        notes: _notesCtrl.text.trim(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    SqThemeScope.watch(context);
    final sw =
        context.select<PosLocalStore, bool>((s) => s.languageCode == 'sw');

    return Scaffold(
      backgroundColor: SqColors.canvas,
      body: Column(
        children: [
          SqModalHeader(
            title: sw ? 'Maelezo ya mzigo' : 'Delivery details',
            useBack: true,
            actionLabel: sw ? 'Tayari' : 'Done',
            onAction: _done,
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.only(bottom: 24),
              children: [
                SqRow(
                  minHeight: 56,
                  title: sw ? 'Tarehe ya kupokea' : 'Delivery date',
                  trailingText: DateFormat('MMM d, y').format(_date),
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
                      TextField(
                        controller: _invoiceCtrl,
                        decoration: InputDecoration(
                          labelText: sw
                              ? 'Namba ya risiti / ankara (hiari)'
                              : 'Invoice / delivery # (optional)',
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _notesCtrl,
                        maxLines: 3,
                        decoration: InputDecoration(
                          labelText: sw ? 'Maelezo (hiari)' : 'Notes (optional)',
                        ),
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
