import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../service/pos_local_store.dart';
import '../core/square_core.dart';
import 'square_settings_helpers.dart';

/// Register, checkout view, stock alert, and accounting settings.
class SquareRegisterSettingsScreen extends StatelessWidget {
  const SquareRegisterSettingsScreen({super.key});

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
          sw
              ? 'Tahadhari imesasishwa ($saved)'
              : 'Low stock alert set to $saved',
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
          padding: EdgeInsets.only(
            bottom: MediaQuery.viewInsetsOf(sheetCtx).bottom,
          ),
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

  @override
  Widget build(BuildContext context) {
    SqThemeScope.watch(context);
    final store = context.watch<PosLocalStore>();
    final sw = store.languageCode == 'sw';
    final prefs = store.storePreferences;
    final canManage = store.hasPermission('System Settings');

    return Scaffold(
      backgroundColor: SqColors.canvas,
      body: Column(
        children: [
          SqTopBar(
            title: sw ? 'Rejista na Mauzo' : 'Register & Checkout',
            showBack: true,
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.only(bottom: 32),
              children: [
                SqSectionHeader(
                  title: sw ? 'KAUNTA NA MAUZO' : 'CHECKOUT DEFAULTS',
                  subtleBackground: true,
                ),
                if (canManage)
                  SqRow(
                    leading:
                        Icon(SqIcons.register, size: 20, color: SqColors.ink),
                    title: sw ? 'Jina la rejista' : 'Default register',
                    trailing: squareSettingValue(prefs.defaultRegisterName),
                    showChevron: true,
                    onTap: () => _editRegisterName(context, store),
                  ),
                SqRow(
                  leading:
                      Icon(SqIcons.checkout, size: 20, color: SqColors.ink),
                  title: sw
                      ? 'Ukurasa wa mwanzo wa mauzo'
                      : 'Default checkout view',
                  trailing: squareSettingValue(switch (prefs.defaultCheckoutMode) {
                    'keypad' => sw ? 'Kikokotoo' : 'Keypad',
                    'favorites' => sw ? 'Vipendwa' : 'Favorites',
                    _ => sw ? 'Orodha' : 'Library',
                  }),
                  showChevron: true,
                  showDivider: canManage,
                  onTap: () => showSquareOptionPicker(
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
                if (canManage) ...[
                  SqSectionHeader(
                    title: sw ? 'STOO NA ZAMU' : 'STOCK & SHIFTS',
                    subtleBackground: true,
                  ),
                  SqRow(
                    leading: Icon(SqIcons.items, size: 20, color: SqColors.ink),
                    title:
                        sw ? 'Tahadhari ya stoo ndogo' : 'Low stock threshold',
                    trailing: squareSettingValue('≤ ${prefs.lowStockThreshold}'),
                    showChevron: true,
                    onTap: () => _editLowStockThreshold(context, store),
                  ),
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
                  SqSectionHeader(
                    title: sw ? 'UHASIBU' : 'ACCOUNTING',
                    subtleBackground: true,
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
              ],
            ),
          ),
        ],
      ),
    );
  }
}
