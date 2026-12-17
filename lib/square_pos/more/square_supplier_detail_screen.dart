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

class SupplierExtraDetails {
  const SupplierExtraDetails({
    required this.email,
    required this.address,
    required this.balance,
    required this.notes,
  });

  final String email;
  final String address;
  final String balance;
  final String notes;
}

/// Clean, minimal Create / Edit Supplier screen.
/// Keeps only Supplier name and Phone upfront; email, address, opening balance,
/// and notes live on the dedicated supporting screen (`SquareSupplierMoreScreen`).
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
  String _email = '';
  String _address = '';
  String _balance = '';
  String _notes = '';
  bool _saving = false;

  bool get _isEdit => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final s = widget.existing;
    _nameCtrl = TextEditingController(text: s?.name ?? '');
    _phoneCtrl = TextEditingController(text: s?.phone ?? '');
    _email = s?.email ?? '';
    _address = s?.address ?? '';
    _balance = s == null || s.openingBalance == 0
        ? ''
        : s.openingBalance.toStringAsFixed(0);
    _notes = s?.notes ?? '';
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    super.dispose();
  }

  Future<void> _openMoreDetails() async {
    final result = await Navigator.of(context).push<SupplierExtraDetails>(
      MaterialPageRoute<SupplierExtraDetails>(
        builder: (_) => SquareSupplierMoreScreen(
          initial: SupplierExtraDetails(
            email: _email,
            address: _address,
            balance: _balance,
            notes: _notes,
          ),
        ),
      ),
    );
    if (result == null || !mounted) return;
    setState(() {
      _email = result.email;
      _address = result.address;
      _balance = result.balance;
      _notes = result.notes;
    });
  }

  String _moreSummary(bool sw, String currency) {
    final parts = <String>[];
    final bal = double.tryParse(_balance.trim().replaceAll(',', '')) ?? 0;
    if (bal > 0) {
      parts.add('${sw ? 'Deni' : 'Opening'} ${formatMoney(bal, currency)}');
    }
    if (_email.trim().isNotEmpty) parts.add(_email.trim());
    if (_address.trim().isNotEmpty) parts.add(_address.trim());
    if (_notes.trim().isNotEmpty) parts.add(_notes.trim());
    if (parts.isEmpty) {
      return sw
          ? 'Barua pepe, anwani, deni la kuanzia na maelezo'
          : 'Email, address, opening balance & notes';
    }
    return parts.join(' · ');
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
          double.tryParse(_balance.trim().replaceAll(',', '')) ?? 0;
      final saved = await store.saveSupplier(
        Supplier(
          id: widget.existing?.id,
          name: name,
          phone: _phoneCtrl.text.trim(),
          email: _email.trim(),
          address: _address.trim(),
          openingBalance: balance,
          notes: _notes.trim(),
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
    final ok = await showSqConfirmSheet(
      context,
      title: sw ? 'Futa msambazaji?' : 'Delete supplier?',
      message: sw
          ? 'Msambazaji ataondolewa. Rekodi za mizigo zilizopita zitabaki.'
          : 'Supplier will be removed. Past goods received records remain in reports.',
      cancelLabel: sw ? 'Ghairi' : 'Cancel',
      confirmLabel: sw ? 'Futa msambazaji' : 'Delete supplier',
    );
    if (ok && mounted) {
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
              padding: const EdgeInsets.only(bottom: 24),
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 18, 16, 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      TextField(
                        controller: _nameCtrl,
                        autofocus: !_isEdit,
                        textCapitalization: TextCapitalization.words,
                        textInputAction: TextInputAction.next,
                        decoration: InputDecoration(
                          labelText:
                              sw ? 'Jina la msambazaji *' : 'Supplier name *',
                          hintText: sw ? 'mf. Bakhresa Ltd' : 'e.g. Acme Goods',
                        ),
                      ),
                      const SizedBox(height: 14),
                      TextField(
                        controller: _phoneCtrl,
                        keyboardType: TextInputType.phone,
                        textInputAction: TextInputAction.done,
                        decoration: InputDecoration(
                          labelText: sw ? 'Namba ya simu' : 'Phone number',
                          hintText: '+255 7XX XXX XXX',
                        ),
                      ),
                    ],
                  ),
                ),
                Divider(height: 1, thickness: 1, color: SqColors.hairline),
                SqRow(
                  minHeight: 64,
                  leading: Icon(
                    Icons.tune_rounded,
                    size: 20,
                    color: SqColors.ink,
                  ),
                  title: sw ? 'Maelezo zaidi' : 'More details',
                  subtitle: _moreSummary(sw, currency),
                  showChevron: true,
                  showDivider: false,
                  onTap: _openMoreDetails,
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
                  label: _saving
                      ? (sw ? 'Inahifadhi…' : 'Saving…')
                      : _isEdit
                          ? (sw ? 'Hifadhi mabadiliko' : 'Save changes')
                          : (sw ? 'Hifadhi msambazaji' : 'Save supplier'),
                  onPressed: _saving ? null : _save,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Dedicated supporting screen for optional supplier details.
class SquareSupplierMoreScreen extends StatefulWidget {
  const SquareSupplierMoreScreen({super.key, required this.initial});

  final SupplierExtraDetails initial;

  @override
  State<SquareSupplierMoreScreen> createState() =>
      _SquareSupplierMoreScreenState();
}

class _SquareSupplierMoreScreenState extends State<SquareSupplierMoreScreen> {
  late final TextEditingController _emailCtrl;
  late final TextEditingController _addressCtrl;
  late final TextEditingController _balanceCtrl;
  late final TextEditingController _notesCtrl;

  @override
  void initState() {
    super.initState();
    _emailCtrl = TextEditingController(text: widget.initial.email);
    _addressCtrl = TextEditingController(text: widget.initial.address);
    _balanceCtrl = TextEditingController(text: widget.initial.balance);
    _notesCtrl = TextEditingController(text: widget.initial.notes);
  }

  @override
  void dispose() {
    _emailCtrl.dispose();
    _addressCtrl.dispose();
    _balanceCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  void _done() {
    Navigator.of(context).pop(
      SupplierExtraDetails(
        email: _emailCtrl.text.trim(),
        address: _addressCtrl.text.trim(),
        balance: _balanceCtrl.text.trim(),
        notes: _notesCtrl.text.trim(),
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
              padding: const EdgeInsets.all(16),
              children: [
                TextField(
                  controller: _emailCtrl,
                  keyboardType: TextInputType.emailAddress,
                  decoration: InputDecoration(
                    labelText: sw ? 'Barua pepe (hiari)' : 'Email (optional)',
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _addressCtrl,
                  decoration: InputDecoration(
                    labelText: sw ? 'Anwani (hiari)' : 'Address (optional)',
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
                  maxLines: 3,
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
