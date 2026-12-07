import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../service/pos_local_store.dart';
import '../core/square_core.dart';
import 'square_accounting_pages.dart';

/// Brand-new 100% Square Accounting Hub (surfaced only when Advanced Accounting
/// is enabled in Settings).
class SquareAccountingScreen extends StatelessWidget {
  const SquareAccountingScreen({super.key});

  void _push(BuildContext context, Widget page) {
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
  }

  @override
  Widget build(BuildContext context) {
    SqThemeScope.watch(context);
    final store = context.watch<PosLocalStore>();
    final sw = store.languageCode == 'sw';
    return Scaffold(
      backgroundColor: SqColors.canvas,
      body: Column(
        children: [
          SqTopBar(title: sw ? 'Uhasibu' : 'Accounting', showBack: true),
          Expanded(
            child: ListView(
              children: [
                SqSectionHeader(
                  title: sw ? 'LEJA NA AKAUNTI' : 'GENERAL LEDGER',
                  subtleBackground: true,
                ),
                SqRow(
                  leading: Icon(SqIcons.accounting,
                      size: 20, color: SqColors.ink),
                  title: sw ? 'Orodha ya akaunti' : 'Chart of Accounts',
                  showChevron: true,
                  onTap: () =>
                      _push(context, const SquareChartOfAccountsScreen()),
                ),
                SqRow(
                  leading:
                      Icon(SqIcons.note, size: 20, color: SqColors.ink),
                  title: sw ? 'Andika jarida (Journal)' : 'Journal Entry',
                  showChevron: true,
                  onTap: () =>
                      _push(context, const SquareJournalEntryScreen()),
                ),
                SqRow(
                  leading: Icon(SqIcons.store,
                      size: 20, color: SqColors.ink),
                  title: sw ? 'Mali za kudumu' : 'Fixed Assets',
                  showChevron: true,
                  onTap: () => _push(context, const SquareFixedAssetsScreen()),
                ),
                if (store.hasPermission('Manage Payments'))
                  SqRow(
                  leading: Icon(SqIcons.transactions,
                      size: 20, color: SqColors.ink),
                  title: sw
                      ? 'Ulinganisho wa benki'
                      : 'Bank Reconciliation',
                  showChevron: true,
                  onTap: () =>
                      _push(context, const SquareBankReconciliationScreen()),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Brand-new 100% Square Support & Legal screen.
class SquareSupportScreen extends StatelessWidget {
  const SquareSupportScreen({super.key});

  void _openDoc(
    BuildContext context, {
    required String title,
    required List<({String heading, String body})> sections,
  }) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => _SquareLegalDocumentScreen(
          title: title,
          sections: sections,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    SqThemeScope.watch(context);
    final store = context.watch<PosLocalStore>();
    final sw = store.languageCode == 'sw';
    return Scaffold(
      backgroundColor: SqColors.canvas,
      body: Column(
        children: [
          SqTopBar(title: sw ? 'Msaada' : 'Support', showBack: true),
          Expanded(
            child: ListView(
              children: [
                SqSectionHeader(
                  title: sw ? 'MSAADA NA SHERIA' : 'HELP & LEGAL',
                  subtleBackground: true,
                ),
                SqRow(
                  title: sw ? 'Sera ya faragha' : 'Privacy Policy',
                  showChevron: true,
                  onTap: () => _openDoc(
                    context,
                    title: sw ? 'Sera ya faragha' : 'Privacy Policy',
                    sections: [
                      (
                        heading: sw
                            ? '1. Uhifadhi wa data kwenye kifaa'
                            : '1. Local-first data storage',
                        body: sw
                            ? 'Rekodi zako za mauzo, bidhaa, wateja, na uhasibu huhifadhiwa kwenye kifaa chako ili programu ifanye kazi hata bila mtandao.'
                            : 'Your sales, inventory, customer, and accounting records are saved locally on this device so you can keep selling offline.',
                      ),
                      (
                        heading: sw
                            ? '2. Udhibiti wa ruhusa'
                            : '2. Team permissions',
                        body: sw
                            ? 'Akaunti za wafanyakazi zinalindwa kwa manenosiri na ruhusa za nafasi ulizoweka.'
                            : 'Staff accounts are protected by passwords, passcodes, and the role permissions you assign.',
                      ),
                      (
                        heading: sw
                            ? '3. Kushiriki risiti na ripoti'
                            : '3. Sharing receipts & reports',
                        body: sw
                            ? 'Data hutoka kwenye kifaa chako tu unapochagua kuchapisha risiti, kutuma ujumbe wa ukumbusho, au kuhamisha ripoti ya PDF/CSV.'
                            : 'Information leaves this device only when you explicitly print a receipt, send a reminder, or export/share a PDF or CSV report.',
                      ),
                    ],
                  ),
                ),
                SqRow(
                  title: sw ? 'Masharti ya matumizi' : 'Terms of Service',
                  showChevron: true,
                  onTap: () => _openDoc(
                    context,
                    title: sw ? 'Masharti ya matumizi' : 'Terms of Service',
                    sections: [
                      (
                        heading: sw
                            ? '1. Matumizi ya programu ya POS'
                            : '1. Point of Sale usage',
                        body: sw
                            ? 'Programu hii imetengenezwa kusaidia usimamizi wa mauzo, stoo, na ripoti za biashara. Mmiliki wa biashara anawajibika kuhakiki viwango vya kodi na uwasilishaji wa kisheria.'
                            : 'This POS software assists with retail sales, inventory management, and business reporting. Business owners remain responsible for verifying tax rates and statutory filings.',
                      ),
                      (
                        heading: sw
                            ? '2. Nakala rudufu za data'
                            : '2. Data backups',
                        body: sw
                            ? 'Kwa kuwa data huhifadhiwa ndani ya kifaa, tunapendekeza kufanya nakala rudufu mara kwa mara na kuhifadhi ripoti muhimu.'
                            : 'Because data is stored locally on device, we recommend exporting regular reports and maintaining device backups.',
                      ),
                    ],
                  ),
                ),
                SqRow(
                  title: sw ? 'Toleo la programu' : 'App version',
                  showDivider: false,
                  trailing: Text('1.0.1', style: SqText.rowSubtitle),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SquareLegalDocumentScreen extends StatelessWidget {
  const _SquareLegalDocumentScreen({
    required this.title,
    required this.sections,
  });

  final String title;
  final List<({String heading, String body})> sections;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: SqColors.canvas,
      body: Column(
        children: [
          SqTopBar(title: title, showBack: true),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 36),
              children: [
                for (final sec in sections) ...[
                  Text(sec.heading, style: SqText.modalTitle),
                  const SizedBox(height: 6),
                  Text(
                    sec.body,
                    style: SqText.rowSubtitle.copyWith(
                      fontSize: 14,
                      color: SqColors.ink,
                      height: 1.5,
                    ),
                  ),
                  const SizedBox(height: 20),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
