import 'dart:io';

import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../service/pos_order_models.dart';
import '../../service/receipt_settings.dart';
import '../../utils/quantity_formatter.dart';
import '../models/product_item.dart';
import 'receipt_document.dart';

/// 100% Square Monochrome Digital & Print Receipt PDF builder.
/// Uses bundled offline Roboto fonts with crisp monochrome editorial styling:
/// - Clean centered/editorial store header + solid black RECEIPT (or red VOID) pill
/// - Subtle #F7F7F7 metadata band
/// - Clean Square itemized rows (Item name + Qty × Unit price subline, right-aligned amount)
/// - Crisp right-aligned Totals & Payment summary block
class ReceiptPdfService {
  /// Bundled fonts keep receipt generation available without an internet connection.
  static Future<Uint8List> buildReceiptBytes(ReceiptDocument receipt) async {
    final regular =
        pw.Font.ttf(await rootBundle.load('assets/fonts/Roboto-Regular.ttf'));
    final bold =
        pw.Font.ttf(await rootBundle.load('assets/fonts/Roboto-Bold.ttf'));

    const black = PdfColor.fromInt(0xff000000);
    const ink = PdfColor.fromInt(0xff111111);
    const muted = PdfColor.fromInt(0xff666666);
    const hairline = PdfColor.fromInt(0xffe5e5e5);
    const surfaceSubtle = PdfColor.fromInt(0xfff7f7f7);
    const voidRed = PdfColor.fromInt(0xffd93025);

    pw.MemoryImage? logo;
    final logoPath = receipt.storeLogoPath;
    if (logoPath != null &&
        logoPath.isNotEmpty &&
        !logoPath.startsWith('http')) {
      try {
        final file = File(logoPath);
        if (await file.exists()) {
          logo = pw.MemoryImage(await file.readAsBytes());
        }
      } catch (_) {
        // Business name renders cleanly if store logo file is absent.
      }
    }

    final pdf = pw.Document(
      title: '${receipt.label('Receipt')} ${receipt.order.receiptNo}',
      author: receipt.businessName,
      creator: 'Aza POS',
    );

    final totalLabel = receipt.label('Total');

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
                      width: 46,
                      height: 46,
                      fit: pw.BoxFit.cover,
                    ),
                  ),
                  pw.SizedBox(width: 14),
                ],
                pw.Expanded(
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(
                        receipt.businessName,
                        style: pw.TextStyle(
                          fontSize: 20,
                          fontWeight: pw.FontWeight.bold,
                          color: black,
                        ),
                      ),
                      if (receipt.settings.showStoreContact &&
                          receipt.storeAddress.trim().isNotEmpty) ...[
                        pw.SizedBox(height: 2),
                        pw.Text(
                          receipt.storeAddress.trim(),
                          style: const pw.TextStyle(fontSize: 9.5, color: muted),
                        ),
                      ],
                      if (receipt.settings.showStoreContact &&
                          receipt.storePhone.trim().isNotEmpty) ...[
                        pw.SizedBox(height: 1.5),
                        pw.Text(
                          receipt.storePhone.trim(),
                          style: const pw.TextStyle(fontSize: 9.5, color: muted),
                        ),
                      ],
                      if (receipt.settings.showTaxId &&
                          receipt.storeTaxId.trim().isNotEmpty) ...[
                        pw.SizedBox(height: 1.5),
                        pw.Text(
                          'TIN: ${receipt.storeTaxId.trim()}',
                          style: const pw.TextStyle(fontSize: 9, color: muted),
                        ),
                      ],
                    ],
                  ),
                ),
                pw.SizedBox(width: 12),
                // Square solid monochrome badge (or void red)
                pw.Container(
                  padding: const pw.EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 5,
                  ),
                  decoration: pw.BoxDecoration(
                    color: receipt.isVoided ? voidRed : black,
                    borderRadius: const pw.BorderRadius.all(
                      pw.Radius.circular(99),
                    ),
                  ),
                  child: pw.Text(
                    receipt.label(receipt.isVoided ? 'VOID' : 'RECEIPT')
                        .toUpperCase(),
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
            border: pw.Border(top: pw.BorderSide(color: hairline, width: 0.6)),
          ),
          child: pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Expanded(
                child: pw.Text(
                  receipt.footer,
                  style: const pw.TextStyle(fontSize: 9, color: muted),
                ),
              ),
              pw.SizedBox(width: 12),
              pw.Text(
                '${receipt.order.receiptNo} · ${context.pageNumber} / ${context.pagesCount}',
                style: const pw.TextStyle(fontSize: 8.5, color: muted),
              ),
            ],
          ),
        ),
        build: (_) => [
          pw.SizedBox(height: 14),
          if (receipt.settings.header.trim().isNotEmpty) ...[
            pw.Text(
              receipt.settings.header.trim(),
              style: const pw.TextStyle(fontSize: 10, color: muted),
            ),
            pw.SizedBox(height: 12),
          ],

          // Subtle #F7F7F7 Square metadata strip
          if (receipt.metadata.isNotEmpty)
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
                  for (final item in receipt.metadata)
                    pw.SizedBox(
                      width: 148,
                      child: pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        children: [
                          pw.Text(
                            item.key.toUpperCase(),
                            style: const pw.TextStyle(
                              fontSize: 7.5,
                              letterSpacing: 0.6,
                              color: muted,
                            ),
                          ),
                          pw.SizedBox(height: 2.5),
                          pw.Text(
                            item.value,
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

          // Square editorial itemized purchase rows (no noisy cell boxes)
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
                    receipt.label('Item').toUpperCase(),
                    style: pw.TextStyle(
                      fontSize: 8.5,
                      fontWeight: pw.FontWeight.bold,
                      letterSpacing: 0.7,
                      color: muted,
                    ),
                  ),
                ),
                pw.Text(
                  receipt.label('Amount').toUpperCase(),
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

          for (final line in receipt.order.lines)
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
                          line.itemName,
                          style: pw.TextStyle(
                            fontSize: 10.5,
                            fontWeight: pw.FontWeight.bold,
                            color: ink,
                          ),
                        ),
                        pw.SizedBox(height: 2.5),
                        pw.Text(
                          '${formatQtyForReceipt(line.quantity, line.unit)} × ${receipt.money(line.unitPriceValue)}',
                          style: const pw.TextStyle(fontSize: 9, color: muted),
                        ),
                      ],
                    ),
                  ),
                  pw.SizedBox(width: 16),
                  pw.Text(
                    receipt.money(line.lineTotal),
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

          // Square Totals & Payment summary block
          pw.Row(
            children: [
              pw.Spacer(),
              pw.SizedBox(
                width: 265,
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.stretch,
                  children: [
                    for (final total in receipt.totals) ...[
                      if (total.key == totalLabel) ...[
                        pw.SizedBox(height: 6),
                        pw.Container(height: 1.4, color: black),
                        pw.SizedBox(height: 8),
                      ],
                      pw.Padding(
                        padding: const pw.EdgeInsets.symmetric(vertical: 4),
                        child: pw.Row(
                          crossAxisAlignment: pw.CrossAxisAlignment.center,
                          children: [
                            pw.Expanded(
                              child: pw.Text(
                                total.key,
                                style: pw.TextStyle(
                                  fontSize: total.key == totalLabel ? 12.5 : 10,
                                  fontWeight: total.key == totalLabel
                                      ? pw.FontWeight.bold
                                      : pw.FontWeight.normal,
                                  color: total.key == totalLabel ? black : muted,
                                ),
                              ),
                            ),
                            pw.Text(
                              total.value,
                              style: pw.TextStyle(
                                fontSize: total.key == totalLabel ? 16.5 : 10.5,
                                fontWeight: total.key == totalLabel
                                    ? pw.FontWeight.bold
                                    : pw.FontWeight.normal,
                                color: black,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (total.key == totalLabel) ...[
                        pw.SizedBox(height: 6),
                        pw.Container(height: 0.6, color: hairline),
                        pw.SizedBox(height: 4),
                      ],
                    ],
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

  static Future<File> writeReceiptPdf(ReceiptDocument receipt) async {
    final bytes = await buildReceiptBytes(receipt);
    final directory = await getTemporaryDirectory();
    final safe =
        receipt.order.receiptNo.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_');
    final file =
        File('${directory.path}${Platform.pathSeparator}receipt_$safe.pdf');
    await file.writeAsBytes(bytes, flush: true);
    return file;
  }

  /// Compatibility entry point for callers that supply cart lines.
  static Future<File> createReceiptPdf({
    required List<OrderLineItem> items,
    required double total,
    required double cashTendered,
    required double changeDue,
    required String receiptNumber,
    required String cashier,
    required String register,
    required String date,
    required String time,
    required String storeName,
    required String storeAddress,
    required String storePhone,
    required String paymentMethod,
    String storeTaxId = '',
    String? storeLogoPath,
    String header = '',
    String footer = '',
    String? customerName,
    double? discountAmount,
    String? discountLabel,
    bool showTaxId = true,
    bool showOrderNumber = true,
    bool showDateTime = true,
    bool showCashier = true,
    bool showCustomer = true,
    bool showPaymentMethod = true,
    bool showItemCount = true,
    bool showDiscount = true,
    String currency = 'TSh',
    String languageCode = 'en',
  }) =>
      writeReceiptPdf(
        ReceiptDocument(
          languageCode: languageCode,
          order: CompletedOrder(
            id: receiptNumber,
            dateTime: '$date $time',
            date: date,
            time: time,
            total: total,
            status: 'Completed',
            cashierName: cashier,
            register: register,
            paymentMethod: paymentMethod,
            cashTendered: cashTendered,
            changeDue: changeDue,
            customerName: customerName,
            discountAmount: discountAmount,
            discountLabel: discountLabel,
            lines: [
              for (final line in items)
                OrderLine(
                  itemCode: line.product.code,
                  itemCategory: line.product.category,
                  itemName: line.product.name,
                  itemSize: line.product.size,
                  quantity: line.quantity,
                  unit: line.product.unit,
                  unitPrice: line.product.price,
                  unitPriceValue: line.product.priceValue,
                  artType: line.product.type,
                  imagePath: line.product.imagePath,
                ),
            ],
          ),
          storeName: storeName,
          storeAddress: storeAddress,
          storePhone: storePhone,
          storeTaxId: storeTaxId,
          storeLogoPath: storeLogoPath,
          currency: currency,
          settings: ReceiptSettings(
            header: header,
            footer: footer,
            showTaxId: showTaxId,
            showOrderNumber: showOrderNumber,
            showDateTime: showDateTime,
            showCashier: showCashier,
            showCustomer: showCustomer,
            showPaymentMethod: showPaymentMethod,
            showItemCount: showItemCount,
            showDiscount: showDiscount,
          ),
        ),
      );
}
