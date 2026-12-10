import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../service/pos_local_store.dart';
import '../../service/store_preferences.dart';
import '../core/square_core.dart';
import 'square_settings_helpers.dart';

/// Display theme, language, and date/time formatting settings.
class SquareAppPreferencesScreen extends StatelessWidget {
  const SquareAppPreferencesScreen({super.key});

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
            title: sw ? 'Muonekano na Lugha' : 'App Preferences',
            showBack: true,
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.only(bottom: 32),
              children: [
                SqSectionHeader(
                  title: sw ? 'MUONEKANO' : 'DISPLAY',
                  subtleBackground: true,
                ),
                SqRow(
                  leading: Icon(Icons.contrast_rounded,
                      size: 20, color: SqColors.ink),
                  title: sw ? 'Muonekano' : 'Appearance',
                  trailing: squareSettingValue(
                    SqPalettes.labelFor(prefs.appTheme, sw: sw),
                  ),
                  showChevron: true,
                  onTap: () => _pickTheme(context, store),
                ),
                SqRow(
                  leading: Icon(Icons.language_rounded,
                      size: 20, color: SqColors.ink),
                  title: sw ? 'Lugha' : 'Language',
                  trailing: squareSettingValue(sw ? 'Kiswahili' : 'English'),
                  showChevron: true,
                  showDivider: canManage,
                  onTap: () => _pickLanguage(context, store),
                ),
                if (canManage) ...[
                  SqSectionHeader(
                    title: sw ? 'TAREHE NA SAA' : 'DATE & TIME',
                    subtleBackground: true,
                  ),
                  SqRow(
                    leading:
                        Icon(SqIcons.calendar, size: 20, color: SqColors.ink),
                    title: sw ? 'Muundo wa tarehe' : 'Date format',
                    trailing: squareSettingValue(prefs.dateFormat),
                    showChevron: true,
                    onTap: () => showSquareOptionPicker(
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
                    trailing:
                        squareSettingValue(prefs.uses24HourTime ? '24h' : '12h'),
                    showChevron: true,
                    showDivider: false,
                    onTap: () => showSquareOptionPicker(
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
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
