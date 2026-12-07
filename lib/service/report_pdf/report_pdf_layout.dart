import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../ui/reports/pos_report_data.dart';
import 'report_pdf_context.dart';

export 'report_pdf_context.dart';

/// 100% Square Monochrome Editorial print design shared by all report PDFs,
/// Sales Summary PDFs, and Customer Credit Statements.
class ReportPdfLayout {
  /// Kept as alias to pure Square black for backwards compatibility with callers.
  static const teal = PdfColor.fromInt(0xff000000);
  static const ink = PdfColor.fromInt(0xff111111);
  static const muted = PdfColor.fromInt(0xff666666);
  static const grid = PdfColor.fromInt(0xffe5e5e5);
  static const pale = PdfColor.fromInt(0xfff7f7f7);
  static const zebra = PdfColor.fromInt(0xfffafafa);
  static const portraitMargin = 42.0;
  static const landscapeMargin = 32.0;

  static PdfPageFormat pageFormatFor(int dataColumns) =>
      dataColumns > 6 ? PdfPageFormat.a4.landscape : PdfPageFormat.a4;

  static Future<Uint8List> tableDocument({
    required String title,
    required ReportTable table,
    required ReportPdfContext context,
    String? subtitle,
    List<MapEntry<String, String>> details = const [],
    List<MapEntry<String, String>> summary = const [],
  }) =>
      buildDocument(
        title: context.strings.text(title),
        context: context,
        subtitle: subtitle,
        dataColumns: table.columns.length,
        body: (_) => [
          if (details.isNotEmpty) ...[
            metadata(details),
            pw.SizedBox(height: 16),
          ],
          tableWidget(table: table, context: context),
          if (summary.isNotEmpty) ...[
            pw.SizedBox(height: 18),
            sectionTitle(context.label('Summary')),
            pw.SizedBox(height: 8),
            metadata(summary),
          ],
          if (table.note?.trim().isNotEmpty == true) ...[
            pw.SizedBox(height: 18),
            ...noteWidgets(context.paragraph(table.note!), context),
          ],
        ],
      );

  /// Hosts tabular reports, Sales Summary PDFs, and multi-section statements.
  static Future<Uint8List> buildDocument({
    required String title,
    required ReportPdfContext context,
    required List<pw.Widget> Function(pw.Context) body,
    String? subtitle,
    int dataColumns = 0,
  }) async {
    await initializeDateFormatting(context.strings.languageCode);
    final regular =
        pw.Font.ttf(await rootBundle.load('assets/fonts/Roboto-Regular.ttf'));
    final bold =
        pw.Font.ttf(await rootBundle.load('assets/fonts/Roboto-Bold.ttf'));
    final format = pageFormatFor(dataColumns);
    final margin = dataColumns > 6 ? landscapeMargin : portraitMargin;
    final document = pw.Document(
      title: title,
      author: context.businessName,
      creator: 'Aza POS',
      compress: true,
    );
    document.addPage(
      pw.MultiPage(
        maxPages: 10000,
        pageTheme: pw.PageTheme(
          pageFormat: format,
          margin: pw.EdgeInsets.fromLTRB(margin, 38, margin, 34),
          theme: pw.ThemeData.withFont(base: regular, bold: bold).copyWith(
            defaultTextStyle: const pw.TextStyle(fontSize: 9.5, color: ink),
          ),
        ),
        header: (page) => _header(title, subtitle, context, page.pageNumber == 1),
        footer: (page) => _footer(title, context, page),
        build: body,
      ),
    );
    return document.save();
  }

  static pw.Widget _header(
    String title,
    String? subtitle,
    ReportPdfContext context,
    bool firstPage,
  ) {
    if (!firstPage) {
      return pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.stretch,
        children: [
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            crossAxisAlignment: pw.CrossAxisAlignment.end,
            children: [
              pw.Text(
                title,
                style: pw.TextStyle(
                  fontSize: 10.5,
                  fontWeight: pw.FontWeight.bold,
                  color: ink,
                ),
              ),
              pw.Text(
                [context.businessName, context.reportReference]
                    .where((s) => s.trim().isNotEmpty)
                    .join(' · '),
                style: const pw.TextStyle(fontSize: 8, color: muted),
              ),
            ],
          ),
          pw.SizedBox(height: 6),
          pw.Container(height: 0.7, color: grid),
          pw.SizedBox(height: 12),
        ],
      );
    }

    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.stretch,
      children: [
        // Subtle editorial top bar: Store Name left | Reference right
        pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Text(
              _value(context.businessName).toUpperCase(),
              style: pw.TextStyle(
                fontSize: 8.5,
                fontWeight: pw.FontWeight.bold,
                letterSpacing: 0.9,
                color: muted,
              ),
            ),
            pw.Text(
              context.reportReference,
              style: const pw.TextStyle(fontSize: 8.5, color: muted),
            ),
          ],
        ),
        pw.SizedBox(height: 6),
        pw.Text(
          title,
          style: pw.TextStyle(
            fontSize: 21,
            fontWeight: pw.FontWeight.bold,
            color: teal,
          ),
        ),
        if (subtitle?.trim().isNotEmpty == true) ...[
          pw.SizedBox(height: 4),
          pw.Text(
            subtitle!.trim(),
            style: const pw.TextStyle(fontSize: 10, color: muted),
          ),
        ],
        pw.SizedBox(height: 12),
        pw.Container(height: 1.8, color: teal),
        pw.SizedBox(height: 12),
        _identity(context),
        if (context.filterSummary.trim().isNotEmpty) ...[
          pw.SizedBox(height: 6),
          pw.Text(
            '${context.label('Filters')}: ${context.filterSummary.trim()}',
            style: const pw.TextStyle(fontSize: 8.5, color: muted),
          ),
        ],
        pw.SizedBox(height: 16),
      ],
    );
  }

  static pw.Widget _identity(ReportPdfContext context) => pw.Container(
        padding: const pw.EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: const pw.BoxDecoration(
          color: pale,
          borderRadius: pw.BorderRadius.all(pw.Radius.circular(4)),
        ),
        child: pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            _metaPair(
              context.label('Store name'),
              _value(context.businessName),
            ),
            pw.SizedBox(width: 14),
            _metaPair(
              context.label('Prepared by'),
              _value(context.preparedBy),
            ),
            pw.SizedBox(width: 14),
            _metaPair(
              context.label('Period'),
              context.period.trim().isEmpty
                  ? context.label('All dates')
                  : context.period.trim(),
            ),
            pw.SizedBox(width: 14),
            _metaPair(
              context.label('Date'),
              context.dateLabel,
            ),
          ],
        ),
      );

  static pw.Widget _metaPair(String label, String value) => pw.Expanded(
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text(
              label.toUpperCase(),
              style: const pw.TextStyle(
                fontSize: 7.2,
                letterSpacing: 0.5,
                color: muted,
              ),
            ),
            pw.SizedBox(height: 2.5),
            pw.Text(
              value,
              style: pw.TextStyle(
                fontSize: 9,
                fontWeight: pw.FontWeight.bold,
                color: ink,
              ),
            ),
          ],
        ),
      );

  static pw.Widget _footer(
    String title,
    ReportPdfContext context,
    pw.Context page,
  ) =>
      pw.Container(
        margin: const pw.EdgeInsets.only(top: 14),
        padding: const pw.EdgeInsets.only(top: 8),
        decoration: const pw.BoxDecoration(
          border: pw.Border(top: pw.BorderSide(color: grid, width: 0.6)),
        ),
        child: pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.center,
          children: [
            pw.Expanded(
              child: pw.Text(
                [context.businessName, title]
                    .where((s) => s.trim().isNotEmpty)
                    .join(' · '),
                style: const pw.TextStyle(fontSize: 8, color: muted),
              ),
            ),
            pw.SizedBox(width: 16),
            pw.Text(
              '${context.label('Page')} ${page.pageNumber} ${context.label('of')} ${page.pagesCount}',
              style: const pw.TextStyle(fontSize: 8, color: muted),
            ),
          ],
        ),
      );

  static pw.Widget sectionTitle(String title) => pw.Text(
        title.toUpperCase(),
        style: pw.TextStyle(
          fontSize: 9.2,
          fontWeight: pw.FontWeight.bold,
          letterSpacing: 0.8,
          color: ink,
        ),
      );

  static pw.Widget metadata(List<MapEntry<String, String>> values) => pw.Table(
        border: const pw.TableBorder(
          top: pw.BorderSide(color: ink, width: 1.0),
          bottom: pw.BorderSide(color: grid, width: 0.6),
          horizontalInside: pw.BorderSide(color: grid, width: 0.5),
        ),
        columnWidths: const {
          0: pw.FlexColumnWidth(2.2),
          1: pw.FlexColumnWidth(3),
        },
        children: [
          for (var i = 0; i < values.length; i++)
            pw.TableRow(
              decoration:
                  i.isEven ? const pw.BoxDecoration(color: pale) : null,
              children: [
                cell(values[i].key, bold: true, fontSize: 9.2),
                cell(
                  _value(values[i].value),
                  fontSize: 9.2,
                  align: pw.TextAlign.right,
                ),
              ],
            ),
        ],
      );

  static pw.Widget cell(
    String text, {
    bool bold = false,
    bool header = false,
    pw.TextAlign align = pw.TextAlign.left,
    double fontSize = 9.2,
  }) =>
      pw.Padding(
        padding: pw.EdgeInsets.symmetric(
          horizontal: 8,
          vertical: header ? 8 : 7,
        ),
        child: pw.Text(
          text,
          textAlign: align,
          softWrap: true,
          style: pw.TextStyle(
            fontSize: fontSize,
            fontWeight:
                bold || header ? pw.FontWeight.bold : pw.FontWeight.normal,
            color: header ? PdfColors.white : ink,
          ),
        ),
      );

  static pw.Widget tableWidget({
    required ReportTable table,
    required ReportPdfContext context,
  }) {
    final localized = table.localized(context.strings);
    final columns = localized.columns;
    if (columns.isEmpty) {
      return pw.Text(
        context.label('No records available for the selected filters.'),
        style: const pw.TextStyle(fontSize: 9.5, color: muted),
      );
    }
    final wide = columns.length > 6;
    final size = wide ? 8.6 : 9.2;
    final width = pageFormatFor(columns.length).width -
        2 * (wide ? landscapeMargin : portraitMargin);
    final numeric = [
      for (var i = 0; i < columns.length; i++)
        columns[i].money ||
            (localized.rows.any((r) => i < r.length && r[i] is num) &&
                localized.rows
                    .every((r) => i >= r.length || r[i] == null || r[i] is num))
    ];
    final weights = [
      for (var i = 0; i < columns.length; i++)
        _columnWidth(columns[i], localized.rows, i, numeric[i], size, context)
    ];
    final sumWeights = weights.fold<double>(0, (a, b) => a + b);
    const indexWidth = 30.0;
    final expanded = <(String, List<String>)>[];
    for (var r = 0; r < localized.rows.length; r++) {
      final row = localized.rows[r];
      final chunks = [
        for (var c = 0; c < columns.length; c++)
          _splitCell(
            _format(c < row.length ? row[c] : null, columns[c], context),
            math.max(
              4,
              (((width - indexWidth) * weights[c] / sumWeights - 16) /
                      (size * .95))
                  .floor(),
            ),
          )
      ];
      final count =
          chunks.fold<int>(1, (n, parts) => math.max(n, parts.length));
      for (var part = 0; part < count; part++) {
        expanded.add((
          '${r + 1}${part == 0 ? '' : '\n${context.label('(cont.)')}'}',
          [
            for (final segments in chunks)
              part < segments.length ? segments[part] : ''
          ]
        ));
      }
    }

    // Pure Square editorial table: crisp black header + horizontal-only hairlines
    final rendered = pw.Table(
      border: const pw.TableBorder(
        bottom: pw.BorderSide(color: ink, width: 1.0),
        horizontalInside: pw.BorderSide(color: grid, width: 0.5),
      ),
      columnWidths: {
        0: const pw.FixedColumnWidth(indexWidth),
        for (var i = 0; i < weights.length; i++)
          i + 1: pw.FlexColumnWidth(weights[i]),
      },
      children: [
        pw.TableRow(
          repeat: true,
          decoration: const pw.BoxDecoration(color: ink),
          children: [
            cell('#', header: true, fontSize: size, align: pw.TextAlign.center),
            for (var c = 0; c < columns.length; c++)
              cell(
                columns[c].money
                    ? '${columns[c].label}\n(${context.currency})'
                    : columns[c].label,
                header: true,
                fontSize: size,
                align: numeric[c] ? pw.TextAlign.right : pw.TextAlign.left,
              ),
          ],
        ),
        for (var idx = 0; idx < expanded.length; idx++)
          pw.TableRow(
            decoration:
                idx.isOdd ? const pw.BoxDecoration(color: zebra) : null,
            children: [
              cell(
                expanded[idx].$1,
                align: pw.TextAlign.center,
                fontSize: 8,
              ),
              for (var c = 0; c < columns.length; c++)
                cell(
                  expanded[idx].$2[c],
                  fontSize: size,
                  align: numeric[c] ? pw.TextAlign.right : pw.TextAlign.left,
                ),
            ],
          ),
      ],
    );

    if (expanded.isEmpty) {
      return pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.stretch,
        children: [
          rendered,
          pw.Container(
            padding: const pw.EdgeInsets.all(16),
            decoration: const pw.BoxDecoration(
              color: pale,
              border: pw.Border(
                bottom: pw.BorderSide(color: grid, width: 0.6),
              ),
            ),
            child: pw.Text(
              context.label('No records available for the selected filters.'),
              textAlign: pw.TextAlign.center,
              style: const pw.TextStyle(fontSize: 9.2, color: muted),
            ),
          ),
        ],
      );
    }
    return rendered;
  }

  static String _format(
    Object? value,
    ReportColumn column,
    ReportPdfContext context,
  ) {
    if (value == null) return '-';
    if (value is num) {
      return NumberFormat(
        column.money ? '#,##0.00' : '#,##0.##',
        context.strings.languageCode,
      ).format(value);
    }
    return column.systemLabels
        ? context.label(value.toString())
        : value.toString();
  }

  static double _columnWidth(
    ReportColumn column,
    List<List<Object?>> rows,
    int index,
    bool numeric,
    double size,
    ReportPdfContext context,
  ) {
    final words = column.label.split(RegExp(r'\s+'));
    final longestWord =
        words.fold<int>(0, (n, word) => math.max(n, word.runes.length));
    final labelWidth = longestWord * size * .58 + 18;
    var contentWidth = numeric ? (column.money ? 64.0 : 40.0) : 50.0;
    for (final row in rows.take(100)) {
      final text =
          _format(index < row.length ? row[index] : null, column, context);
      contentWidth =
          math.max(contentWidth, text.runes.length * size * .52 + 18);
    }
    return math.max(
      labelWidth,
      math.min(contentWidth, numeric ? 115.0 : 135.0),
    );
  }

  static List<String> _splitCell(String text, int lineWidth) {
    final lines = text.split('\n');
    final count = lines.fold<int>(
      0,
      (n, line) => n + math.max(1, (line.runes.length / lineWidth).ceil()),
    );
    if (count <= 10) return [text];
    final wrapped = <String>[];
    for (final line in lines) {
      final chars = line.runes.toList();
      if (chars.isEmpty) wrapped.add('');
      for (var start = 0; start < chars.length;) {
        var end = math.min(start + lineWidth, chars.length);
        if (end < chars.length) {
          for (var at = end - 1; at > start; at--) {
            if (chars[at] == 32) {
              end = at + 1;
              break;
            }
          }
        }
        wrapped.add(String.fromCharCodes(chars.sublist(start, end)));
        start = end;
      }
    }
    return [
      for (var i = 0; i < wrapped.length; i += 10)
        wrapped.sublist(i, math.min(i + 10, wrapped.length)).join('\n')
    ];
  }

  static List<pw.Widget> noteWidgets(String note, ReportPdfContext context) => [
        sectionTitle(context.label('Notes')),
        pw.SizedBox(height: 6),
        for (final part in _splitCell(note, 75))
          pw.Container(
            margin: const pw.EdgeInsets.only(bottom: 6),
            padding: const pw.EdgeInsets.only(left: 10),
            decoration: const pw.BoxDecoration(
              border: pw.Border(left: pw.BorderSide(color: ink, width: 2)),
            ),
            child: pw.Text(
              part,
              style: const pw.TextStyle(
                fontSize: 9,
                color: muted,
                lineSpacing: 2,
              ),
            ),
          ),
      ];

  static String _value(String value) => value.trim().isEmpty ? '-' : value;
}
