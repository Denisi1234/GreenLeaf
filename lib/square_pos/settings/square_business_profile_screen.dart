import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';

import '../../service/pos_local_store.dart';
import '../../service/store_preferences.dart';
import '../../ui/widgets/app_image.dart';
import '../core/square_core.dart';
import '../more/square_online_store_screen.dart';

class BusinessContactTax {
  const BusinessContactTax({
    required this.email,
    required this.address,
    required this.taxId,
  });

  final String email;
  final String address;
  final String taxId;
}

class BusinessHours {
  const BusinessHours({
    required this.open24Hours,
    required this.weekdayOpen,
    required this.weekdayClose,
    required this.satOpen,
    required this.satClose,
    required this.sundaySchedule,
  });

  final bool open24Hours;
  final String weekdayOpen;
  final String weekdayClose;
  final String satOpen;
  final String satClose;
  final String sundaySchedule;
}

/// Clean, focused Business Profile editor:
/// Shows Logo, Store name, Owner, Phone, Business type, and Currency on the
/// main page while delegating Contact/Address/TIN and Opening Hours to
/// dedicated supporting screens.
class SquareBusinessProfileScreen extends StatefulWidget {
  const SquareBusinessProfileScreen({super.key});

  @override
  State<SquareBusinessProfileScreen> createState() =>
      _SquareBusinessProfileScreenState();
}

class _SquareBusinessProfileScreenState
    extends State<SquareBusinessProfileScreen> {
  late final TextEditingController _storeCtrl;
  late final TextEditingController _ownerCtrl;
  late final TextEditingController _phoneCtrl;
  late String _email;
  late String _address;
  late String _taxId;
  late String _weekdayOpen;
  late String _weekdayClose;
  late String _satOpen;
  late String _satClose;
  late String _sundaySchedule;
  late String _currencyCode;
  late String _businessType;
  late bool _open24Hours;
  String? _logoPath;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final store = context.read<PosLocalStore>();
    final prof = store.profile;
    _storeCtrl = TextEditingController(text: prof.storeName);
    _ownerCtrl = TextEditingController(text: prof.ownerName);
    _phoneCtrl = TextEditingController(text: prof.contactNumber);
    _email = prof.emailAddress;
    _address = prof.physicalAddress;
    _taxId = prof.taxId;
    _weekdayOpen = prof.weekdayOpen;
    _weekdayClose = prof.weekdayClose;
    _satOpen = prof.saturdayOpen;
    _satClose = prof.saturdayClose;
    _sundaySchedule = prof.sundaySchedule;
    _currencyCode = store.storePreferences.currencyCode;
    _businessType = store.businessPreset.id;
    _open24Hours = prof.open24Hours;
    _logoPath = prof.logoPath;
  }

  @override
  void dispose() {
    _storeCtrl.dispose();
    _ownerCtrl.dispose();
    _phoneCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickLogo() async {
    final picked = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      maxWidth: 600,
      imageQuality: 85,
    );
    if (picked == null || !mounted) return;
    try {
      final dir = await getApplicationDocumentsDirectory();
      final folder = Directory(p.join(dir.path, 'store_logos'));
      if (!await folder.exists()) await folder.create(recursive: true);
      final dest = p.join(
        folder.path,
        'logo_${DateTime.now().millisecondsSinceEpoch}${p.extension(picked.path)}',
      );
      await File(picked.path).copy(dest);
      if (mounted) setState(() => _logoPath = dest);
    } catch (_) {
      if (mounted) setState(() => _logoPath = picked.path);
    }
  }

  Future<void> _pickCurrency(bool sw) async {
    final picked = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: SqColors.surface,
      builder: (sheetCtx) => SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SqModalHeader(title: sw ? 'Chagua sarafu' : 'Currency'),
            for (var i = 0; i < StorePreferences.currencyOptions.length; i++)
              SqRow(
                title: StorePreferences.currencyOptions[i],
                trailing: _currencyCode == StorePreferences.currencyOptions[i]
                    ? Icon(SqIcons.check, size: 20, color: SqColors.ink)
                    : null,
                showDivider: i < StorePreferences.currencyOptions.length - 1,
                onTap: () => Navigator.of(sheetCtx)
                    .pop(StorePreferences.currencyOptions[i]),
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (picked != null && mounted) {
      setState(() => _currencyCode = picked);
    }
  }

  Future<void> _openContactTax() async {
    final res = await Navigator.of(context).push<BusinessContactTax>(
      MaterialPageRoute<BusinessContactTax>(
        builder: (_) => SquareBusinessContactTaxScreen(
          initial: BusinessContactTax(
            email: _email,
            address: _address,
            taxId: _taxId,
          ),
        ),
      ),
    );
    if (res != null && mounted) {
      setState(() {
        _email = res.email;
        _address = res.address;
        _taxId = res.taxId;
      });
    }
  }

  Future<void> _openHours() async {
    final res = await Navigator.of(context).push<BusinessHours>(
      MaterialPageRoute<BusinessHours>(
        builder: (_) => SquareBusinessHoursScreen(
          initial: BusinessHours(
            open24Hours: _open24Hours,
            weekdayOpen: _weekdayOpen,
            weekdayClose: _weekdayClose,
            satOpen: _satOpen,
            satClose: _satClose,
            sundaySchedule: _sundaySchedule,
          ),
        ),
      ),
    );
    if (res != null && mounted) {
      setState(() {
        _open24Hours = res.open24Hours;
        _weekdayOpen = res.weekdayOpen;
        _weekdayClose = res.weekdayClose;
        _satOpen = res.satOpen;
        _satClose = res.satClose;
        _sundaySchedule = res.sundaySchedule;
      });
    }
  }

  String _contactTaxSummary(bool sw) {
    final parts = <String>[];
    if (_address.trim().isNotEmpty) parts.add(_address.trim());
    if (_taxId.trim().isNotEmpty) parts.add('TIN ${_taxId.trim()}');
    if (_email.trim().isNotEmpty) parts.add(_email.trim());
    if (parts.isEmpty) {
      return sw ? 'Barua pepe, anwani na TIN' : 'Email, address & Tax ID';
    }
    return parts.join(' · ');
  }

  String _hoursSummary(bool sw) {
    if (_open24Hours) return sw ? 'Wazi masaa 24' : 'Open 24 hours';
    if (_weekdayOpen.trim().isNotEmpty && _weekdayClose.trim().isNotEmpty) {
      return '${sw ? 'J3–Ijumaa' : 'Mon–Fri'} $_weekdayOpen–$_weekdayClose';
    }
    return sw ? 'Weka saa za kufungua na kufunga' : 'Set daily opening hours';
  }

  Future<void> _save() async {
    if (_saving) return;
    final store = context.read<PosLocalStore>();
    final sw = store.languageCode == 'sw';
    final name = _storeCtrl.text.trim();
    if (name.isEmpty) {
      showSqToast(
        context,
        sw ? 'Weka jina la biashara' : 'Business name is required',
        isError: true,
      );
      return;
    }
    setState(() => _saving = true);
    try {
      final preset = BusinessTypeCatalog.byId(_businessType);
      if (store.businessPreset.id != preset.id) {
        await store.applyBusinessType(
          preset.id,
          syncFulfilmentDefaults: false,
        );
      }
      final next = store.profile.copyWith(
        storeName: name,
        ownerName: _ownerCtrl.text.trim(),
        contactNumber: _phoneCtrl.text.trim(),
        emailAddress: _email.trim(),
        physicalAddress: _address.trim(),
        taxId: _taxId.trim(),
        weekdayOpen: _weekdayOpen.trim(),
        weekdayClose: _weekdayClose.trim(),
        saturdayOpen: _satOpen.trim(),
        saturdayClose: _satClose.trim(),
        sundaySchedule: _sundaySchedule.trim(),
        open24Hours: _open24Hours,
        logoPath: _logoPath,
        clearLogoPath: _logoPath == null,
        currencyCode: _currencyCode,
        businessType: preset.id,
        businessCategory: preset.labelEn,
      );
      await store.updateProfile(next);
      if (!mounted) return;
      showSqToast(
        context,
        sw ? 'Taarifa za biashara zimehifadhiwa' : 'Business profile saved',
      );
      Navigator.of(context).pop();
    } catch (e) {
      if (mounted) showSqToast(context, e.toString(), isError: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    SqThemeScope.watch(context);
    final sw = context.select<PosLocalStore, bool>((s) => s.languageCode == 'sw');
    final preset = BusinessTypeCatalog.byId(_businessType);

    return Scaffold(
      backgroundColor: SqColors.canvas,
      body: Column(
        children: [
          SqModalHeader(
            title: sw ? 'Taarifa za biashara' : 'Business Profile',
            useBack: true,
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
                      Row(
                        children: [
                          GestureDetector(
                            onTap: _pickLogo,
                            child: ListenableBuilder(
                              listenable: _storeCtrl,
                              builder: (context, _) {
                                final previewName = _storeCtrl.text.trim().isEmpty
                                    ? 'St'
                                    : _storeCtrl.text.trim();
                                return ClipRRect(
                                  borderRadius:
                                      BorderRadius.circular(SqRadius.md),
                                  child: _logoPath != null &&
                                          _logoPath!.trim().isNotEmpty
                                      ? Image(
                                          image: appImageProvider(
                                              context, _logoPath!),
                                          width: 56,
                                          height: 56,
                                          fit: BoxFit.cover,
                                          errorBuilder: (_, __, ___) =>
                                              SqMonogram(
                                            name: previewName,
                                            size: 56,
                                            colored: true,
                                          ),
                                        )
                                      : SqMonogram(
                                          name: previewName,
                                          size: 56,
                                          colored: true,
                                        ),
                                );
                              },
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                SqSecondaryPillButton(
                                  height: 36,
                                  label: sw ? 'Badili nembo' : 'Change logo',
                                  onPressed: _pickLogo,
                                ),
                                if (_logoPath != null &&
                                    _logoPath!.trim().isNotEmpty)
                                  SqSecondaryPillButton(
                                    height: 36,
                                    label: sw ? 'Ondoa' : 'Remove',
                                    destructive: true,
                                    onPressed: () =>
                                        setState(() => _logoPath = null),
                                  ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      TextField(
                        controller: _storeCtrl,
                        textCapitalization: TextCapitalization.words,
                        textInputAction: TextInputAction.next,
                        decoration: InputDecoration(
                          labelText: sw ? 'Jina la duka *' : 'Business name *',
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _ownerCtrl,
                        textCapitalization: TextCapitalization.words,
                        textInputAction: TextInputAction.next,
                        decoration: InputDecoration(
                          labelText: sw ? 'Mmiliki / Meneja' : 'Owner / Manager',
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _phoneCtrl,
                        keyboardType: TextInputType.phone,
                        textInputAction: TextInputAction.done,
                        decoration: InputDecoration(
                          labelText: sw ? 'Namba ya simu' : 'Phone number',
                        ),
                      ),
                    ],
                  ),
                ),
                Divider(height: 1, thickness: 1, color: SqColors.hairline),
                SqRow(
                  leading: Icon(preset.icon, size: 20, color: SqColors.ink),
                  title: sw ? 'Aina ya biashara' : 'Business type',
                  subtitle: preset.label(sw),
                  showChevron: true,
                  onTap: () async {
                    final picked = await showBusinessTypePickerSheet(
                      context,
                      selectedId: _businessType,
                    );
                    if (picked != null && mounted) {
                      setState(() => _businessType = picked.id);
                    }
                  },
                ),
                SqRow(
                  leading: Icon(
                    Icons.payments_outlined,
                    size: 20,
                    color: SqColors.ink,
                  ),
                  title: sw ? 'Sarafu' : 'Currency',
                  trailing: Text(_currencyCode, style: SqText.rowSubtitle),
                  showChevron: true,
                  onTap: () => _pickCurrency(sw),
                ),
                SqRow(
                  leading: Icon(
                    Icons.location_on_outlined,
                    size: 20,
                    color: SqColors.ink,
                  ),
                  title: sw
                      ? 'Mawasiliano, anwani na kodi'
                      : 'Contact, address & tax',
                  subtitle: _contactTaxSummary(sw),
                  showChevron: true,
                  onTap: _openContactTax,
                ),
                SqRow(
                  leading: Icon(
                    Icons.schedule_outlined,
                    size: 20,
                    color: SqColors.ink,
                  ),
                  title: sw ? 'Saa za kazi' : 'Opening hours',
                  subtitle: _hoursSummary(sw),
                  showChevron: true,
                  showDivider: false,
                  onTap: _openHours,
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
                      : (sw ? 'Hifadhi taarifa' : 'Save profile'),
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

/// Supporting screen for Business Profile: Email, Physical address & Tax ID.
class SquareBusinessContactTaxScreen extends StatefulWidget {
  const SquareBusinessContactTaxScreen({super.key, required this.initial});

  final BusinessContactTax initial;

  @override
  State<SquareBusinessContactTaxScreen> createState() =>
      _SquareBusinessContactTaxScreenState();
}

class _SquareBusinessContactTaxScreenState
    extends State<SquareBusinessContactTaxScreen> {
  late final TextEditingController _emailCtrl;
  late final TextEditingController _addressCtrl;
  late final TextEditingController _taxCtrl;

  @override
  void initState() {
    super.initState();
    _emailCtrl = TextEditingController(text: widget.initial.email);
    _addressCtrl = TextEditingController(text: widget.initial.address);
    _taxCtrl = TextEditingController(text: widget.initial.taxId);
  }

  @override
  void dispose() {
    _emailCtrl.dispose();
    _addressCtrl.dispose();
    _taxCtrl.dispose();
    super.dispose();
  }

  void _done() {
    Navigator.of(context).pop(
      BusinessContactTax(
        email: _emailCtrl.text.trim(),
        address: _addressCtrl.text.trim(),
        taxId: _taxCtrl.text.trim(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    SqThemeScope.watch(context);
    final sw = context.select<PosLocalStore, bool>((s) => s.languageCode == 'sw');

    return Scaffold(
      backgroundColor: SqColors.canvas,
      body: Column(
        children: [
          SqModalHeader(
            title: sw ? 'Anwani na kodi' : 'Contact, address & tax',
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
                    labelText: sw ? 'Barua pepe' : 'Email address',
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _addressCtrl,
                  maxLines: 2,
                  decoration: InputDecoration(
                    labelText: sw ? 'Anwani / Mahali' : 'Physical address',
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _taxCtrl,
                  decoration: InputDecoration(
                    labelText: sw ? 'TIN / Namba ya kodi' : 'Tax ID / TIN',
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

/// Supporting screen for Business Profile: Store opening hours.
class SquareBusinessHoursScreen extends StatefulWidget {
  const SquareBusinessHoursScreen({super.key, required this.initial});

  final BusinessHours initial;

  @override
  State<SquareBusinessHoursScreen> createState() =>
      _SquareBusinessHoursScreenState();
}

class _SquareBusinessHoursScreenState extends State<SquareBusinessHoursScreen> {
  late bool _open24Hours;
  late final TextEditingController _weekdayOpenCtrl;
  late final TextEditingController _weekdayCloseCtrl;
  late final TextEditingController _satOpenCtrl;
  late final TextEditingController _satCloseCtrl;
  late final TextEditingController _sunCtrl;

  @override
  void initState() {
    super.initState();
    _open24Hours = widget.initial.open24Hours;
    _weekdayOpenCtrl = TextEditingController(text: widget.initial.weekdayOpen);
    _weekdayCloseCtrl =
        TextEditingController(text: widget.initial.weekdayClose);
    _satOpenCtrl = TextEditingController(text: widget.initial.satOpen);
    _satCloseCtrl = TextEditingController(text: widget.initial.satClose);
    _sunCtrl = TextEditingController(text: widget.initial.sundaySchedule);
  }

  @override
  void dispose() {
    _weekdayOpenCtrl.dispose();
    _weekdayCloseCtrl.dispose();
    _satOpenCtrl.dispose();
    _satCloseCtrl.dispose();
    _sunCtrl.dispose();
    super.dispose();
  }

  void _done() {
    Navigator.of(context).pop(
      BusinessHours(
        open24Hours: _open24Hours,
        weekdayOpen: _weekdayOpenCtrl.text.trim(),
        weekdayClose: _weekdayCloseCtrl.text.trim(),
        satOpen: _satOpenCtrl.text.trim(),
        satClose: _satCloseCtrl.text.trim(),
        sundaySchedule: _sunCtrl.text.trim(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    SqThemeScope.watch(context);
    final sw = context.select<PosLocalStore, bool>((s) => s.languageCode == 'sw');

    return Scaffold(
      backgroundColor: SqColors.canvas,
      body: Column(
        children: [
          SqModalHeader(
            title: sw ? 'Saa za kazi' : 'Opening hours',
            useBack: true,
            actionLabel: sw ? 'Tayari' : 'Done',
            onAction: _done,
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.only(bottom: 24),
              children: [
                SqSwitchRow(
                  title: sw ? 'Wazi masaa 24' : 'Open 24 hours',
                  value: _open24Hours,
                  showDivider: !_open24Hours,
                  onChanged: (v) => setState(() => _open24Hours = v),
                ),
                if (!_open24Hours)
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: _weekdayOpenCtrl,
                                decoration: InputDecoration(
                                  labelText: sw
                                      ? 'J3–Ijumaa (Fungua)'
                                      : 'Mon–Fri Open',
                                  hintText: '08:00',
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: TextField(
                                controller: _weekdayCloseCtrl,
                                decoration: InputDecoration(
                                  labelText: sw
                                      ? 'J3–Ijumaa (Funga)'
                                      : 'Mon–Fri Close',
                                  hintText: '20:00',
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: _satOpenCtrl,
                                decoration: InputDecoration(
                                  labelText: sw
                                      ? 'Jumamosi (Fungua)'
                                      : 'Saturday Open',
                                  hintText: '09:00',
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: TextField(
                                controller: _satCloseCtrl,
                                decoration: InputDecoration(
                                  labelText: sw
                                      ? 'Jumamosi (Funga)'
                                      : 'Saturday Close',
                                  hintText: '18:00',
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: _sunCtrl,
                          decoration: InputDecoration(
                            labelText: sw
                                ? 'Ratiba ya Jumapili'
                                : 'Sunday schedule',
                            hintText: sw
                                ? 'Imefungwa au 10:00–16:00'
                                : 'Closed or 10:00–16:00',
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
                  label: sw ? 'Tumia saa hizi' : 'Apply hours',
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
