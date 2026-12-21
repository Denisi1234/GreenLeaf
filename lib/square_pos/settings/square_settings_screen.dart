import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../service/pos_local_store.dart';
import '../core/square_core.dart';
import 'square_app_preferences_screen.dart';
import 'square_business_profile_screen.dart';
import 'square_locations_screen.dart';
import 'square_security_settings_screen.dart';
import 'square_settings_helpers.dart';

/// Square POS Mobile Settings directory — focused essentials for daily shops.
class SquareSettingsScreen extends StatelessWidget {
  const SquareSettingsScreen({super.key});

  void _push(BuildContext context, Widget page) {
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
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
            title: sw ? 'Mipangilio' : 'Settings',
            showBack: true,
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.only(bottom: 32),
              children: [
                if (canManage) ...[
                  SqSectionHeader(
                    title: sw ? 'DUKA' : 'STORE',
                    subtleBackground: true,
                  ),
                  SqRow(
                    leading: Icon(SqIcons.store, size: 20, color: SqColors.ink),
                    title: sw ? 'Taarifa za biashara' : 'Business Profile',
                    subtitle: store.profile.storeName.isNotEmpty
                        ? '${store.profile.storeName} · ${store.businessPreset.label(sw)} · ${store.profile.currency}'
                        : '${store.businessPreset.label(sw)} · ${store.profile.currency}',
                    showChevron: true,
                    onTap: () =>
                        _push(context, const SquareBusinessProfileScreen()),
                  ),
                  SqRow(
                    leading: Icon(Icons.location_on_outlined,
                        size: 20, color: SqColors.ink),
                    title: sw ? 'Maduka / Matawi' : 'Locations',
                    subtitle: store.activeStoreName,
                    trailing: squareSettingValue('${store.stores.length}'),
                    showDivider: false,
                    showChevron: true,
                    onTap: () => _push(context, const SquareLocationsScreen()),
                  ),
                ],
                SqSectionHeader(
                  title: sw ? 'APP NA USALAMA' : 'APP & SECURITY',
                  subtleBackground: true,
                ),
                SqRow(
                  leading: Icon(Icons.tune_rounded,
                      size: 20, color: SqColors.ink),
                  title: sw ? 'Muonekano na Lugha' : 'App Preferences',
                  subtitle:
                      '${SqPalettes.labelFor(prefs.appTheme, sw: sw)} · ${sw ? 'Kiswahili' : 'English'}',
                  showChevron: true,
                  onTap: () =>
                      _push(context, const SquareAppPreferencesScreen()),
                ),
                SqRow(
                  leading: Icon(SqIcons.lock, size: 20, color: SqColors.ink),
                  title: sw ? 'Usalama na Kumbukumbu' : 'Security & Audit',
                  showDivider: false,
                  showChevron: true,
                  onTap: () =>
                      _push(context, const SquareSecuritySettingsScreen()),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
