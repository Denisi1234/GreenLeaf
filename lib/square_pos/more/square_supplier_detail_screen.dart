import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../service/pos_local_store.dart';
import '../../service/supplier_model.dart';
import '../../utils/currency_formatter.dart';
import '../../utils/quantity_formatter.dart';
import '../core/square_core.dart';
import 'square_receiving_screen.dart';

/// Brand-new 100% Square POS Mobile Create / Edit Supplier screen.
class SquareSupplierFormScreen extends StatefulWidget {
  const SquareSupplierFormScreen({super.key, this.existing});

  final Supplier? existing;

  @override
  State<SquareSupplierFormScreen> createState() =>
      _SquareSupplierFormScreenState();
}

class _SquareSupplierFormScreenState extends State<SquareSupplierFormScreen> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _phoneCtrl;
  late final TextEditingController _emailCtrl;
  late final TextEditingController _addressCtrl;
  late final TextEditingController _balanceCtrl;
  late final TextEditingController _notesCtrl;
  bool _saving = false;

  bool get _isEdit => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final s = widget.existing;
    _nameCtrl = TextEditingController(text: s?.name ?? '');
    _phoneCtrl = TextEditingController(text: s?.phone ?? '');
    _emailCtrl = TextEditingController(text: s?.email ?? '');
    _addressCtrl = TextEditingController(text: s?.address ?? '');
    _balanceCtrl = TextEditingController(
      text: s == null || s.openingBalance == 0
          ? ''
          : s.openingBalance.toStringAsFixed(0),
    );
    _notesCtrl = TextEditingController(text: s?.notes ?? '');
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _emailCtrl.dispose();
    _addressCtrl.dispose();
    _balanceCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    final store = context.read<PosLocalStore>();
    final sw = store.languageCode == 'sw';
    final name = _nameCtrl.text.trim();
    if (name.isEmpty) {
      showSqToast(
        context,
        sw ? 'Weka jina la msambazaji' : 'Supplier name is required',
        isError: true,
      );
      return;
    }

    FocusScope.of(context).unfocus();
    setState(() => _saving = true);
    try {
      final balance =
          double.tryParse(_balanceCtrl.text.trim().replaceAll(',', '')) ?? 0;
      final saved = await store.saveSupplier(
        Supplier(
          id: widget.existing?.id,
          name: name,
          phone: _phoneCtrl.text.trim(),
          email: _emailCtrl.text.trim(),
          address: _addressCtrl.text.trim(),
          openingBalance: balance,
          notes: _notesCtrl.text.trim(),
        ),
      );
      if (!mounted) return;
      showSqToast(
        context,
        _isEdit
            ? (sw ? 'Msambazaji amesasishwa' : 'Supplier updated')
            : (sw ? 'Msambazaji ameongezwa' : 'Supplier added'),
      );
      Navigator.of(context).pop<Supplier>(saved);
    } catch (e) {
      if (mounted) showSqToast(context, e.toString(), isError: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _confirmDelete() async {
    final id = widget.existing?.id;
    if (id == null) return;
    final store = context.read<PosLocalStore>();
    final sw = store.languageCode == 'sw';
    final ok = await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: SqColors.surface,
      builder: (ctx) => SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                sw ? 'Futa msambazaji?' : 'Delete supplier?',
                style: SqText.modalTitle,
              ),
              const SizedBox(height: 8),
              Text(
                sw
                    ? 'Msambazaji ataondolewa. Rekodi za mizigo zilizopita zitabaki.'
                    : 'Supplier will be removed. Past goods received records remain in reports.',
                style: SqText.rowSubtitle,
              ),
              const SizedBox(height: 20),
              SqPrimaryPillButton(
                label: sw ? 'Futa msambazaji' : 'Delete supplier',
                backgroundColor: SqColors.negativeFg,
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
    if (ok == true && mounted) {
      await store.deleteSupplier(id);
      if (mounted) {
        showSqToast(
          context,
          sw ? 'Msambazaji amefutwa' : 'Supplier deleted',
        );
        Navigator.of(context).pop();
      }
    }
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
            title: _isEdit
                ? (sw ? 'Hariri msambazaji' : 'Edit supplier')
                : (sw ? 'Ongeza msambazaji' : 'Add supplier'),
            actionLabel: _saving
                ? (sw ? 'Inahifadhi…' : 'Saving…')
                : (sw ? 'Hifadhi' : 'Save'),
            onAction: _saving ? null : _save,
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.only(bottom: 32),
              children: [
                Container(
                  color: SqColors.canvas,
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(sw ? 'TAARIFA ZA MSAMBAZAJI' : 'SUPPLIER DETAILS',
                          style: SqText.sectionLabel),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _nameCtrl,
                        textCapitalization: TextCapitalization.words,
                        decoration: InputDecoration(
                          labelText:
                              sw ? 'Jina la msambazaji *' : 'Supplier name *',
                          hintText: sw ? 'mf. Bakhresa Ltd' : 'e.g. Acme Goods',
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _phoneCtrl,
                        keyboardType: TextInputType.phone,
                        decoration: InputDecoration(
                          labelText: sw ? 'Simu' : 'Phone',
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _emailCtrl,
                        keyboardType: TextInputType.emailAddress,
                        decoration: InputDecoration(
                          labelText: sw ? 'Barua pepe' : 'Email',
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _addressCtrl,
                        decoration: InputDecoration(
                          labelText: sw ? 'Anwani' : 'Address',
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _balanceCtrl,
                        keyboardType:
                            const TextInputType.numberWithOptions(decimal: true),
                        style: SqText.rowAmount,
                        decoration: InputDecoration(
                          labelText: sw
                              ? 'Deni la kuanzia ($currency)'
                              : 'Opening balance payable ($currency)',
                          hintText: '0',
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _notesCtrl,
                        maxLines: 2,
                        decoration: InputDecoration(
                          labelText: sw ? 'Maelezo' : 'Notes',
                          hintText: sw
                              ? 'Masharti ya malipo, mwasiliani…'
                              : 'Payment terms, contact person…',
                        ),
                      ),
                    ],
                  ),
                ),
                if (_isEdit) ...[
                  const SizedBox(height: 20),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: SqSecondaryPillButton(
                      label: sw ? 'Futa msambazaji' : 'Delete supplier',
                      destructive: true,
                      onPressed: _confirmDelete,
                    ),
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

/// Brand-new 100% Square POS Mobile Supplier Detail screen.
class SquareSupplierDetailScreen extends StatelessWidget {
  const SquareSupplierDetailScreen({
    super.key,
    required this.supplierId,
  });

  final int supplierId;

  Future<void> _callPhone(String phone) async {
    final cleaned = phone.replaceAll(RegExp(r'[^0-9+]'), '');
    if (cleaned.isEmpty) return;
    await launchUrl(Uri.parse('tel:$cleaned'),
        mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context) {
    SqThemeScope.watch(context);
    final store = context.watch<PosLocalStore>();
    final sw = store.languageCode == 'sw';
    final currency = store.profile.currency;

    Supplier? supplier;
    for (final s in store.suppliers) {
      if (s.id == supplierId) {
        supplier = s;
        break;
      }
    }

    if (supplier == null) {
      return Scaffold(
        backgroundColor: SqColors.canvas,
        body: Column(
          children: [
            SqTopBar(title: sw ? 'Msambazaji' : 'Supplier', showBack: true),
            Expanded(
              child: Center(
                child: Text(
                  sw ? 'Msambazaji hajapatikana' : 'Supplier not found',
                  style: SqText.rowSubtitle,
                ),
              ),
            ),
          ],
        ),
      );
    }

    final s = supplier;
    final balance = store.supplierBalance(s.id ?? 0);
    final history = store.receivings.where((r) => r.supplierId == s.id).toList()
      ..sort((a, b) => b.date.compareTo(a.date));
    final receivedTotal = history.fold<double>(0, (sum, r) => sum + r.total);

    return Scaffold(
      backgroundColor: SqColors.canvas,
      body: Column(
        children: [
          SqTopBar(
            title: s.name,
            showBack: true,
            actions: [
              SqCircleButton(
                icon: Icons.edit_outlined,
                tooltip: sw ? 'Hariri' : 'Edit',
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<Supplier>(
                    builder: (_) => SquareSupplierFormScreen(existing: s),
                  ),
                ),
              ),
            ],
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.only(bottom: 32),
              children: [
                // Balance & Primary CTA
                Container(
                  color: SqColors.canvas,
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        sw ? 'DENI LA KULIPA' : 'CURRENT PAYABLE',
                        style: SqText.sectionLabel,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        formatMoney(balance, currency),
                        style: SqText.amountHero.copyWith(
                          fontSize: 28,
                          color: balance > 0
                              ? SqColors.negativeFg
                              : SqColors.positiveFg,
                        ),
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          Expanded(
                            child: SqPrimaryPillButton(
                              height: 44,
                              label: sw ? 'Pokea mzigo' : 'Receive stock',
                              onPressed: () => Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) => SquareNewReceivingScreen(
                                    presetSupplier: s,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          if (s.phone.trim().isNotEmpty) ...[
                            const SizedBox(width: 10),
                            Expanded(
                              child: SqSecondaryPillButton(
                                height: 44,
                                label: sw ? 'Piga simu' : 'Call',
                                onPressed: () => _callPhone(s.phone),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
                Divider(height: 1, thickness: 1, color: SqColors.divider),
                Container(
                  color: SqColors.canvas,
                  child: IntrinsicHeight(
                    child: Row(
                      children: [
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(sw ? 'DENI LA KUANZIA' : 'OPENING BAL',
                                    style: SqText.sectionLabel),
                                const SizedBox(height: 4),
                                Text(
                                  formatMoney(s.openingBalance, currency),
                                  style:
                                      SqText.kpiValue.copyWith(fontSize: 16),
                                ),
                              ],
                            ),
                          ),
                        ),
                        VerticalDivider(
                            width: 1, thickness: 1, color: SqColors.divider),
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(sw ? 'MIZIGO ILIYOINGIA' : 'RECEIVED',
                                    style: SqText.sectionLabel),
                                const SizedBox(height: 4),
                                Text(
                                  formatMoney(receivedTotal, currency),
                                  style:
                                      SqText.kpiValue.copyWith(fontSize: 16),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Container(
                  color: SqColors.canvas,
                  child: Column(
                    children: [
                      SqRow(
                        minHeight: 50,
                        title: sw ? 'Simu' : 'Phone',
                        trailingText:
                            s.phone.trim().isEmpty ? '—' : s.phone.trim(),
                      ),
                      SqRow(
                        minHeight: 50,
                        title: sw ? 'Barua pepe' : 'Email',
                        trailingText:
                            s.email.trim().isEmpty ? '—' : s.email.trim(),
                      ),
                      SqRow(
                        minHeight: 50,
                        title: sw ? 'Anwani' : 'Address',
                        trailingText:
                            s.address.trim().isEmpty ? '—' : s.address.trim(),
                        showDivider: s.notes.trim().isNotEmpty,
                      ),
                      if (s.notes.trim().isNotEmpty)
                        SqRow(
                          minHeight: 50,
                          title: sw ? 'Maelezo' : 'Notes',
                          subtitle: s.notes.trim(),
                          showDivider: false,
                        ),
                    ],
                  ),
                ),
                SqSectionHeader(
                  title: sw
                      ? 'HISTORIA YA UPOKEAJI (${history.length})'
                      : 'DELIVERIES (${history.length})',
                  subtleBackground: true,
                ),
                Container(
                  color: SqColors.canvas,
                  child: history.isEmpty
                      ? Padding(
                          padding: const EdgeInsets.all(24),
                          child: Center(
                            child: Text(
                              sw
                                  ? 'Hakuna mizigo iliyopokelewa bado'
                                  : 'No deliveries recorded yet',
                              style: SqText.rowSubtitle,
                            ),
                          ),
                        )
                      : Column(
                          children: [
                            for (final r in history)
                              SqRow(
                                minHeight: 58,
                                title: r.invoiceNo.trim().isNotEmpty
                                    ? r.invoiceNo.trim()
                                    : DateFormat('MMM d, y').format(r.date),
                                subtitle:
                                    '${DateFormat('MMM d, y').format(r.date)} · ${formatQuantity(r.itemCount)} ${sw ? 'vipimo' : 'units'}',
                                trailingText: formatMoney(r.total, currency),
                                showChevron: true,
                                onTap: () => SquareReceivingHistoryScreen
                                    .showReceivingDetail(context, store, r),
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
