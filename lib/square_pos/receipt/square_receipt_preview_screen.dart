import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:printing/printing.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../service/esc_pos_receipt_builder.dart';
import '../../service/pos_local_store.dart';
import '../../service/pos_order_models.dart';
import '../../service/thermal_printer_service.dart';
import '../../ui/receipt/receipt_document.dart';
import '../../ui/receipt/receipt_pdf_service.dart';
import '../../utils/quantity_formatter.dart';
import '../core/square_core.dart';

/// Brand-new 100% Square POS Mobile Bluetooth Thermal Printer Picker sheet.
Future<BluetoothPrinterDevice?> showSquarePrinterPicker(
  BuildContext context,
) {
  return showModalBottomSheet<BluetoothPrinterDevice>(
    context: context,
    isScrollControlled: true,
    backgroundColor: SqColors.surface,
    builder: (_) => const _SquarePrinterPickerSheet(),
  );
}

class _SquarePrinterPickerSheet extends StatefulWidget {
  const _SquarePrinterPickerSheet();

  @override
  State<_SquarePrinterPickerSheet> createState() =>
      _SquarePrinterPickerSheetState();
}

class _SquarePrinterPickerSheetState extends State<_SquarePrinterPickerSheet> {
  late Future<List<BluetoothPrinterDevice>> _future;

  @override
  void initState() {
    super.initState();
    _future = ThermalPrinterService.instance.listPairedPrinters();
  }

  void _reload() {
    setState(() {
      _future = ThermalPrinterService.instance.listPairedPrinters();
    });
  }

  @override
  Widget build(BuildContext context) {
    final sw =
        context.select<PosLocalStore, bool>((s) => s.languageCode == 'sw');
    return SafeArea(
      top: false,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SqModalHeader(
            title: sw ? 'Chagua printa ya Bluetooth' : 'Select Bluetooth printer',
            actionLabel: sw ? 'Onyesha upya' : 'Refresh',
            onAction: _reload,
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
            child: Text(
              sw
                  ? 'Unganisha printa yako ya 58mm au 80mm kwenye mipangilio ya Bluetooth ya Android kwanza.'
                  : 'Pair your 58mm or 80mm thermal printer in Android Bluetooth settings first.',
              style: SqText.rowSubtitle,
            ),
          ),
          FutureBuilder<List<BluetoothPrinterDevice>>(
            future: _future,
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Padding(
                  padding: EdgeInsets.symmetric(vertical: SqSpace.sm),
                  child: SqListSkeleton(
                    count: 3,
                    showTrailing: false,
                  ),
                );
              }
              if (snapshot.hasError) {
                return Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(
                    snapshot.error.toString(),
                    style:
                        SqText.rowSubtitle.copyWith(color: SqColors.negativeFg),
                  ),
                );
              }
              final printers = snapshot.data ?? const [];
              if (printers.isEmpty) {
                return Padding(
                  padding: const EdgeInsets.all(24),
                  child: Center(
                    child: Text(
                      sw
                          ? 'Hakuna printa za Bluetooth zilizounganishwa.'
                          : 'No paired Bluetooth printers found.',
                      style: SqText.rowSubtitle,
                    ),
                  ),
                );
              }
              return ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 300),
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: printers.length,
                  itemBuilder: (ctx, i) {
                    final device = printers[i];
                    return SqRow(
                      minHeight: 58,
                      leading: Icon(SqIcons.print,
                          size: 20, color: SqColors.ink),
                      title: device.name.isEmpty ? device.address : device.name,
                      subtitle: device.address,
                      showChevron: true,
                      onTap: () => Navigator.of(ctx).pop(device),
                    );
                  },
                ),
              );
            },
          ),
          const SizedBox(height: 12),
        ],
      ),
    );
  }
}

/// Brand-new 100% Square POS Mobile Receipt Preview, Print & Share screen.
class SquareReceiptPreviewScreen extends StatefulWidget {
  const SquareReceiptPreviewScreen({super.key, required this.order});

  final CompletedOrder order;

  @override
  State<SquareReceiptPreviewScreen> createState() =>
      _SquareReceiptPreviewScreenState();
}

class _SquareReceiptPreviewScreenState
    extends State<SquareReceiptPreviewScreen> {
  Future<Uint8List>? _pdf;
  bool _busy = false;

  ReceiptDocument _buildDocument(PosLocalStore store) {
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

  String get _fileName =>
      'receipt_${widget.order.receiptNo.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_')}.pdf';

  Future<Uint8List> _bytes(ReceiptDocument doc) async {
    try {
      return await (_pdf ??= ReceiptPdfService.buildReceiptBytes(doc));
    } catch (_) {
      _pdf = null;
      rethrow;
    }
  }

  Future<void> _run(Future<void> Function() action, bool sw) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
    } catch (e) {
      if (mounted) {
        showSqToast(
          context,
          sw ? 'Kitendo kimeshindikana: $e' : 'Action failed: $e',
          isError: true,
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _thermalPrint(PosLocalStore store, ReceiptDocument doc) async {
    final sw = store.languageCode == 'sw';
    var prefs = store.storePreferences;
    var address = prefs.thermalPrinterAddress.trim();
    if (address.isEmpty) {
      final picked = await showSquarePrinterPicker(context);
      if (picked == null || !mounted) return;
      address = picked.address;
      prefs = prefs.copyWith(
        thermalPrinterName: picked.name,
        thermalPrinterAddress: picked.address,
      );
      await store.setStorePreferences(prefs);
    }
    await ThermalPrinterService.instance.printReceipt(
      receipt: doc,
      address: address,
      paperWidth: ThermalPaperWidth.fromMm(prefs.thermalPaperWidthMm),
      openCashDrawer: prefs.openCashDrawerOnPrint,
    );
    if (mounted) {
      showSqToast(
        context,
        sw ? 'Risiti imechapishwa' : 'Printed on Bluetooth thermal printer',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    SqThemeScope.watch(context);
    final store = context.watch<PosLocalStore>();
    final sw = store.languageCode == 'sw';
    final doc = _buildDocument(store);
    final order = widget.order;
    final storeTitle = doc.storeName.trim().isNotEmpty
        ? doc.storeName.trim()
        : (sw ? 'Duka Langu' : 'My Store');

    return Scaffold(
      backgroundColor: SqColors.canvas,
      body: Column(
        children: [
          SqTopBar(
            title: sw ? 'Risiti' : 'Receipt',
            showBack: true,
            actions: [
              SqCircleButton(
                icon: Icons.copy_rounded,
                tooltip: sw ? 'Nakili risiti' : 'Copy text',
                onTap: () async {
                  await Clipboard.setData(ClipboardData(text: doc.toText()));
                  if (context.mounted) {
                    showSqToast(
                      context,
                      sw ? 'Risiti imenakiliwa' : 'Receipt copied',
                    );
                  }
                },
              ),
              const SizedBox(width: 8),
              SqCircleButton(
                icon: Icons.chat_bubble_outline_rounded,
                tooltip: 'WhatsApp',
                onTap: () async {
                  final customerName = order.customerName?.trim() ?? '';
                  final phone = customerName.isEmpty
                      ? ''
                      : (store.customerByName(customerName)?.phone ?? '')
                          .replaceAll(RegExp(r'[^0-9+]'), '');
                  final encoded = Uri.encodeComponent(doc.toText());
                  final uri = Uri.parse(
                    phone.isNotEmpty
                        ? 'https://wa.me/$phone?text=$encoded'
                        : 'https://wa.me/?text=$encoded',
                  );
                  await launchUrl(uri, mode: LaunchMode.externalApplication);
                },
              ),
            ],
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
              children: [
                // Crisp monochrome receipt paper card (elevated surface in dark mode)
                Container(
                  decoration: BoxDecoration(
                    color: SqColors.surface,
                    border: Border.all(color: SqColors.border),
                    borderRadius: BorderRadius.circular(SqRadius.md),
                  ),
                  padding: const EdgeInsets.fromLTRB(20, 22, 20, 22),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        storeTitle,
                        textAlign: TextAlign.center,
                        style: SqText.pageTitle.copyWith(fontSize: 19),
                      ),
                      if (doc.settings.showStoreContact &&
                          doc.storeAddress.trim().isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          doc.storeAddress.trim(),
                          textAlign: TextAlign.center,
                          style: SqText.rowSubtitle,
                        ),
                      ],
                      if (doc.settings.showStoreContact &&
                          doc.storePhone.trim().isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          doc.storePhone.trim(),
                          textAlign: TextAlign.center,
                          style: SqText.rowSubtitle,
                        ),
                      ],
                      if (doc.settings.showTaxId &&
                          doc.storeTaxId.trim().isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          'TIN: ${doc.storeTaxId.trim()}',
                          textAlign: TextAlign.center,
                          style: SqText.caption,
                        ),
                      ],
                      if (doc.settings.header.trim().isNotEmpty) ...[
                        const SizedBox(height: 10),
                        Text(
                          doc.settings.header.trim(),
                          textAlign: TextAlign.center,
                          style: SqText.rowSubtitle,
                        ),
                      ],
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        child: Divider(
                            height: 1, thickness: 1, color: SqColors.divider),
                      ),
                      if (doc.settings.showOrderNumber)
                        _ReceiptMetaRow(
                          label: sw ? 'Risiti #' : 'Receipt #',
                          value: order.receiptNo,
                        ),
                      if (doc.settings.showDateTime)
                        _ReceiptMetaRow(
                          label: sw ? 'Tarehe' : 'Date',
                          value: '${order.date} · ${order.time}',
                        ),
                      if (doc.settings.showCashier &&
                          order.cashierName.trim().isNotEmpty)
                        _ReceiptMetaRow(
                          label: sw ? 'Mhudumu' : 'Cashier',
                          value: order.cashierName.trim(),
                        ),
                      if (doc.settings.showCustomer &&
                          order.customerName != null &&
                          order.customerName!.trim().isNotEmpty)
                        _ReceiptMetaRow(
                          label: sw ? 'Mteja' : 'Customer',
                          value: order.customerName!.trim(),
                        ),
                      if (doc.settings.showItemCount)
                        _ReceiptMetaRow(
                          label: sw ? 'Idadi ya bidhaa' : 'Items',
                          value: formatQuantity(doc.units),
                        ),
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        child: Divider(
                            height: 1, thickness: 1, color: SqColors.divider),
                      ),
                      for (final item in order.lines)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(item.itemName, style: SqText.rowTitle),
                                    Text(
                                      '${formatQuantity(item.quantity)} × ${doc.money(item.unitPriceValue)}',
                                      style: SqText.caption,
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 12),
                              Text(
                                doc.money(item.lineTotal),
                                style: SqText.rowAmount,
                              ),
                            ],
                          ),
                        ),
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        child: Divider(
                            height: 1, thickness: 1, color: SqColors.divider),
                      ),
                      _ReceiptMetaRow(
                        label: sw ? 'Jumla ndogo' : 'Subtotal',
                        value: doc.money(doc.subtotal),
                      ),
                      if (doc.settings.showDiscount &&
                          (order.discountAmount ?? 0) > 0)
                        _ReceiptMetaRow(
                          label: order.discountLabel?.trim().isNotEmpty == true
                              ? order.discountLabel!.trim()
                              : (sw ? 'Punguzo' : 'Discount'),
                          value: '−${doc.money(order.discountAmount!)}',
                        ),
                      if (doc.exclusiveTax > 0.005)
                        _ReceiptMetaRow(
                          label: store.taxSettings.taxLabel.isNotEmpty
                              ? store.taxSettings.taxLabel
                              : (sw ? 'Kodi' : 'Tax'),
                          value: doc.money(doc.exclusiveTax),
                        ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          Text(sw ? 'Jumla' : 'Total', style: SqText.pageTitle),
                          const Spacer(),
                          Text(
                            doc.money(order.total),
                            style: SqText.pageTitle,
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      if (doc.settings.showPaymentMethod)
                        _ReceiptMetaRow(
                          label: sw ? 'Malipo' : 'Payment',
                          value: doc.paymentLabel,
                        ),
                      if (order.cashTendered > 0)
                        _ReceiptMetaRow(
                          label: sw ? 'Taslimu iliyopokelewa' : 'Cash tendered',
                          value: doc.money(order.cashTendered),
                        ),
                      if (order.changeDue > 0)
                        _ReceiptMetaRow(
                          label: sw ? 'Chenji' : 'Change',
                          value: doc.money(order.changeDue),
                        ),
                      if (doc.settings.footer.trim().isNotEmpty) ...[
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          child: Divider(
                              height: 1, thickness: 1, color: SqColors.divider),
                        ),
                        Text(
                          doc.settings.footer.trim(),
                          textAlign: TextAlign.center,
                          style: SqText.rowSubtitle,
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
          // Action footer
          Container(
            decoration: BoxDecoration(
              color: SqColors.canvas,
              border: Border(top: BorderSide(color: SqColors.divider)),
            ),
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
            child: SafeArea(
              top: false,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SqPrimaryPillButton(
                    label: sw ? 'Chapisha (Bluetooth)' : 'Print Thermal Receipt',
                    onPressed: _busy
                        ? null
                        : () => _run(() => _thermalPrint(store, doc), sw),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: SqSecondaryPillButton(
                          height: 46,
                          label: sw ? 'Shiriki PDF' : 'Share PDF',
                          onPressed: _busy
                              ? null
                              : () => _run(
                                    () async => Printing.sharePdf(
                                      bytes: await _bytes(doc),
                                      filename: _fileName,
                                    ),
                                    sw,
                                  ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: SqSecondaryPillButton(
                          height: 46,
                          label: sw ? 'Chapisha PDF' : 'Print PDF',
                          onPressed: _busy
                              ? null
                              : () => _run(
                                    () async {
                                      final bytes = await _bytes(doc);
                                      await Printing.layoutPdf(
                                        name: _fileName,
                                        onLayout: (_) async => bytes,
                                      );
                                    },
                                    sw,
                                  ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ReceiptMetaRow extends StatelessWidget {
  const _ReceiptMetaRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 5),
      child: Row(
        children: [
          Text(label, style: SqText.rowSubtitle),
          const Spacer(),
          Text(value, style: SqText.rowAmount.copyWith(fontSize: 13.5)),
        ],
      ),
    );
  }
}
