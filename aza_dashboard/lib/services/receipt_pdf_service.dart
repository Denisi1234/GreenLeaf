import 'dart:io';

import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';

import '../models/marketplace_models.dart';
import '../theme/marketplace_theme.dart';

/// Professional Aza POS Monochrome Digital & Downloadable Receipt PDF builder.
/// Follows Aza POS's exact editorial receipt format (`lib/ui/receipt/receipt_pdf_service.dart`):
/// - Bundled offline Roboto fonts + Aza brand logo + shop header + black RECEIPT pill
/// - Subtle #F7F7F7 metadata band (Receipt #, Date, Customer, Fulfilment, Payment)
/// - Crisp editorial itemized lines (Item + Qty × Unit price subline, right-aligned amount)
/// - Right-aligned Totals & Payment summary block + numbered page footer
class MarketplaceReceiptPdfService {
  MarketplaceReceiptPdfService._();

  static String fileNameFor(MarketplaceOrder order) {
    final safe = order.id.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_');
    return 'Aza_Receipt_$safe.pdf';
  }

  static Future<Uint8List> buildReceiptBytes({
    required MarketplaceOrder order,
    required MarketplaceShop? shop,
    required String customerName,
    bool sw = false,
  }) async {
    pw.Font? regular;
    pw.Font? bold;
    try {
      regular = pw.Font.ttf(
        await rootBundle.load('assets/fonts/Roboto-Regular.ttf'),
      );
      bold = pw.Font.ttf(
        await rootBundle.load('assets/fonts/Roboto-Bold.ttf'),
      );
    } catch (_) {
      regular = pw.Font.helvetica();
      bold = pw.Font.helveticaBold();
    }

    pw.MemoryImage? logo;
    try {
      final data = await rootBundle.load('assets/images/app_logo.png');
      logo = pw.MemoryImage(data.buffer.asUint8List());
    } catch (_) {
      logo = null;
    }

    const black = PdfColor.fromInt(0xff000000);
    const ink = PdfColor.fromInt(0xff111111);
    const muted = PdfColor.fromInt(0xff666666);
    const hairline = PdfColor.fromInt(0xffe5e5e5);
    const surfaceSubtle = PdfColor.fromInt(0xfff7f7f7);

    final dateFormatted =
        DateFormat('d MMM yyyy · HH:mm').format(order.createdAt.toLocal());
    final totalUnits = order.items.fold<int>(0, (sum, i) => sum + i.quantity);
    final fulfilmentText = order.fulfilment == FulfilmentType.delivery
        ? (sw ? 'Usafiri wa Bolt' : 'Bolt Delivery')
        : (sw ? 'Kuchukua Dukani' : 'Shop Pickup');

    final metadata = <MapEntry<String, String>>[
      MapEntry(sw ? 'Risiti #' : 'Receipt #', order.id),
      MapEntry(sw ? 'Tarehe' : 'Date', dateFormatted),
      MapEntry(sw ? 'Mteja' : 'Customer', customerName),
      MapEntry(sw ? 'Simu' : 'Phone', order.customerPhone),
      MapEntry(sw ? 'Uwasilishaji' : 'Fulfilment', fulfilmentText),
      MapEntry(sw ? 'Malipo' : 'Payment', order.paymentMethod.label),
      MapEntry(sw ? 'Bidhaa' : 'Items', '$totalUnits'),
      if (order.fulfilment == FulfilmentType.delivery &&
          order.deliveryAddress != null &&
          order.deliveryAddress!.trim().isNotEmpty)
        MapEntry(sw ? 'Anuani' : 'Deliver to', order.deliveryAddress!.trim()),
    ];

    final pdf = pw.Document(
      title: 'Aza Receipt ${order.id}',
      author: order.shopName,
      creator: 'Aza Market · Aza POS',
    );

    pdf.addPage(
      pw.MultiPage(
        pageTheme: pw.PageTheme(
          pageFormat: PdfPageFormat.a4,
          margin: const pw.EdgeInsets.fromLTRB(44, 40, 44, 36),
          theme: pw.ThemeData.withFont(base: regular, bold: bold).copyWith(
            defaultTextStyle: const pw.TextStyle(fontSize: 10, color: ink),
          ),
        ),
        header: (_) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.stretch,
          children: [
            pw.Row(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                if (logo != null) ...[
                  pw.ClipRRect(
                    horizontalRadius: 6,
                    verticalRadius: 6,
                    child: pw.Image(
                      logo,
                      width: 42,
                      height: 42,
                      fit: pw.BoxFit.contain,
                    ),
                  ),
                  pw.SizedBox(width: 14),
                ],
                pw.Expanded(
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(
                        order.shopName,
                        style: pw.TextStyle(
                          fontSize: 20,
                          fontWeight: pw.FontWeight.bold,
                          color: black,
                        ),
                      ),
                      if (shop != null && shop.address.trim().isNotEmpty) ...[
                        pw.SizedBox(height: 2),
                        pw.Text(
                          shop.address.trim(),
                          style: const pw.TextStyle(
                            fontSize: 9.5,
                            color: muted,
                          ),
                        ),
                      ],
                      if (shop?.phone != null &&
                          shop!.phone!.trim().isNotEmpty) ...[
                        pw.SizedBox(height: 1.5),
                        pw.Text(
                          shop.phone!.trim(),
                          style: const pw.TextStyle(
                            fontSize: 9.5,
                            color: muted,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                pw.SizedBox(width: 12),
                pw.Container(
                  padding: const pw.EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 5,
                  ),
                  decoration: const pw.BoxDecoration(
                    color: black,
                    borderRadius: pw.BorderRadius.all(pw.Radius.circular(99)),
                  ),
                  child: pw.Text(
                    (sw ? 'RISITI' : 'RECEIPT'),
                    style: pw.TextStyle(
                      fontSize: 9,
                      fontWeight: pw.FontWeight.bold,
                      letterSpacing: 1.0,
                      color: PdfColors.white,
                    ),
                  ),
                ),
              ],
            ),
            pw.SizedBox(height: 14),
            pw.Container(height: 1.6, color: black),
          ],
        ),
        footer: (context) => pw.Container(
          margin: const pw.EdgeInsets.only(top: 16),
          padding: const pw.EdgeInsets.only(top: 10),
          decoration: const pw.BoxDecoration(
            border: pw.Border(
              top: pw.BorderSide(color: hairline, width: 0.6),
            ),
          ),
          child: pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Expanded(
                child: pw.Text(
                  sw
                      ? 'Asante kwa kununua kupitia Aza Market · Imeunganishwa na Aza POS'
                      : 'Thank you for shopping via Aza Market · Connected to Aza POS',
                  style: const pw.TextStyle(fontSize: 8.5, color: muted),
                ),
              ),
              pw.SizedBox(width: 12),
              pw.Text(
                '${order.id} · ${context.pageNumber} / ${context.pagesCount}',
                style: const pw.TextStyle(fontSize: 8.5, color: muted),
              ),
            ],
          ),
        ),
        build: (_) => [
          pw.SizedBox(height: 14),
          // Exact Aza POS #F7F7F7 metadata band
          pw.Container(
            padding: const pw.EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 12,
            ),
            decoration: const pw.BoxDecoration(
              color: surfaceSubtle,
              borderRadius: pw.BorderRadius.all(pw.Radius.circular(6)),
            ),
            child: pw.Wrap(
              spacing: 24,
              runSpacing: 10,
              children: [
                for (final entry in metadata)
                  pw.SizedBox(
                    width: entry.key == 'Deliver to' || entry.key == 'Anuani'
                        ? 320
                        : 148,
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Text(
                          entry.key.toUpperCase(),
                          style: const pw.TextStyle(
                            fontSize: 7.5,
                            letterSpacing: 0.6,
                            color: muted,
                          ),
                        ),
                        pw.SizedBox(height: 2.5),
                        pw.Text(
                          entry.value,
                          style: pw.TextStyle(
                            fontSize: 9.8,
                            fontWeight: pw.FontWeight.bold,
                            color: ink,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),

          pw.SizedBox(height: 20),

          // Exact Aza POS editorial itemized header
          pw.Container(
            padding: const pw.EdgeInsets.only(bottom: 7),
            decoration: const pw.BoxDecoration(
              border: pw.Border(
                bottom: pw.BorderSide(color: black, width: 1.0),
              ),
            ),
            child: pw.Row(
              children: [
                pw.Expanded(
                  child: pw.Text(
                    (sw ? 'BIDHAA' : 'ITEM'),
                    style: pw.TextStyle(
                      fontSize: 8.5,
                      fontWeight: pw.FontWeight.bold,
                      letterSpacing: 0.7,
                      color: muted,
                    ),
                  ),
                ),
                pw.Text(
                  (sw ? 'KIASI' : 'AMOUNT'),
                  style: pw.TextStyle(
                    fontSize: 8.5,
                    fontWeight: pw.FontWeight.bold,
                    letterSpacing: 0.7,
                    color: muted,
                  ),
                ),
              ],
            ),
          ),

          for (final item in order.items)
            pw.Container(
              padding: const pw.EdgeInsets.symmetric(vertical: 10),
              decoration: const pw.BoxDecoration(
                border: pw.Border(
                  bottom: pw.BorderSide(color: hairline, width: 0.6),
                ),
              ),
              child: pw.Row(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Expanded(
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Text(
                          '${item.brand} ${item.name}',
                          style: pw.TextStyle(
                            fontSize: 10.5,
                            fontWeight: pw.FontWeight.bold,
                            color: ink,
                          ),
                        ),
                        pw.SizedBox(height: 2.5),
                        pw.Text(
                          '${item.quantity} × ${formatTzs(item.priceTzs)} · ${item.sizeLabel}',
                          style: const pw.TextStyle(
                            fontSize: 9,
                            color: muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  pw.SizedBox(width: 16),
                  pw.Text(
                    formatTzs(item.lineTotalTzs),
                    style: pw.TextStyle(
                      fontSize: 10.5,
                      fontWeight: pw.FontWeight.bold,
                      color: ink,
                    ),
                  ),
                ],
              ),
            ),

          pw.SizedBox(height: 18),

          // Right-aligned Aza POS Totals & Payment summary block
          pw.Row(
            children: [
              pw.Spacer(),
              pw.SizedBox(
                width: 265,
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.stretch,
                  children: [
                    _pdfTotalRow(
                      label: sw ? 'Jumla ndogo' : 'Subtotal',
                      value: formatTzs(order.subtotalTzs),
                      muted: muted,
                      black: black,
                    ),
                    _pdfTotalRow(
                      label: order.fulfilment == FulfilmentType.delivery
                          ? (sw ? 'Usafiri' : 'Delivery')
                          : (sw ? 'Kuchukua dukani' : 'Shop pickup'),
                      value: order.deliveryFeeTzs == 0
                          ? (sw ? 'Bure' : 'Free')
                          : formatTzs(order.deliveryFeeTzs),
                      muted: muted,
                      black: black,
                    ),
                    pw.SizedBox(height: 6),
                    pw.Container(height: 1.4, color: black),
                    pw.SizedBox(height: 8),
                    pw.Row(
                      crossAxisAlignment: pw.CrossAxisAlignment.center,
                      children: [
                        pw.Expanded(
                          child: pw.Text(
                            sw ? 'Jumla' : 'Total',
                            style: pw.TextStyle(
                              fontSize: 12.5,
                              fontWeight: pw.FontWeight.bold,
                              color: black,
                            ),
                          ),
                        ),
                        pw.Text(
                          formatTzs(order.totalTzs),
                          style: pw.TextStyle(
                            fontSize: 16.5,
                            fontWeight: pw.FontWeight.bold,
                            color: black,
                          ),
                        ),
                      ],
                    ),
                    pw.SizedBox(height: 6),
                    pw.Container(height: 0.6, color: hairline),
                    pw.SizedBox(height: 6),
                    _pdfTotalRow(
                      label: sw ? 'Njia ya malipo' : 'Payment method',
                      value: order.paymentMethod.label,
                      muted: muted,
                      black: black,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );

    return pdf.save();
  }

  static pw.Widget _pdfTotalRow({
    required String label,
    required String value,
    required PdfColor muted,
    required PdfColor black,
  }) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 3.5),
      child: pw.Row(
        children: [
          pw.Expanded(
            child: pw.Text(
              label,
              style: pw.TextStyle(fontSize: 10, color: muted),
            ),
          ),
          pw.Text(
            value,
            style: pw.TextStyle(fontSize: 10.5, color: black),
          ),
        ],
      ),
    );
  }

  /// Writes the professional Aza PDF receipt into the device Downloads or
  /// Documents folder and returns the saved [File].
  static Future<File> downloadReceiptPdf({
    required MarketplaceOrder order,
    required MarketplaceShop? shop,
    required String customerName,
    bool sw = false,
  }) async {
    final bytes = await buildReceiptBytes(
      order: order,
      shop: shop,
      customerName: customerName,
      sw: sw,
    );
    final name = fileNameFor(order);

    Directory? targetDir;
    try {
      if (Platform.isAndroid) {
        final extDirs = await getExternalStorageDirectories(
          type: StorageDirectory.downloads,
        );
        if (extDirs != null && extDirs.isNotEmpty) {
          targetDir = extDirs.first;
        }
      }
    } catch (_) {}

    targetDir ??= await getApplicationDocumentsDirectory();
    if (!await targetDir.exists()) {
      await targetDir.create(recursive: true);
    }

    final file = File('${targetDir.path}${Platform.pathSeparator}$name');
    await file.writeAsBytes(bytes, flush: true);
    return file;
  }

  /// Generates and shares the real Aza POS PDF receipt via Android/iOS Share sheet.
  static Future<File> shareReceiptPdf({
    required MarketplaceOrder order,
    required MarketplaceShop? shop,
    required String customerName,
    bool sw = false,
  }) async {
    final file = await downloadReceiptPdf(
      order: order,
      shop: shop,
      customerName: customerName,
      sw: sw,
    );
    final xFile = XFile(
      file.path,
      mimeType: 'application/pdf',
      name: fileNameFor(order),
    );
    await SharePlus.instance.share(
      ShareParams(
        files: <XFile>[xFile],
        subject: 'Aza Receipt · ${order.id}',
        text: 'Receipt ${order.id} from ${order.shopName} (${formatTzs(order.totalTzs)})',
      ),
    );
    return file;
  }
}
