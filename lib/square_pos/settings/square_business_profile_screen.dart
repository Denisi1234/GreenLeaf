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

/// Brand-new 100% Square POS Mobile Business Profile editor.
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
  late final TextEditingController _emailCtrl;
  late final TextEditingController _addressCtrl;
  late final TextEditingController _taxCtrl;
  late final TextEditingController _weekdayOpenCtrl;
  late final TextEditingController _weekdayCloseCtrl;
  late final TextEditingController _satOpenCtrl;
  late final TextEditingController _satCloseCtrl;
  late final TextEditingController _sunCtrl;
  late String _currencyCode;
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
    _emailCtrl = TextEditingController(text: prof.emailAddress);
    _addressCtrl = TextEditingController(text: prof.physicalAddress);
    _taxCtrl = TextEditingController(text: prof.taxId);
    _weekdayOpenCtrl = TextEditingController(text: prof.weekdayOpen);
    _weekdayCloseCtrl = TextEditingController(text: prof.weekdayClose);
    _satOpenCtrl = TextEditingController(text: prof.saturdayOpen);
    _satCloseCtrl = TextEditingController(text: prof.saturdayClose);
    _sunCtrl = TextEditingController(text: prof.sundaySchedule);
    _currencyCode = store.storePreferences.currencyCode;
    _open24Hours = prof.open24Hours;
    _logoPath = prof.logoPath;
  }

  @override
  void dispose() {
    _storeCtrl.dispose();
    _ownerCtrl.dispose();
    _phoneCtrl.dispose();
    _emailCtrl.dispose();
    _addressCtrl.dispose();
    _taxCtrl.dispose();
    _weekdayOpenCtrl.dispose();
    _weekdayCloseCtrl.dispose();
    _satOpenCtrl.dispose();
    _satCloseCtrl.dispose();
    _sunCtrl.dispose();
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
      final next = store.profile.copyWith(
        storeName: name,
        ownerName: _ownerCtrl.text.trim(),
        contactNumber: _phoneCtrl.text.trim(),
        emailAddress: _emailCtrl.text.trim(),
        physicalAddress: _addressCtrl.text.trim(),
        taxId: _taxCtrl.text.trim(),
        weekdayOpen: _weekdayOpenCtrl.text.trim(),
        weekdayClose: _weekdayCloseCtrl.text.trim(),
        saturdayOpen: _satOpenCtrl.text.trim(),
        saturdayClose: _satCloseCtrl.text.trim(),
        sundaySchedule: _sunCtrl.text.trim(),
        open24Hours: _open24Hours,
        logoPath: _logoPath,
        clearLogoPath: _logoPath == null,
        currencyCode: _currencyCode,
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
    final previewName =
        _storeCtrl.text.trim().isEmpty ? 'St' : _storeCtrl.text.trim();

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
              padding: const EdgeInsets.only(bottom: 32),
              children: [
                Container(
                  color: SqColors.canvas,
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(sw ? 'NEMBO NA JINA' : 'IDENTITY',
                          style: SqText.sectionLabel),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          GestureDetector(
                            onTap: _pickLogo,
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(SqRadius.md),
                              child: _logoPath != null &&
                                      _logoPath!.trim().isNotEmpty
                                  ? Image(
                                      image:
                                          appImageProvider(context, _logoPath!),
                                      width: 58,
                                      height: 58,
                                      fit: BoxFit.cover,
                                      errorBuilder: (_, __, ___) => SqMonogram(
                                        name: previewName,
                                        size: 58,
                                        colored: true,
                                      ),
                                    )
                                  : SqMonogram(
                                      name: previewName,
                                      size: 58,
                                      colored: true,
                                    ),
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                SqSecondaryPillButton(
                                  height: 38,
                                  label: sw ? 'Badili nembo' : 'Change logo',
                                  onPressed: _pickLogo,
                                ),
                                if (_logoPath != null &&
                                    _logoPath!.trim().isNotEmpty)
                                  SqSecondaryPillButton(
                                    height: 38,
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
                        onChanged: (_) => setState(() {}),
                        decoration: InputDecoration(
                          labelText: sw ? 'Jina la duka *' : 'Business name *',
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _ownerCtrl,
                        decoration: InputDecoration(
                          labelText: sw ? 'Mmiliki / Meneja' : 'Owner / Manager',
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                Container(
                  color: SqColors.canvas,
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(sw ? 'MAWASILIANO NA KODI' : 'CONTACT & TAX',
                          style: SqText.sectionLabel),
                      const SizedBox(height: 14),
                      TextField(
                        controller: _phoneCtrl,
                        keyboardType: TextInputType.phone,
                        decoration: InputDecoration(
                          labelText: sw ? 'Namba ya simu' : 'Phone number',
                        ),
                      ),
                      const SizedBox(height: 12),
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
                      const SizedBox(height: 16),
                      Text(sw ? 'SARAFU' : 'CURRENCY',
                          style: SqText.sectionLabel),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final cur in StorePreferences.currencyOptions)
                            SqFilterChip(
                              label: cur,
                              selected: _currencyCode == cur,
                              onTap: () => setState(() => _currencyCode = cur),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                Container(
                  color: SqColors.canvas,
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(sw ? 'SAA ZA KAZI' : 'BUSINESS HOURS',
                          style: SqText.sectionLabel),
                      SwitchListTile.adaptive(
                        contentPadding: EdgeInsets.zero,
                        title: Text(
                          sw ? 'Wazi masaa 24' : 'Open 24 hours',
                          style: SqText.rowTitle,
                        ),
                        value: _open24Hours,
                        onChanged: (v) => setState(() => _open24Hours = v),
                      ),
                      if (!_open24Hours) ...[
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: _weekdayOpenCtrl,
                                decoration: InputDecoration(
                                  labelText: sw ? 'J3–Ijumaa (Fungua)' : 'Mon–Fri Open',
                                  hintText: '08:00',
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: TextField(
                                controller: _weekdayCloseCtrl,
                                decoration: InputDecoration(
                                  labelText: sw ? 'J3–Ijumaa (Funga)' : 'Mon–Fri Close',
                                  hintText: '20:00',
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: _satOpenCtrl,
                                decoration: InputDecoration(
                                  labelText: sw ? 'Jumamosi (Fungua)' : 'Saturday Open',
                                  hintText: '09:00',
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: TextField(
                                controller: _satCloseCtrl,
                                decoration: InputDecoration(
                                  labelText: sw ? 'Jumamosi (Funga)' : 'Saturday Close',
                                  hintText: '18:00',
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        TextField(
                          controller: _sunCtrl,
                          decoration: InputDecoration(
                            labelText: sw ? 'Ratiba ya Jumapili' : 'Sunday schedule',
                            hintText: sw ? 'Imefungwa au 10:00–16:00' : 'Closed or 10:00–16:00',
                          ),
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
    );
  }
}
