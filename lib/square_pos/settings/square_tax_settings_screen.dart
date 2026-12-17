import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../service/pos_local_store.dart';
import '../../service/tax_settings.dart';
import '../core/square_core.dart';

/// Clean, minimal-first Taxes settings screen:
/// Hides Tax name, Rate, Tax ID, and inclusive-tax toggle until Sales Tax is
/// actually turned on so small dukas see zero unnecessary fields.
class SquareTaxSettingsScreen extends StatefulWidget {
  const SquareTaxSettingsScreen({super.key});

  @override
  State<SquareTaxSettingsScreen> createState() =>
      _SquareTaxSettingsScreenState();
}

class _SquareTaxSettingsScreenState extends State<SquareTaxSettingsScreen> {
  late TaxSettings _tax;
  late TextEditingController _labelCtrl;
  late TextEditingController _rateCtrl;
  late TextEditingController _taxIdCtrl;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _tax = context.read<PosLocalStore>().taxSettings;
    _labelCtrl = TextEditingController(text: _tax.taxLabel);
    _rateCtrl = TextEditingController(
      text: _tax.ratePercent > 0 ? _tax.ratePercent.toStringAsFixed(1) : '',
    );
    _taxIdCtrl = TextEditingController(text: _tax.taxId);
  }

  @override
  void dispose() {
    _labelCtrl.dispose();
    _rateCtrl.dispose();
    _taxIdCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    final store = context.read<PosLocalStore>();
    final sw = store.languageCode == 'sw';
    final rate =
        double.tryParse(_rateCtrl.text.trim().replaceAll(',', '')) ?? 0;
    setState(() => _saving = true);
    try {
      await store.updateTaxSettings(
        _tax.copyWith(
          taxLabel: _labelCtrl.text.trim().isEmpty
              ? 'VAT'
              : _labelCtrl.text.trim(),
          ratePercent: rate.clamp(0, 100).toDouble(),
          taxId: _taxIdCtrl.text.trim(),
        ),
      );
      if (!mounted) return;
      showSqToast(
        context,
        sw ? 'Mipangilio ya kodi imehifadhiwa' : 'Tax settings saved',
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
    final sw =
        context.select<PosLocalStore, bool>((s) => s.languageCode == 'sw');
    return Scaffold(
      backgroundColor: SqColors.canvas,
      body: Column(
        children: [
          SqModalHeader(
            title: sw ? 'Kodi (VAT)' : 'Taxes',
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
                SqSwitchRow(
                  title: sw ? 'Washa kodi kwenye mauzo' : 'Enable sales tax',
                  subtitle: sw
                      ? 'Ongeza au hesabu VAT kiotomatiki kwenye mauzo'
                      : 'Calculate or include sales tax automatically at checkout',
                  value: _tax.enabled,
                  onChanged: (v) =>
                      setState(() => _tax = _tax.copyWith(enabled: v)),
                ),
                if (_tax.enabled) ...[
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: _labelCtrl,
                                decoration: InputDecoration(
                                  labelText: sw ? 'Jina la kodi' : 'Tax name',
                                  hintText: 'VAT',
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: TextField(
                                controller: _rateCtrl,
                                keyboardType:
                                    const TextInputType.numberWithOptions(
                                        decimal: true),
                                style: SqText.rowAmount,
                                decoration: InputDecoration(
                                  labelText: sw ? 'Kiwango (%)' : 'Rate (%)',
                                  suffixText: '%',
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: _taxIdCtrl,
                          decoration: InputDecoration(
                            labelText: sw ? 'TIN / Namba ya kodi' : 'Tax ID',
                          ),
                        ),
                      ],
                    ),
                  ),
                  Divider(height: 1, thickness: 1, color: SqColors.hairline),
                  SqSwitchRow(
                    title: sw
                        ? 'Bei tayari zinajumuisha kodi'
                        : 'Item prices include tax',
                    subtitle: sw
                        ? 'Zima ili kodi iongezwe juu ya bei wakati wa kulipa'
                        : 'Turn off to add tax on top at checkout',
                    value: _tax.pricesIncludeTax,
                    onChanged: (v) => setState(
                        () => _tax = _tax.copyWith(pricesIncludeTax: v)),
                  ),
                ],
                SqSwitchRow(
                  title: sw
                      ? 'Fuatilia kodi kwenye matumizi'
                      : 'Track tax on business expenses',
                  subtitle: sw
                      ? 'Huonyesha sehemu ya kodi unapoongeza matumizi'
                      : 'Enable input tax entry on expenses',
                  value: _tax.trackExpenseTax,
                  showDivider: false,
                  onChanged: (v) => setState(
                      () => _tax = _tax.copyWith(trackExpenseTax: v)),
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
                      : (sw ? 'Hifadhi mipangilio' : 'Save settings'),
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
