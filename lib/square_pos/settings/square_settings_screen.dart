import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../service/pos_local_store.dart';
import '../../service/store_preferences.dart';
import '../core/square_core.dart';
import 'square_activity_log_screen.dart';
import 'square_business_profile_screen.dart';
import 'square_change_password_screen.dart';
import 'square_data_settings_screen.dart';
import 'square_locations_screen.dart';
import 'square_receipt_settings_screen.dart';
import 'square_tax_settings_screen.dart';

/// Square POS Mobile Settings screen — flat monochrome sections, zero bloat.
class SquareSettingsScreen extends StatelessWidget {
  const SquareSettingsScreen({super.key});

  void _push(BuildContext context, Widget page) {
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
  }

  Future<void> _pickTheme(BuildContext context, PosLocalStore store) async {
    final sw = store.languageCode == 'sw';
    final current = SqPalettes.normalizeMode(store.storePreferences.appTheme);
    final options = <({String id, String label})>[
      (id: 'light', label: sw ? 'Mwanga' : 'Light'),
      (id: 'dark', label: sw ? 'Giza' : 'Dark'),
      (id: 'system', label: sw ? 'Mfumo wa simu' : 'System'),
    ];
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: SqColors.surface,
      builder: (sheetCtx) => SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SqModalHeader(title: sw ? 'Muonekano' : 'Appearance'),
            for (var i = 0; i < options.length; i++)
              SqRow(
                title: options[i].label,
                showDivider: i < options.length - 1,
                trailing: current == options[i].id
                    ? Icon(SqIcons.check, size: 20, color: SqColors.ink)
                    : null,
                onTap: () {
                  final brightness = MediaQuery.platformBrightnessOf(sheetCtx);
                  SqColors.setActivePalette(
                    SqPalettes.resolve(options[i].id, brightness),
                  );
                  unawaited(store.setAppTheme(options[i].id));
                  Navigator.of(sheetCtx).pop();
                },
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  Future<void> _pickLanguage(BuildContext context, PosLocalStore store) async {
    final sw = store.languageCode == 'sw';
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: SqColors.surface,
      builder: (ctx) => SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SqModalHeader(title: sw ? 'Lugha' : 'Language'),
            SqRow(
              title: 'English',
              trailing: store.languageCode == 'en'
                  ? Icon(SqIcons.check, size: 20, color: SqColors.ink)
                  : null,
              onTap: () async {
                await store.setLanguageCode('en');
                if (ctx.mounted) Navigator.of(ctx).pop();
              },
            ),
            SqRow(
              title: 'Kiswahili',
              showDivider: false,
              trailing: store.languageCode == 'sw'
                  ? Icon(SqIcons.check, size: 20, color: SqColors.ink)
                  : null,
              onTap: () async {
                await store.setLanguageCode('sw');
                if (ctx.mounted) Navigator.of(ctx).pop();
              },
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  Future<void> _editLowStockThreshold(
    BuildContext context,
    PosLocalStore store,
  ) async {
    final sw = store.languageCode == 'sw';
    final ctrl = TextEditingController(
      text: '${store.storePreferences.lowStockThreshold}',
    );
    final saved = await showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      backgroundColor: SqColors.surface,
      builder: (ctx) => SqSheetScope(
        disposables: [ctrl],
        builder: (ctx) => Padding(
          padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SqModalHeader(
                  title: sw ? 'Tahadhari ya stoo ndogo' : 'Low stock alert',
                  actionLabel: sw ? 'Hifadhi' : 'Save',
                  onAction: () {
                    final n = int.tryParse(ctrl.text.trim());
                    if (n != null && n >= 0) Navigator.of(ctx).pop(n);
                  },
                ),
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: TextField(
                    controller: ctrl,
                    autofocus: true,
                    keyboardType: TextInputType.number,
                    style: SqText.rowAmount,
                    decoration: InputDecoration(
                      labelText: sw
                          ? 'Onya stoo ikiwa chini au sawa na'
                          : 'Alert when stock is at or below',
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (saved != null && context.mounted) {
      await store.setStorePreferences(
        store.storePreferences.copyWith(lowStockThreshold: saved),
      );
      if (context.mounted) {
        showSqToast(
          context,
          sw ? 'Tahadhari imesasishwa ($saved)' : 'Low stock alert set to $saved',
        );
      }
    }
  }

  Future<void> _editRegisterName(
    BuildContext context,
    PosLocalStore store,
  ) async {
    final sw = store.languageCode == 'sw';
    final ctrl = TextEditingController(
      text: store.storePreferences.defaultRegisterName,
    );
    final saved = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: SqColors.surface,
      builder: (sheetCtx) => SqSheetScope(
        disposables: [ctrl],
        builder: (sheetCtx) => Padding(
          padding:
              EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(sheetCtx).bottom),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SqModalHeader(
                  title: sw ? 'Jina la rejista' : 'Default register',
                  actionLabel: sw ? 'Hifadhi' : 'Save',
                  onAction: () {
                    final v = ctrl.text.trim();
                    if (v.isNotEmpty) Navigator.of(sheetCtx).pop(v);
                  },
                ),
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: TextField(
                    controller: ctrl,
                    autofocus: true,
                    textCapitalization: TextCapitalization.words,
                    decoration: InputDecoration(
                      labelText:
                          sw ? 'Jina la rejista' : 'Register / terminal name',
                      hintText: 'Register 1',
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (saved != null && context.mounted) {
      await store.setStorePreferences(
        store.storePreferences.copyWith(defaultRegisterName: saved),
      );
      if (context.mounted) {
        showSqToast(
          context,
          sw ? 'Rejista imesasishwa ($saved)' : 'Register set to $saved',
        );
      }
    }
  }

  Future<void> _pickOption(
    BuildContext context, {
    required String title,
    required List<({String id, String label})> options,
    required String current,
    required Future<void> Function(String) onPicked,
  }) async {
    await showModalBottomSheet<void>(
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
                title: options[i].label,
                showDivider: i < options.length - 1,
                trailing: current == options[i].id
                    ? Icon(SqIcons.check, size: 20, color: SqColors.ink)
                    : null,
                onTap: () async {
                  await onPicked(options[i].id);
                  if (sheetCtx.mounted) Navigator.of(sheetCtx).pop();
                },
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  Widget _val(String text) => Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: SqText.rowSubtitle,
      );

  @override
  Widget build(BuildContext context) {
    SqThemeScope.watch(context);
    final store = context.watch<PosLocalStore>();
    final sw = store.languageCode == 'sw';
    final prefs = store.storePreferences;
    final tax = store.taxSettings;
    final canManage = store.hasPermission('System Settings');

    return Scaffold(
      backgroundColor: SqColors.canvas,
      body: Column(
        children: [
          SqTopBar(
            title: sw ? 'Mipangilio' : 'Settings',
            showBack: true,
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.only(bottom: 32),
              children: [
                // 1. CHECKOUT & HARDWARE
                SqSectionHeader(
                  title: sw ? 'MAUZO NA VIFAA' : 'CHECKOUT & HARDWARE',
                  subtleBackground: true,
                ),
                if (canManage) ...[
                  SqRow(
                    leading: Icon(SqIcons.print, size: 20, color: SqColors.ink),
                    title: sw ? 'Risiti na Printa' : 'Receipts & Printer',
                    subtitle: prefs.thermalPrinterName.isNotEmpty
                        ? prefs.thermalPrinterName
                        : '${prefs.thermalPaperWidthMm}mm',
                    showChevron: true,
                    onTap: () =>
                        _push(context, const SquareReceiptSettingsScreen()),
                  ),
                  SqRow(
                    leading:
                        Icon(SqIcons.discount, size: 20, color: SqColors.ink),
                    title: sw ? 'Kodi (Taxes)' : 'Taxes',
                    trailing: _val(
                      tax.enabled
                          ? '${tax.taxLabel} ${tax.ratePercent.toStringAsFixed(0)}%'
                          : (sw ? 'Imezimwa' : 'Off'),
                    ),
                    showChevron: true,
                    onTap: () =>
                        _push(context, const SquareTaxSettingsScreen()),
                  ),
                  SqRow(
                    leading:
                        Icon(SqIcons.register, size: 20, color: SqColors.ink),
                    title: sw ? 'Jina la rejista' : 'Default register',
                    trailing: _val(prefs.defaultRegisterName),
                    showChevron: true,
                    onTap: () => _editRegisterName(context, store),
                  ),
                ],
                SqRow(
                  leading:
                      Icon(SqIcons.checkout, size: 20, color: SqColors.ink),
                  title: sw
                      ? 'Ukurasa wa mwanzo wa mauzo'
                      : 'Default checkout view',
                  trailing: _val(switch (prefs.defaultCheckoutMode) {
                    'keypad' => sw ? 'Kikokotoo' : 'Keypad',
                    'favorites' => sw ? 'Vipendwa' : 'Favorites',
                    _ => sw ? 'Orodha' : 'Library',
                  }),
                  showChevron: true,
                  onTap: () => _pickOption(
                    context,
                    title: sw ? 'Ukurasa wa mauzo' : 'Default checkout view',
                    current: prefs.defaultCheckoutMode,
                    options: [
                      (id: 'library', label: sw ? 'Orodha' : 'Library'),
                      (id: 'keypad', label: sw ? 'Kikokotoo' : 'Keypad'),
                      (id: 'favorites', label: sw ? 'Vipendwa' : 'Favorites'),
                    ],
                    onPicked: (v) => store.setDefaultCheckoutMode(v),
                  ),
                ),
                SqRow(
                  leading: Icon(SqIcons.items, size: 20, color: SqColors.ink),
                  title:
                      sw ? 'Tahadhari ya stoo ndogo' : 'Low stock threshold',
                  trailing: _val('≤ ${prefs.lowStockThreshold}'),
                  showChevron: canManage,
                  onTap: canManage
                      ? () => _editLowStockThreshold(context, store)
                      : null,
                ),
                if (canManage)
                  SqSwitchRow(
                    title: sw
                        ? 'Lazimisha zamu wazi kabla ya kuuza'
                        : 'Require open shift for sales',
                    value: prefs.requireOpenShiftForSales,
                    showDivider: false,
                    onChanged: (v) => store.setStorePreferences(
                      prefs.copyWith(requireOpenShiftForSales: v),
                    ),
                  ),

                // 2. BUSINESS
                if (canManage) ...[
                  SqSectionHeader(
                    title: sw ? 'BIASHARA' : 'BUSINESS',
                    subtleBackground: true,
                  ),
                  SqRow(
                    leading: Icon(SqIcons.store, size: 20, color: SqColors.ink),
                    title: sw ? 'Taarifa za biashara' : 'Business Profile',
                    subtitle: store.profile.storeName.isNotEmpty
                        ? '${store.profile.storeName} · ${store.profile.currency}'
                        : store.profile.currency,
                    showChevron: true,
                    onTap: () =>
                        _push(context, const SquareBusinessProfileScreen()),
                  ),
                  SqRow(
                    leading: Icon(Icons.location_on_outlined,
                        size: 20, color: SqColors.ink),
                    title: sw ? 'Maduka / Matawi' : 'Locations',
                    subtitle: store.activeStoreName,
                    trailing: _val('${store.stores.length}'),
                    showChevron: true,
                    onTap: () => _push(context, const SquareLocationsScreen()),
                  ),
                  SqSwitchRow(
                    title: sw
                        ? 'Washa uhasibu wa kina'
                        : 'Double-entry accounting',
                    subtitle: sw
                        ? 'Huonyesha Uhasibu kwenye menyu ya Zaidi'
                        : 'Show Accounting tools in More',
                    value: prefs.enableAdvancedAccounting,
                    showDivider: false,
                    onChanged: (v) => store.setStorePreferences(
                      prefs.copyWith(enableAdvancedAccounting: v),
                    ),
                  ),
                ],

                // 3. GENERAL & SECURITY
                SqSectionHeader(
                  title: sw ? 'JUMLA NA USALAMA' : 'GENERAL & SECURITY',
                  subtleBackground: true,
                ),
                SqRow(
                  leading: Icon(Icons.contrast_rounded,
                      size: 20, color: SqColors.ink),
                  title: sw ? 'Muonekano' : 'Appearance',
                  trailing: _val(SqPalettes.labelFor(prefs.appTheme, sw: sw)),
                  showChevron: true,
                  onTap: () => _pickTheme(context, store),
                ),
                SqRow(
                  leading: Icon(Icons.language_rounded,
                      size: 20, color: SqColors.ink),
                  title: sw ? 'Lugha' : 'Language',
                  trailing: _val(sw ? 'Kiswahili' : 'English'),
                  showChevron: true,
                  onTap: () => _pickLanguage(context, store),
                ),
                if (canManage) ...[
                  SqRow(
                    leading:
                        Icon(SqIcons.calendar, size: 20, color: SqColors.ink),
                    title: sw ? 'Muundo wa tarehe' : 'Date format',
                    trailing: _val(prefs.dateFormat),
                    showChevron: true,
                    onTap: () => _pickOption(
                      context,
                      title: sw ? 'Muundo wa tarehe' : 'Date format',
                      current: prefs.dateFormat,
                      options: [
                        for (final f in StorePreferences.dateFormatOptions)
                          (id: f, label: f),
                      ],
                      onPicked: (v) => store.setStorePreferences(
                        prefs.copyWith(dateFormat: v),
                      ),
                    ),
                  ),
                  SqRow(
                    leading: Icon(Icons.schedule_rounded,
                        size: 20, color: SqColors.ink),
                    title: sw ? 'Muundo wa saa' : 'Time format',
                    trailing: _val(prefs.uses24HourTime ? '24h' : '12h'),
                    showChevron: true,
                    onTap: () => _pickOption(
                      context,
                      title: sw ? 'Muundo wa saa' : 'Time format',
                      current: prefs.timeFormat,
                      options: const [
                        (id: '12h', label: '12-hour (2:30 PM)'),
                        (id: '24h', label: '24-hour (14:30)'),
                      ],
                      onPicked: (v) => store.setStorePreferences(
                        prefs.copyWith(timeFormat: v),
                      ),
                    ),
                  ),
                  SqRow(
                    leading:
                        Icon(Icons.sync_rounded, size: 20, color: SqColors.ink),
                    title: sw ? 'Data na ripoti' : 'Data & reports',
                    showChevron: true,
                    onTap: () =>
                        _push(context, const SquareDataSettingsScreen()),
                  ),
                ],
                SqRow(
                  leading: Icon(SqIcons.lock, size: 20, color: SqColors.ink),
                  title: sw ? 'Badili nenosiri' : 'Change Password',
                  showChevron: true,
                  onTap: () =>
                      _push(context, const SquareChangePasswordScreen()),
                ),
                if (store.hasPermission('View Reports'))
                  SqRow(
                    leading: Icon(Icons.history_rounded,
                        size: 20, color: SqColors.ink),
                    title: sw ? 'Kumbukumbu za mfumo' : 'Audit Trail',
                    showDivider: false,
                    showChevron: true,
                    onTap: () =>
                        _push(context, const SquareActivityLogScreen()),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
