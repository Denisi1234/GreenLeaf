import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../service/pos_local_store.dart';
import '../../ui/models/customer_data.dart';
import '../core/square_core.dart';

const List<String> kSquareCustomerTags = <String>[
  'VIP',
  'Wholesale',
  'Retail',
  'Credit',
];

/// Brand-new 100% Square POS Mobile Create / Edit Customer screen.
/// Returns the saved [CustomerData] on pop.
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
  late final TextEditingController _emailCtrl;
  late final TextEditingController _addressCtrl;
  late final TextEditingController _debitAmountCtrl;
  late final TextEditingController _debitNoteCtrl;
  late Set<String> _tags;
  bool _saving = false;

  bool get _isEdit => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final c = widget.existing;
    _nameCtrl = TextEditingController(text: c?.name ?? '');
    _phoneCtrl = TextEditingController(text: c?.phone ?? '');
    _emailCtrl = TextEditingController(text: c?.email ?? '');
    _addressCtrl = TextEditingController(text: c?.address ?? '');
    _debitAmountCtrl = TextEditingController();
    _debitNoteCtrl = TextEditingController();
    _tags = <String>{...?c?.tags};
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _emailCtrl.dispose();
    _addressCtrl.dispose();
    _debitAmountCtrl.dispose();
    _debitNoteCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    final store = context.read<PosLocalStore>();
    final sw = store.languageCode == 'sw';

    final name = _nameCtrl.text.trim();
    final phone = _phoneCtrl.text.trim();
    final email = _emailCtrl.text.trim();
    final address = _addressCtrl.text.trim();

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
    final rawDebit = _debitAmountCtrl.text.trim().replaceAll(',', '');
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
          final rawNote = _debitNoteCtrl.text.trim();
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
              padding: const EdgeInsets.only(bottom: 32),
              children: [
                Container(
                  color: SqColors.canvas,
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        sw ? 'TAARIFA ZA MTEJA' : 'CUSTOMER DETAILS',
                        style: SqText.sectionLabel,
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _nameCtrl,
                        textCapitalization: TextCapitalization.words,
                        decoration: InputDecoration(
                          labelText: sw ? 'Jina kamili *' : 'Full name *',
                          hintText: sw ? 'mf. Amina Hassan' : 'e.g. Jane Doe',
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _phoneCtrl,
                        keyboardType: TextInputType.phone,
                        decoration: InputDecoration(
                          labelText: sw ? 'Namba ya simu *' : 'Phone number *',
                          hintText: '+255 7XX XXX XXX',
                        ),
                      ),
                      const SizedBox(height: 12),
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
                const SizedBox(height: 12),
                Container(
                  color: SqColors.canvas,
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        sw ? 'LEBO ZA MTEJA' : 'GROUPS & TAGS',
                        style: SqText.sectionLabel,
                      ),
                      const SizedBox(height: 12),
                      Wrap(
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
                    ],
                  ),
                ),
                if (!_isEdit) ...[
                  const SizedBox(height: 12),
                  Container(
                    color: SqColors.canvas,
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          sw ? 'REKODI YA DENI (HIARI)' : 'DEBIT TRACKING (OPTIONAL)',
                          style: SqText.sectionLabel,
                        ),
                        const SizedBox(height: 4),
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
        ],
      ),
    );
  }
}
