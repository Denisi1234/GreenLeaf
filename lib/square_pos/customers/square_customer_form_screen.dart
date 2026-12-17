import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../service/pos_local_store.dart';
import '../../ui/models/customer_data.dart';
import '../../utils/currency_formatter.dart';
import '../core/square_core.dart';

const List<String> kSquareCustomerTags = <String>[
  'VIP',
  'Wholesale',
  'Retail',
  'Credit',
];

class CustomerExtraDetails {
  const CustomerExtraDetails({
    required this.email,
    required this.address,
    required this.tags,
    required this.debitAmount,
    required this.debitNote,
  });

  final String email;
  final String address;
  final Set<String> tags;
  final String debitAmount;
  final String debitNote;
}

/// Clean, ultra-simple Create / Edit Customer screen.
/// Shows only Full name and Phone number upfront so small dukas save a
/// customer in seconds; optional email, address, tags, and opening debit live
/// on the dedicated supporting screen (`SquareCustomerMoreScreen`).
class SquareCustomerFormScreen extends StatefulWidget {
  const SquareCustomerFormScreen({super.key, this.existing});

  final CustomerData? existing;

  @override
  State<SquareCustomerFormScreen> createState() =>
      _SquareCustomerFormScreenState();
}

class _SquareCustomerFormScreenState extends State<SquareCustomerFormScreen> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _phoneCtrl;
  String _email = '';
  String _address = '';
  String _debitAmount = '';
  String _debitNote = '';
  late Set<String> _tags;
  bool _saving = false;

  bool get _isEdit => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final c = widget.existing;
    _nameCtrl = TextEditingController(text: c?.name ?? '');
    _phoneCtrl = TextEditingController(text: c?.phone ?? '');
    _email = c?.email ?? '';
    _address = c?.address ?? '';
    _tags = <String>{...?c?.tags};
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    super.dispose();
  }

  Future<void> _openMoreDetails() async {
    final result = await Navigator.of(context).push<CustomerExtraDetails>(
      MaterialPageRoute<CustomerExtraDetails>(
        builder: (_) => SquareCustomerMoreScreen(
          initial: CustomerExtraDetails(
            email: _email,
            address: _address,
            tags: _tags,
            debitAmount: _debitAmount,
            debitNote: _debitNote,
          ),
          isEdit: _isEdit,
        ),
      ),
    );
    if (result == null || !mounted) return;
    setState(() {
      _email = result.email;
      _address = result.address;
      _tags = Set<String>.from(result.tags);
      _debitAmount = result.debitAmount;
      _debitNote = result.debitNote;
    });
  }

  String _moreSummary(bool sw, String currency) {
    final parts = <String>[];
    if (_tags.isNotEmpty) {
      parts.add(_tags.join(', '));
    }
    final debitVal =
        double.tryParse(_debitAmount.trim().replaceAll(',', '')) ?? 0;
    if (!_isEdit && debitVal > 0) {
      parts.add('${sw ? 'Deni' : 'Debit'} ${formatMoney(debitVal, currency)}');
    }
    if (_email.trim().isNotEmpty) {
      parts.add(_email.trim());
    }
    if (_address.trim().isNotEmpty) {
      parts.add(_address.trim());
    }
    if (parts.isEmpty) {
      return _isEdit
          ? (sw
              ? 'Barua pepe, anwani na lebo za mteja'
              : 'Email, address & customer tags')
          : (sw
              ? 'Barua pepe, anwani, lebo na deni la awali'
              : 'Email, address, tags & opening debit');
    }
    return parts.join(' · ');
  }

  Future<void> _save() async {
    if (_saving) return;
    final store = context.read<PosLocalStore>();
    final sw = store.languageCode == 'sw';

    final name = _nameCtrl.text.trim();
    final phone = _phoneCtrl.text.trim();
    final email = _email.trim();
    final address = _address.trim();

    if (name.isEmpty) {
      showSqToast(
        context,
        sw ? 'Weka jina la mteja' : 'Customer name is required',
        isError: true,
      );
      return;
    }
    if (phone.isEmpty) {
      showSqToast(
        context,
        sw ? 'Weka namba ya simu' : 'Phone number is required',
        isError: true,
      );
      return;
    }
    if (email.isNotEmpty &&
        !RegExp(r'^[\w.+-]+@([\w-]+\.)+[\w-]{2,}$').hasMatch(email)) {
      showSqToast(
        context,
        sw ? 'Weka barua pepe sahihi' : 'Enter a valid email address',
        isError: true,
      );
      return;
    }

    double openingDebit = 0;
    final rawDebit = _debitAmount.trim().replaceAll(',', '');
    if (!_isEdit && rawDebit.isNotEmpty) {
      final parsed = double.tryParse(rawDebit);
      if (parsed == null || parsed < 0) {
        showSqToast(
          context,
          sw ? 'Weka kiasi sahihi cha deni' : 'Enter a valid debit amount',
          isError: true,
        );
        return;
      }
      openingDebit = parsed;
    }

    FocusScope.of(context).unfocus();
    setState(() => _saving = true);

    final existing = widget.existing;
    final customer = (existing ??
            CustomerData(
              id: 'CUST-${DateTime.now().millisecondsSinceEpoch}',
              name: name,
              phone: phone,
            ))
        .copyWith(
      name: name,
      phone: phone,
      email: email,
      address: address,
      tags: _tags.toList(growable: false),
    );

    try {
      var savedCustomer = customer;
      if (existing == null) {
        await store.addCustomer(customer);
        if (openingDebit > 0) {
          final rawNote = _debitNote.trim();
          savedCustomer = await store.recordDebtCharge(
                customerId: customer.id,
                amount: openingDebit,
                note: rawNote.isEmpty
                    ? (sw ? 'Deni la awali' : 'Opening debit')
                    : rawNote,
                recordedBy: store.currentUser?.name ?? store.profile.ownerName,
              ) ??
              customer;
        }
      } else {
        await store.updateCustomer(customer);
      }
      if (!mounted) return;
      showSqToast(
        context,
        _isEdit
            ? (sw ? 'Mteja amesasishwa' : 'Customer updated')
            : (sw ? 'Mteja amehifadhiwa' : 'Customer added'),
      );
      Navigator.of(context).pop<CustomerData>(savedCustomer);
    } catch (e) {
      if (mounted) showSqToast(context, e.toString(), isError: true);
    } finally {
      if (mounted) setState(() => _saving = false);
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
                ? (sw ? 'Hariri mteja' : 'Edit customer')
                : (sw ? 'Ongeza mteja' : 'Create customer'),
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
                          labelText: sw ? 'Jina kamili *' : 'Full name *',
                          hintText: sw ? 'mf. Amina Hassan' : 'e.g. Jane Doe',
                        ),
                      ),
                      const SizedBox(height: 14),
                      TextField(
                        controller: _phoneCtrl,
                        keyboardType: TextInputType.phone,
                        textInputAction: TextInputAction.done,
                        decoration: InputDecoration(
                          labelText: sw ? 'Namba ya simu *' : 'Phone number *',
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
                          : (sw ? 'Hifadhi mteja' : 'Save customer'),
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

/// Dedicated supporting screen for optional customer fields:
/// Email, Address, Groups & Tags, and Opening Debit balance.
class SquareCustomerMoreScreen extends StatefulWidget {
  const SquareCustomerMoreScreen({
    super.key,
    required this.initial,
    required this.isEdit,
  });

  final CustomerExtraDetails initial;
  final bool isEdit;

  @override
  State<SquareCustomerMoreScreen> createState() =>
      _SquareCustomerMoreScreenState();
}

class _SquareCustomerMoreScreenState extends State<SquareCustomerMoreScreen> {
  late final TextEditingController _emailCtrl;
  late final TextEditingController _addressCtrl;
  late final TextEditingController _debitAmountCtrl;
  late final TextEditingController _debitNoteCtrl;
  late Set<String> _tags;

  @override
  void initState() {
    super.initState();
    _emailCtrl = TextEditingController(text: widget.initial.email);
    _addressCtrl = TextEditingController(text: widget.initial.address);
    _debitAmountCtrl = TextEditingController(text: widget.initial.debitAmount);
    _debitNoteCtrl = TextEditingController(text: widget.initial.debitNote);
    _tags = Set<String>.from(widget.initial.tags);
  }

  @override
  void dispose() {
    _emailCtrl.dispose();
    _addressCtrl.dispose();
    _debitAmountCtrl.dispose();
    _debitNoteCtrl.dispose();
    super.dispose();
  }

  void _done() {
    Navigator.of(context).pop(
      CustomerExtraDetails(
        email: _emailCtrl.text.trim(),
        address: _addressCtrl.text.trim(),
        tags: _tags,
        debitAmount: _debitAmountCtrl.text.trim(),
        debitNote: _debitNoteCtrl.text.trim(),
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
                SqSectionHeader(
                  title: sw ? 'MAWASILIANO' : 'CONTACT',
                  subtleBackground: true,
                ),
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      TextField(
                        controller: _emailCtrl,
                        keyboardType: TextInputType.emailAddress,
                        decoration: InputDecoration(
                          labelText:
                              sw ? 'Barua pepe (hiari)' : 'Email (optional)',
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _addressCtrl,
                        maxLines: 2,
                        textCapitalization: TextCapitalization.sentences,
                        decoration: InputDecoration(
                          labelText:
                              sw ? 'Anwani (hiari)' : 'Address (optional)',
                        ),
                      ),
                    ],
                  ),
                ),
                SqSectionHeader(
                  title: sw ? 'LEBO ZA MTEJA' : 'GROUPS & TAGS',
                  subtleBackground: true,
                ),
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: kSquareCustomerTags.map((tag) {
                      final selected = _tags.contains(tag);
                      return SqFilterChip(
                        label: tag,
                        selected: selected,
                        onTap: () {
                          setState(() {
                            if (selected) {
                              _tags.remove(tag);
                            } else {
                              _tags.add(tag);
                            }
                          });
                        },
                      );
                    }).toList(),
                  ),
                ),
                if (!widget.isEdit) ...[
                  SqSectionHeader(
                    title: sw ? 'DENI LA AWALI (HIARI)' : 'OPENING DEBIT (OPTIONAL)',
                    subtleBackground: true,
                  ),
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          sw
                              ? 'Rekodi deni la mteja moja kwa moja bila kuunda mauzo.'
                              : 'Track an opening or standalone debit without a sale.',
                          style: SqText.rowSubtitle,
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: _debitAmountCtrl,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          decoration: InputDecoration(
                            labelText: sw ? 'Kiasi cha deni' : 'Debit amount',
                            prefixText:
                                currency.isNotEmpty ? '$currency ' : null,
                            hintText: '0',
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: _debitNoteCtrl,
                          textCapitalization: TextCapitalization.sentences,
                          decoration: InputDecoration(
                            labelText: sw
                                ? 'Maelezo ya deni (hiari)'
                                : 'Debit note (optional)',
                            hintText: sw
                                ? 'mf. Deni la zamani / Bidhaa kwa mkopo'
                                : 'e.g. Opening balance / Goods on credit',
                          ),
                        ),
                      ],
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
