import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../service/esc_pos_receipt_builder.dart';
import '../../service/pos_local_store.dart';
import '../../service/receipt_settings.dart';
import '../../service/thermal_printer_service.dart';
import '../core/square_core.dart';
import '../receipt/square_receipt_preview_screen.dart';

/// Brand-new 100% Square POS Mobile Receipts & Thermal Printer settings screen.
class SquareReceiptSettingsScreen extends StatefulWidget {
  const SquareReceiptSettingsScreen({super.key});

  @override
  State<SquareReceiptSettingsScreen> createState() =>
      _SquareReceiptSettingsScreenState();
}

class _SquareReceiptSettingsScreenState
    extends State<SquareReceiptSettingsScreen> {
  late ReceiptSettings _receipt;
  late TextEditingController _headerCtrl;
  late TextEditingController _footerCtrl;
  late int _paperMm;
  late bool _openDrawer;
  late bool _autoPrint;
  late String _printerName;
  late String _printerAddress;
  bool _saving = false;
  bool _testingPrinter = false;

  @override
  void initState() {
    super.initState();
    final store = context.read<PosLocalStore>();
    _receipt = store.receiptSettings;
    _headerCtrl = TextEditingController(text: _receipt.header);
    _footerCtrl = TextEditingController(text: _receipt.footer);
    _paperMm = store.storePreferences.thermalPaperWidthMm;
    _openDrawer = store.storePreferences.openCashDrawerOnPrint;
    _autoPrint = store.storePreferences.autoPrintReceipt;
    _printerName = store.storePreferences.thermalPrinterName;
    _printerAddress = store.storePreferences.thermalPrinterAddress;
  }

  @override
  void dispose() {
    _headerCtrl.dispose();
    _footerCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickPrinter() async {
    final picked = await showSquarePrinterPicker(context);
    if (picked == null || !mounted) return;
    setState(() {
      _printerName = picked.name;
      _printerAddress = picked.address;
    });
  }

  Future<void> _testPrint(PosLocalStore store, bool sw) async {
    if (_testingPrinter || _printerAddress.trim().isEmpty) return;
    setState(() => _testingPrinter = true);
    try {
      await ThermalPrinterService.instance.printTestTicket(
        address: _printerAddress.trim(),
        storeName: store.activeStoreName,
        paperWidth: ThermalPaperWidth.fromMm(_paperMm),
      );
      if (mounted) {
        showSqToast(
          context,
          sw ? 'Tiketi ya jaribio imetumwa' : 'Test ticket printed',
        );
      }
    } catch (e) {
      if (mounted) showSqToast(context, e.toString(), isError: true);
    } finally {
      if (mounted) setState(() => _testingPrinter = false);
    }
  }

  Future<void> _testKickDrawer(bool sw) async {
    if (_testingPrinter || _printerAddress.trim().isEmpty) return;
    setState(() => _testingPrinter = true);
    try {
      await ThermalPrinterService.instance.openCashDrawer(
        address: _printerAddress.trim(),
      );
      if (mounted) {
        showSqToast(
          context,
          sw ? 'Amri ya droo imetumwa' : 'Cash drawer pulse sent',
        );
      }
    } catch (e) {
      if (mounted) showSqToast(context, e.toString(), isError: true);
    } finally {
      if (mounted) setState(() => _testingPrinter = false);
    }
  }

  Future<void> _save() async {
    if (_saving) return;
    final store = context.read<PosLocalStore>();
    final sw = store.languageCode == 'sw';
    setState(() => _saving = true);
    try {
      await store.updateReceiptSettings(
        _receipt.copyWith(
          header: _headerCtrl.text.trim(),
          footer: _footerCtrl.text.trim(),
        ),
      );
      await store.setStorePreferences(
        store.storePreferences.copyWith(
          thermalPrinterName: _printerName,
          thermalPrinterAddress: _printerAddress,
          thermalPaperWidthMm: _paperMm,
          openCashDrawerOnPrint: _openDrawer,
          autoPrintReceipt: _autoPrint,
        ),
      );
      if (!mounted) return;
      showSqToast(
        context,
        sw ? 'Mipangilio ya risiti imehifadhiwa' : 'Receipt settings saved',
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
    final hasPrinter = _printerAddress.trim().isNotEmpty;

    return Scaffold(
      backgroundColor: SqColors.canvas,
      body: Column(
        children: [
          SqModalHeader(
            title: sw ? 'Risiti na Printa' : 'Receipts & Printer',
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
                // Thermal Printer Section
                Container(
                  color: SqColors.canvas,
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(sw ? 'PRINTA YA BLUETOOTH' : 'THERMAL PRINTER',
                          style: SqText.sectionLabel),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  hasPrinter
                                      ? (_printerName.isNotEmpty
                                          ? _printerName
                                          : _printerAddress)
                                      : (sw
                                          ? 'Hakuna printa iliyochaguliwa'
                                          : 'No printer connected'),
                                  style: SqText.rowTitle,
                                ),
                                if (hasPrinter)
                                  Text(_printerAddress,
                                      style: SqText.rowSubtitle),
                              ],
                            ),
                          ),
                          SqSecondaryPillButton(
                            height: 38,
                            label: sw ? 'Chagua' : 'Select',
                            onPressed: _pickPrinter,
                          ),
                        ],
                      ),
                      if (hasPrinter) ...[
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: SqOutlinedActionButton(
                                height: 38,
                                label: _testingPrinter
                                    ? (sw ? 'Inatuma…' : 'Testing…')
                                    : (sw ? 'Chapisha jaribio' : 'Test print'),
                                onPressed: _testingPrinter
                                    ? null
                                    : () => _testPrint(
                                          context.read<PosLocalStore>(),
                                          sw,
                                        ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: SqOutlinedActionButton(
                                height: 38,
                                label: sw ? 'Fungua droo' : 'Test drawer',
                                onPressed: _testingPrinter
                                    ? null
                                    : () => _testKickDrawer(sw),
                              ),
                            ),
                            const SizedBox(width: 8),
                            SqCircleButton(
                              size: 38,
                              iconSize: 18,
                              icon: SqIcons.delete,
                              iconColor: SqColors.negativeFg,
                              tooltip: sw ? 'Ondoa printa' : 'Disconnect printer',
                              onTap: () => setState(() {
                                _printerName = '';
                                _printerAddress = '';
                              }),
                            ),
                          ],
                        ),
                      ],
                      const SizedBox(height: 16),
                      Text(sw ? 'UKUBWA WA KARATASI' : 'PAPER WIDTH',
                          style: SqText.sectionLabel),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          SqFilterChip(
                            label: '58mm',
                            selected: _paperMm == 58,
                            onTap: () => setState(() => _paperMm = 58),
                          ),
                          const SizedBox(width: 8),
                          SqFilterChip(
                            label: '80mm',
                            selected: _paperMm == 80,
                            onTap: () => setState(() => _paperMm = 80),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                SqSwitchRow(
                  title: sw
                      ? 'Chapisha risiti kiotomatiki baada ya kuuza'
                      : 'Auto-print receipt after each sale',
                  value: _autoPrint,
                  onChanged: (v) => setState(() => _autoPrint = v),
                ),
                SqSwitchRow(
                  title: sw
                      ? 'Fungua droo ya fedha wakati wa kuchapisha'
                      : 'Open cash drawer on print',
                  value: _openDrawer,
                  showDivider: false,
                  onChanged: (v) => setState(() => _openDrawer = v),
                ),

                // Receipt Content Toggles
                SqSectionHeader(
                  title: sw ? 'MAELEZO KWENYE RISITI' : 'RECEIPT FIELDS',
                  subtleBackground: true,
                ),
                SqSwitchRow(
                  title: sw ? 'Mawasiliano ya duka' : 'Store contact',
                  value: _receipt.showStoreContact,
                  onChanged: (v) => setState(
                      () => _receipt = _receipt.copyWith(showStoreContact: v)),
                ),
                SqSwitchRow(
                  title: sw ? 'Namba ya kodi (TIN)' : 'Tax ID',
                  value: _receipt.showTaxId,
                  onChanged: (v) =>
                      setState(() => _receipt = _receipt.copyWith(showTaxId: v)),
                ),
                SqSwitchRow(
                  title: sw ? 'Jina la keshia' : 'Cashier name',
                  value: _receipt.showCashier,
                  onChanged: (v) => setState(
                      () => _receipt = _receipt.copyWith(showCashier: v)),
                ),
                SqSwitchRow(
                  title: sw ? 'Jina la mteja' : 'Customer name',
                  value: _receipt.showCustomer,
                  onChanged: (v) => setState(
                      () => _receipt = _receipt.copyWith(showCustomer: v)),
                ),
                SqSwitchRow(
                  title: sw ? 'Njia ya malipo' : 'Payment method',
                  value: _receipt.showPaymentMethod,
                  onChanged: (v) => setState(
                      () => _receipt = _receipt.copyWith(showPaymentMethod: v)),
                ),
                SqSwitchRow(
                  title: sw ? 'Namba ya risiti' : 'Receipt number',
                  value: _receipt.showOrderNumber,
                  onChanged: (v) => setState(
                      () => _receipt = _receipt.copyWith(showOrderNumber: v)),
                ),
                SqSwitchRow(
                  title: sw ? 'Tarehe na muda' : 'Date & time',
                  value: _receipt.showDateTime,
                  onChanged: (v) => setState(
                      () => _receipt = _receipt.copyWith(showDateTime: v)),
                ),
                SqSwitchRow(
                  title: sw ? 'Idadi ya bidhaa' : 'Item count',
                  value: _receipt.showItemCount,
                  onChanged: (v) => setState(
                      () => _receipt = _receipt.copyWith(showItemCount: v)),
                ),
                SqSwitchRow(
                  title: sw ? 'Mstari wa punguzo' : 'Discount line',
                  value: _receipt.showDiscount,
                  showDivider: false,
                  onChanged: (v) => setState(
                      () => _receipt = _receipt.copyWith(showDiscount: v)),
                ),

                // Header / Footer Text
                SqSectionHeader(
                  title: sw ? 'UJUMBE WA RISITI' : 'HEADER & FOOTER',
                  subtleBackground: true,
                ),
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(sw ? 'UJUMBE WA RISITI' : 'CUSTOM MESSAGE',
                          style: SqText.sectionLabel),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _headerCtrl,
                        maxLength: ReceiptSettings.headerLimit,
                        decoration: InputDecoration(
                          labelText: sw ? 'Kichwa cha risiti' : 'Receipt header',
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: _footerCtrl,
                        maxLines: 2,
                        maxLength: ReceiptSettings.footerLimit,
                        decoration: InputDecoration(
                          labelText: sw ? 'Ujumbe wa mwisho' : 'Receipt footer',
                          hintText: sw
                              ? 'Asante kwa kufanya biashara nasi!'
                              : 'Thank you for your purchase!',
                        ),
                      ),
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
