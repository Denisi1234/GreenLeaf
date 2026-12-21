import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../service/esc_pos_receipt_builder.dart';
import '../../service/pos_local_store.dart';
import '../../service/pos_order_models.dart';
import '../../service/thermal_printer_service.dart';
import '../../ui/receipt/receipt_document.dart';
import '../core/square_core.dart';
import 'square_receipt_preview_screen.dart';

/// Exact 2025–2026 Square POS Mobile Post-Sale Receipt & Change Due screen:
/// - Pure #FFFFFF canvas
/// - Top-right `New Sale` pill (pops cleanly back to root shell preserving tab state)
/// - Centered 64px thin-stroke circular checkmark (SqCheckmarkCircle)
/// - Change due / tender headline + Receipt actions (Print, View/Share, WhatsApp/SMS/Copy, No Receipt)
/// - Optional auto-print when `StorePreferences.autoPrintReceipt` is enabled
class SquareReceiptScreen extends StatefulWidget {
  const SquareReceiptScreen({super.key, required this.order});

  final CompletedOrder order;

  @override
  State<SquareReceiptScreen> createState() => _SquareReceiptScreenState();
}

class _SquareReceiptScreenState extends State<SquareReceiptScreen> {
  bool _autoPrinted = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _autoPrinted) return;
      final store = context.read<PosLocalStore>();
      final prefs = store.storePreferences;
      if (prefs.autoPrintReceipt &&
          prefs.thermalPrinterAddress.trim().isNotEmpty) {
        _autoPrinted = true;
        final doc = _buildReceipt(store);
        unawaited(_thermalPrint(context, doc, store.languageCode == 'sw',
            silentPicker: true));
      }
    });
  }

  ReceiptDocument _buildReceipt(PosLocalStore store) {
    final profile = store.profile;
    return ReceiptDocument(
      order: widget.order,
      languageCode: store.languageCode,
      storeName: profile.storeName,
      storeAddress: profile.physicalAddress,
      storePhone: profile.contactNumber,
      storeTaxId: profile.taxId,
      storeLogoPath: profile.logoPath,
      currency: profile.currency,
      settings: store.receiptSettings,
    );
  }

  void _newSale(BuildContext context) {
    final nav = Navigator.of(context);
    if (nav.canPop()) {
      nav.popUntil((route) => route.isFirst);
    }
  }

  Future<void> _thermalPrint(
    BuildContext context,
    ReceiptDocument receipt,
    bool sw, {
    bool silentPicker = false,
  }) async {
    final store = context.read<PosLocalStore>();
    var prefs = store.storePreferences;
    var address = prefs.thermalPrinterAddress.trim();
    if (address.isEmpty) {
      if (silentPicker) return;
      final picked = await showSquarePrinterPicker(context);
      if (picked == null || !context.mounted) return;
      address = picked.address;
      prefs = prefs.copyWith(
        thermalPrinterName: picked.name,
        thermalPrinterAddress: picked.address,
      );
      await store.setStorePreferences(prefs);
    }
    try {
      await ThermalPrinterService.instance.printReceipt(
        receipt: receipt,
        address: address,
        paperWidth: ThermalPaperWidth.fromMm(prefs.thermalPaperWidthMm),
        openCashDrawer: prefs.openCashDrawerOnPrint,
      );
      if (!context.mounted) return;
      showSqToast(
        context,
        sw ? 'Risiti imechapishwa' : 'Receipt sent to thermal printer',
      );
    } catch (error) {
      if (!context.mounted) return;
      showSqToast(context, error.toString(), isError: true);
    }
  }

  String _customerPhone(PosLocalStore store) {
    final name = widget.order.customerName?.trim() ?? '';
    if (name.isEmpty) return '';
    return store.customerByName(name)?.phone.trim() ?? '';
  }

  Future<void> _sendWhatsApp(
    BuildContext context,
    PosLocalStore store,
    ReceiptDocument doc,
    bool sw,
  ) async {
    final phone = _customerPhone(store).replaceAll(RegExp(r'[^0-9+]'), '');
    final text = Uri.encodeComponent(doc.toText());
    final uri = Uri.parse(
      phone.isNotEmpty
          ? 'https://wa.me/$phone?text=$text'
          : 'https://wa.me/?text=$text',
    );
    final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!ok && context.mounted) {
      showSqToast(
        context,
        sw ? 'Haiwezi kufungua WhatsApp' : 'Could not open WhatsApp',
        isError: true,
      );
    }
  }

  Future<void> _sendSms(
    BuildContext context,
    PosLocalStore store,
    ReceiptDocument doc,
    bool sw,
  ) async {
    final phone = _customerPhone(store).replaceAll(RegExp(r'\s+'), '');
    final body = Uri.encodeComponent(doc.toText());
    final uri = Uri.parse('sms:$phone?body=$body');
    final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!ok && context.mounted) {
      showSqToast(
        context,
        sw ? 'Haiwezi kufungua SMS' : 'Could not open SMS',
        isError: true,
      );
    }
  }

  Future<void> _copyText(
    BuildContext context,
    ReceiptDocument doc,
    bool sw,
  ) async {
    await Clipboard.setData(ClipboardData(text: doc.toText()));
    if (!context.mounted) return;
    showSqToast(
      context,
      sw ? 'Maandishi ya risiti yamenakiliwa' : 'Receipt copied to clipboard',
    );
  }

  @override
  Widget build(BuildContext context) {
    SqThemeScope.watch(context);
    final store = context.watch<PosLocalStore>();
    final sw = store.languageCode == 'sw';
    final order = widget.order;
    final receipt = _buildReceipt(store);

    final String headline;
    final String subline;
    if (receipt.isCredit) {
      headline = receipt.money(order.total);
      subline = sw
          ? 'Mauzo ya mkopo yamehifadhiwa'
          : 'Recorded on customer credit';
    } else if (receipt.isCash) {
      headline = order.changeDue > 0
          ? '${receipt.money(order.changeDue)} ${sw ? 'Chenji' : 'Change'}'
          : (sw ? 'Hakuna chenji' : 'No Change');
      subline =
          '${sw ? 'kati ya' : 'out of'} ${receipt.money(order.cashTendered > 0 ? order.cashTendered : order.total)}';
    } else {
      headline = receipt.money(order.total);
      subline = '${receipt.paymentLabel} · ${sw ? 'Imekamilika' : 'All done'}';
    }

    return PopScope(
      canPop: false,
      child: Scaffold(
        backgroundColor: SqColors.canvas,
        body: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    SqSecondaryPillButton(
                      height: 38,
                      label: sw ? 'Mauzo mapya' : 'New Sale',
                      onPressed: () => _newSale(context),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(24, 20, 24, 24),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 420),
                      child: Column(
                        children: [
                          const SqCheckmarkCircle(size: 68),
                          const SizedBox(height: 20),
                          Text(
                            headline,
                            textAlign: TextAlign.center,
                            style: SqText.displayAmount.copyWith(fontSize: 28),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            subline,
                            textAlign: TextAlign.center,
                            style: SqText.rowSubtitle.copyWith(fontSize: 15),
                          ),
                          const SizedBox(height: 30),
                          Text(
                            sw
                                ? 'Ungependa risiti yako vipi?'
                                : 'How would you like your receipt?',
                            textAlign: TextAlign.center,
                            style: SqText.rowTitle.copyWith(
                              fontSize: 15,
                              color: SqColors.inkSecondary,
                            ),
                          ),
                          const SizedBox(height: 18),
                          SqPrimaryPillButton(
                            label: sw ? 'Chapisha risiti' : 'Print Receipt',
                            onPressed: () =>
                                _thermalPrint(context, receipt, sw),
                          ),
                          const SizedBox(height: 10),
                          SizedBox(
                            width: double.infinity,
                            child: SqSecondaryPillButton(
                              height: 50,
                              label: sw
                                  ? 'Tazama / Shiriki risiti'
                                  : 'View / Share Receipt',
                              onPressed: () {
                                Navigator.of(context).push(
                                  MaterialPageRoute<void>(
                                    builder: (_) =>
                                        SquareReceiptPreviewScreen(order: order),
                                  ),
                                );
                              },
                            ),
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Expanded(
                                child: SqOutlinedActionButton(
                                  height: 44,
                                  label: 'WhatsApp',
                                  onPressed: () => _sendWhatsApp(
                                    context,
                                    store,
                                    receipt,
                                    sw,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: SqOutlinedActionButton(
                                  height: 44,
                                  label: 'SMS',
                                  onPressed: () =>
                                      _sendSms(context, store, receipt, sw),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: SqOutlinedActionButton(
                                  height: 44,
                                  label: sw ? 'Nakili' : 'Copy',
                                  onPressed: () =>
                                      _copyText(context, receipt, sw),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          TextButton(
                            style: TextButton.styleFrom(
                              minimumSize: const Size(88, 44),
                            ),
                            onPressed: () => _newSale(context),
                            child: Text(
                              sw ? 'Bila risiti' : 'No Receipt',
                              style: SqText.button.copyWith(
                                fontSize: 15,
                                color: SqColors.inkSecondary,
                              ),
                            ),
                          ),
                          const SizedBox(height: 22),
                          Text(
                            '${order.receiptNo} · ${order.date} ${order.time}',
                            style: SqText.rowSubtitle.copyWith(fontSize: 13),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
