import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../service/pos_local_store.dart';
import '../core/square_core.dart';
import 'square_activity_log_screen.dart';
import 'square_change_password_screen.dart';

/// Account password and tamper-evident audit trail settings.
class SquareSecuritySettingsScreen extends StatelessWidget {
  const SquareSecuritySettingsScreen({super.key});

  void _push(BuildContext context, Widget page) {
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
  }

  @override
  Widget build(BuildContext context) {
    SqThemeScope.watch(context);
    final store = context.watch<PosLocalStore>();
    final sw = store.languageCode == 'sw';
    final canViewAudit = store.hasPermission('View Reports');

    return Scaffold(
      backgroundColor: SqColors.canvas,
      body: Column(
        children: [
          SqTopBar(
            title: sw ? 'Usalama na Kumbukumbu' : 'Security & Audit',
            showBack: true,
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.only(bottom: 32),
              children: [
                SqRow(
                  leading: Icon(SqIcons.lock, size: 20, color: SqColors.ink),
                  title: sw ? 'Badili nenosiri' : 'Change Password',
                  showDivider: canViewAudit,
                  showChevron: true,
                  onTap: () =>
                      _push(context, const SquareChangePasswordScreen()),
                ),
                if (canViewAudit)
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
