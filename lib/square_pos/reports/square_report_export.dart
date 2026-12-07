import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:printing/printing.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../l10n/app_strings.dart';
import '../../service/pos_local_store.dart';
import '../../service/report_pdf/report_pdf_layout.dart';
import '../../ui/reports/pos_report_data.dart';
import '../core/square_components.dart';
import '../core/square_icons.dart';
import '../core/square_tokens.dart';

/// Export file formats supported by the Square Reports suite.
enum SqExportFormat { pdf, csv, excel, json, xml, txt, sql }

extension SqExportFormatMeta on SqExportFormat {
  String get label => switch (this) {
        SqExportFormat.pdf => 'PDF',
        SqExportFormat.csv => 'CSV',
        SqExportFormat.excel => 'Excel (.xls)',
        SqExportFormat.json => 'JSON',
        SqExportFormat.xml => 'XML',
        SqExportFormat.txt => 'TXT',
        SqExportFormat.sql => 'SQL',
      };

  String get extension => switch (this) {
        SqExportFormat.pdf => 'pdf',
        SqExportFormat.csv => 'csv',
        SqExportFormat.excel => 'xls',
        SqExportFormat.json => 'json',
        SqExportFormat.xml => 'xml',
        SqExportFormat.txt => 'txt',
        SqExportFormat.sql => 'sql',
      };
}

/// Binary payload produced for report sharing or saving.
class SqExportPayload {
  const SqExportPayload(this.bytes, this.fileName, this.mimeType);

  final Uint8List bytes;
  final String fileName;
  final String mimeType;
}

/// Square-styled monochrome report export, print, clipboard, and save helper.
class SquareReportExporter {
  SquareReportExporter._();

  /// Opens the Square monochrome export sheet for any tabular report.
  static Future<void> showTableExportSheet(
    BuildContext context, {
    required ReportTable table,
    required String title,
    DateTimeRange? range,
    bool isSnapshot = false,
    String filterSummary = '',
  }) {
    final store = context.read<PosLocalStore>();
    final strings = AppStrings.of(store.languageCode);
    final sw = strings.isSwahili;

    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: SqColors.surface,
      builder: (sheetCtx) => SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.only(bottom: 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SqModalHeader(
                title: sw ? 'Hamisha ripoti' : 'Export report',
                subtitle: strings.text(title),
              ),
              SqRow(
                leading: Icon(SqIcons.print, size: 20, color: SqColors.ink),
                title: sw ? 'Chapisha PDF' : 'Print PDF',
                onTap: () async {
                  Navigator.pop(sheetCtx);
                  await printTablePdf(
                    context,
                    table: table,
                    title: title,
                    range: range,
                    isSnapshot: isSnapshot,
                    filterSummary: filterSummary,
                  );
                },
              ),
              SqRow(
                leading: Icon(SqIcons.share, size: 20, color: SqColors.ink),
                title: sw ? 'Shiriki PDF' : 'Share PDF',
                onTap: () async {
                  Navigator.pop(sheetCtx);
                  await exportReport(
                    context,
                    table: table,
                    title: title,
                    format: SqExportFormat.pdf,
                    range: range,
                    isSnapshot: isSnapshot,
                    filterSummary: filterSummary,
                  );
                },
              ),
              SqRow(
                leading: Icon(Icons.table_chart_outlined,
                    size: 20, color: SqColors.ink),
                title: sw ? 'Hamisha CSV' : 'Export CSV',
                onTap: () async {
                  Navigator.pop(sheetCtx);
                  await exportReport(
                    context,
                    table: table,
                    title: title,
                    format: SqExportFormat.csv,
                    range: range,
                    isSnapshot: isSnapshot,
                  );
                },
              ),
              SqRow(
                leading:
                    Icon(Icons.grid_on_outlined, size: 20, color: SqColors.ink),
                title: sw ? 'Hamisha Excel (.xls)' : 'Export Excel (.xls)',
                onTap: () async {
                  Navigator.pop(sheetCtx);
                  await exportReport(
                    context,
                    table: table,
                    title: title,
                    format: SqExportFormat.excel,
                    range: range,
                    isSnapshot: isSnapshot,
                  );
                },
              ),
              SqRow(
                leading:
                    Icon(Icons.copy_rounded, size: 20, color: SqColors.ink),
                title: sw ? 'Nakili CSV' : 'Copy CSV',
                showDivider: false,
                onTap: () async {
                  Navigator.pop(sheetCtx);
                  await copyCsv(context, table, currency: store.profile.currency);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Sends a table report PDF straight to the OS print dialog.
  static Future<void> printTablePdf(
    BuildContext context, {
    required ReportTable table,
    required String title,
    DateTimeRange? range,
    bool isSnapshot = false,
    String filterSummary = '',
  }) async {
    final store = context.read<PosLocalStore>();
    final strings = AppStrings.of(store.languageCode);
    final localizedTable = table.localized(strings);
    final localizedTitle = strings.text(title);
    final pdfContext = ReportPdfContext.fromStore(
      store,
      filterSummary: filterSummary,
    );
    try {
      final bytes = await generatePdf(
        localizedTable,
        localizedTitle,
        range,
        isSnapshot,
        languageCode: store.languageCode,
        pdfContext: pdfContext,
      );
      await Printing.layoutPdf(
        name: '${baseFileName(localizedTitle)}.pdf',
        onLayout: (_) async => bytes,
      );
    } catch (e) {
      if (context.mounted) {
        showSqToast(
          context,
          '${strings.isSwahili ? 'Imeshindikana kuchapisha' : 'Print failed'}: $e',
          isError: true,
        );
      }
    }
  }

  /// Generates and shares any supported report export format.
  static Future<void> exportReport(
    BuildContext context, {
    required ReportTable table,
    required String title,
    required SqExportFormat format,
    DateTimeRange? range,
    bool isSnapshot = false,
    String filterSummary = '',
  }) async {
    final store = context.read<PosLocalStore>();
    final strings = AppStrings.of(store.languageCode);
    try {
      final payload = await buildExport(
        table: table,
        title: title,
        format: format,
        range: range,
        isSnapshot: isSnapshot,
        languageCode: store.languageCode,
        currency: store.profile.currency,
        pdfContext: format == SqExportFormat.pdf
            ? ReportPdfContext.fromStore(
                store,
                filterSummary: filterSummary,
              )
            : null,
      );
      if (!context.mounted) return;
      await shareBytes(
        context,
        payload.bytes,
        payload.fileName,
        payload.mimeType,
        strings.text(title),
      );
    } catch (e) {
      if (context.mounted) {
        showSqToast(
          context,
          '${strings.isSwahili ? 'Imeshindwa kuhamisha' : 'Export failed'}: $e',
          isError: true,
        );
      }
    }
  }

  /// Saves a report directly into Downloads or app documents directory.
  static Future<void> saveReport(
    BuildContext context, {
    required ReportTable table,
    required String title,
    required SqExportFormat format,
    DateTimeRange? range,
    bool isSnapshot = false,
    String filterSummary = '',
  }) async {
    final store = context.read<PosLocalStore>();
    final strings = AppStrings.of(store.languageCode);
    try {
      final payload = await buildExport(
        table: table,
        title: title,
        format: format,
        range: range,
        isSnapshot: isSnapshot,
        languageCode: store.languageCode,
        currency: store.profile.currency,
        pdfContext: format == SqExportFormat.pdf
            ? ReportPdfContext.fromStore(
                store,
                filterSummary: filterSummary,
              )
            : null,
      );
      if (!context.mounted) return;
      await saveBytes(context, payload.bytes, payload.fileName);
    } catch (e) {
      if (context.mounted) {
        showSqToast(
          context,
          '${strings.isSwahili ? 'Imeshindwa kuhifadhi' : 'Save failed'}: $e',
          isError: true,
        );
      }
    }
  }

  /// Shares arbitrary generated bytes (PDF, CSV, etc.) cleanly via native share sheet.
  static Future<void> shareBytes(
    BuildContext context,
    Uint8List bytes,
    String fileName,
    String mimeType,
    String subject,
  ) async {
    final dir = await getTemporaryDirectory();
    final safeName = fileName.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');
    final file = File('${dir.path}${Platform.pathSeparator}$safeName');
    await file.writeAsBytes(bytes, flush: true);
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(file.path, mimeType: mimeType)],
        text: subject,
      ),
    );
  }

  /// Saves generated bytes to Downloads (fallback: Documents) and displays a Square toast.
  static Future<void> saveBytes(
    BuildContext context,
    Uint8List bytes,
    String fileName,
  ) async {
    final directory = await _downloadDirectory();
    await directory.create(recursive: true);
    final safeName = fileName.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');
    final file = File('${directory.path}${Platform.pathSeparator}$safeName');
    await file.writeAsBytes(bytes, flush: true);
    if (!context.mounted) return;
    final sw = context.read<PosLocalStore>().languageCode == 'sw';
    showSqToast(
      context,
      sw ? 'Imehifadhiwa: $safeName' : 'Saved $safeName to device',
    );
  }

  /// Copies the formatted CSV representation of a [ReportTable] to the system clipboard.
  static Future<void> copyCsv(
    BuildContext context,
    ReportTable table, {
    String currency = 'TSh',
  }) async {
    final sw = context.read<PosLocalStore>().languageCode == 'sw';
    final strings = AppStrings.of(sw ? 'sw' : 'en');
    try {
      final localized = table.localized(strings);
      final text = utf8
          .decode(generateCsv(localized, currency: currency),
              allowMalformed: true)
          .replaceFirst('\uFEFF', '');
      await Clipboard.setData(ClipboardData(text: text));
      if (context.mounted) {
        showSqToast(
          context,
          sw ? 'Imenakiliwa kama CSV' : 'Report table copied as CSV',
        );
      }
    } catch (e) {
      if (context.mounted) {
        showSqToast(
          context,
          '${sw ? 'Imeshindwa kunakili' : 'Copy failed'}: $e',
          isError: true,
        );
      }
    }
  }

  static Future<Directory> _downloadDirectory() async {
    try {
      final downloads = await getDownloadsDirectory();
      if (downloads != null) return downloads;
    } catch (_) {}
    return getApplicationDocumentsDirectory();
  }

  /// Builds an [SqExportPayload] for the selected [format].
  static Future<SqExportPayload> buildExport({
    required ReportTable table,
    required String title,
    required SqExportFormat format,
    DateTimeRange? range,
    bool isSnapshot = false,
    ReportPdfContext? pdfContext,
    String languageCode = 'en',
    String currency = 'TSh',
  }) async {
    final strings = AppStrings.of(languageCode);
    final localizedTable = table.localized(strings);
    final localizedTitle = strings.text(title);
    switch (format) {
      case SqExportFormat.json:
        return SqExportPayload(
          generateJson(localizedTable, localizedTitle, range),
          exportFileName(localizedTitle, 'json'),
          'application/json',
        );
      case SqExportFormat.xml:
        return SqExportPayload(
          generateXml(localizedTable, localizedTitle, currency: currency),
          exportFileName(localizedTitle, 'xml'),
          'application/xml',
        );
      case SqExportFormat.csv:
        return SqExportPayload(
          generateCsv(localizedTable, currency: currency),
          exportFileName(localizedTitle, 'csv'),
          'text/csv',
        );
      case SqExportFormat.txt:
        return SqExportPayload(
          generateTxt(
            localizedTable,
            localizedTitle,
            range,
            isSnapshot,
            languageCode: languageCode,
            currency: currency,
          ),
          exportFileName(localizedTitle, 'txt'),
          'text/plain',
        );
      case SqExportFormat.sql:
        return SqExportPayload(
          generateSql(localizedTable, localizedTitle),
          exportFileName(localizedTitle, 'sql'),
          'application/sql',
        );
      case SqExportFormat.excel:
        return SqExportPayload(
          generateExcel(localizedTable, currency: currency),
          exportFileName(localizedTitle, 'xls'),
          'application/vnd.ms-excel',
        );
      case SqExportFormat.pdf:
        return SqExportPayload(
          await generatePdf(
            localizedTable,
            localizedTitle,
            range,
            isSnapshot,
            languageCode: languageCode,
            pdfContext: pdfContext,
          ),
          exportFileName(localizedTitle, 'pdf'),
          'application/pdf',
        );
    }
  }

  static Uint8List generateJson(
    ReportTable table,
    String title,
    DateTimeRange? range,
  ) {
    final headers = table.columns.map((c) => c.label).toList();
    final rows = table.rows.map((row) {
      final map = <String, Object?>{};
      for (var i = 0; i < headers.length; i++) {
        map[headers[i]] = i < row.length ? row[i] : null;
      }
      return map;
    }).toList();
    final payload = <String, Object?>{
      'report': title,
      'generated_at': DateTime.now().toIso8601String(),
      'range': range == null
          ? 'all'
          : {
              'start': range.start.toIso8601String(),
              'end': range.end.toIso8601String(),
            },
      'rows': rows,
    };
    const encoder = JsonEncoder.withIndent('  ');
    return Uint8List.fromList(utf8.encode(encoder.convert(payload)));
  }

  static Uint8List generateXml(
    ReportTable table,
    String title, {
    String currency = 'TSh',
  }) {
    final b = StringBuffer();
    b.writeln('<?xml version="1.0" encoding="UTF-8"?>');
    b.writeln('<report>');
    b.writeln('  <title>${_xmlEscape(title)}</title>');
    b.writeln(
      '  <generated_at>${_xmlEscape(DateTime.now().toIso8601String())}</generated_at>',
    );
    b.writeln('  <rows>');
    final headers = table.columns.map((c) => c.label).toList();
    for (final row in table.rows) {
      b.writeln('    <row>');
      for (var i = 0; i < headers.length; i++) {
        final tag = _xmlTag(headers[i], i);
        final value = i < row.length
            ? exportCell(row[i], table.columns[i], currency: currency)
            : '';
        b.writeln('      <$tag>${_xmlEscape(value)}</$tag>');
      }
      b.writeln('    </row>');
    }
    b.writeln('  </rows>');
    b.writeln('</report>');
    return Uint8List.fromList(utf8.encode(b.toString()));
  }

  static Uint8List generateCsv(
    ReportTable table, {
    String currency = 'TSh',
  }) {
    final content = [
      table.columns.map((c) => _csvCell(c.label)).join(','),
      ...table.rows.map((row) => [
            for (var i = 0; i < table.columns.length; i++)
              _csvCell(
                i < row.length
                    ? exportCell(row[i], table.columns[i], currency: currency)
                    : '',
              ),
          ].join(',')),
    ].join('\r\n');
    return Uint8List.fromList(utf8.encode('\uFEFF$content'));
  }

  static Uint8List generateTxt(
    ReportTable table,
    String title,
    DateTimeRange? range,
    bool isSnapshot, {
    String languageCode = 'en',
    String currency = 'TSh',
  }) {
    final strings = AppStrings.of(languageCode);
    final headers = table.columns.map((c) => c.label).toList();
    final lines = <String>[
      title,
      if (isSnapshot)
        strings.text('Current snapshot')
      else if (range != null)
        '${DateFormat('yyyy-MM-dd').format(range.start)} - ${DateFormat('yyyy-MM-dd').format(range.end)}'
      else
        strings.text('All dates'),
      '',
      headers.join('\t'),
      ...table.rows.map((row) => [
            for (var i = 0; i < table.columns.length; i++)
              i < row.length
                  ? exportCell(row[i], table.columns[i], currency: currency)
                  : '',
          ].join('\t')),
    ];
    return Uint8List.fromList(utf8.encode(lines.join('\r\n')));
  }

  static Uint8List generateSql(ReportTable table, String title) {
    final tableName = _sqlIdentifier(
      baseFileName(title).isEmpty ? 'report' : baseFileName(title),
    );
    final cols = [
      for (var i = 0; i < table.columns.length; i++)
        _sqlIdentifier(table.columns[i].label, fallback: 'col_$i'),
    ];
    final b = StringBuffer();
    b.writeln('-- $title');
    b.writeln('-- Generated ${DateTime.now().toIso8601String()}');
    b.writeln('CREATE TABLE IF NOT EXISTS $tableName (');
    b.writeln(cols.map((c) => '  $c TEXT').join(',\n'));
    b.writeln(');');
    for (final row in table.rows) {
      final values = [
        for (var i = 0; i < table.columns.length; i++)
          _sqlValue(i < row.length ? row[i] : null),
      ].join(', ');
      b.writeln(
        'INSERT INTO $tableName (${cols.join(', ')}) VALUES ($values);',
      );
    }
    return Uint8List.fromList(utf8.encode(b.toString()));
  }

  static Uint8List generateExcel(
    ReportTable table, {
    String currency = 'TSh',
  }) {
    final b = StringBuffer();
    b.writeln('<?xml version="1.0"?>');
    b.writeln('<?mso-application progid="Excel.Sheet"?>');
    b.writeln('<Workbook xmlns="urn:schemas-microsoft-com:office:spreadsheet"');
    b.writeln(' xmlns:o="urn:schemas-microsoft-com:office:office"');
    b.writeln(' xmlns:x="urn:schemas-microsoft-com:office:excel"');
    b.writeln(' xmlns:ss="urn:schemas-microsoft-com:office:spreadsheet">');
    b.writeln(' <Worksheet ss:Name="Report">');
    b.writeln('  <Table>');
    b.writeln('   <Row>');
    for (final column in table.columns) {
      b.writeln(
        '    <Cell><Data ss:Type="String">${_xmlEscape(column.label)}</Data></Cell>',
      );
    }
    b.writeln('   </Row>');
    for (final row in table.rows) {
      b.writeln('   <Row>');
      for (var i = 0; i < table.columns.length; i++) {
        final value = i < row.length ? row[i] : null;
        if (value is num && !table.columns[i].money) {
          b.writeln('    <Cell><Data ss:Type="Number">$value</Data></Cell>');
        } else {
          b.writeln(
            '    <Cell><Data ss:Type="String">${_xmlEscape(exportCell(value, table.columns[i], currency: currency))}</Data></Cell>',
          );
        }
      }
      b.writeln('   </Row>');
    }
    b.writeln('  </Table>');
    b.writeln(' </Worksheet>');
    b.writeln('</Workbook>');
    return Uint8List.fromList(utf8.encode(b.toString()));
  }

  static Future<Uint8List> generatePdf(
    ReportTable table,
    String title,
    DateTimeRange? range,
    bool isSnapshot, {
    String languageCode = 'en',
    ReportPdfContext? pdfContext,
  }) async {
    final reportContext =
        pdfContext ?? ReportPdfContext(languageCode: languageCode);
    final period = isSnapshot
        ? reportContext.label('Current snapshot')
        : range == null
            ? reportContext.label('All dates')
            : '${DateFormat('yyyy-MM-dd').format(range.start)} - ${DateFormat('yyyy-MM-dd').format(range.end)}';
    return ReportPdfLayout.tableDocument(
      title: title,
      table: table,
      context: reportContext.withPeriod(period),
      subtitle: reportContext.label('Report results'),
    );
  }

  static String exportCell(
    Object? value,
    ReportColumn column, {
    String currency = 'TSh',
  }) {
    if (value == null) return '';
    if (value is num) {
      final formatted = NumberFormat('#,##0.##').format(value);
      final code = currency.trim().isEmpty ? 'TSh' : currency.trim();
      return column.money ? '$code $formatted' : formatted;
    }
    return value.toString();
  }

  static String _csvCell(Object? value) {
    if (value == null) return '';
    if (value is num) return value.toString();
    final original = value.toString();
    final text = RegExp(r'^[\s\uFEFF]*[=+@-]|^[\t\r\n]').hasMatch(original)
        ? "'$original"
        : original;
    return '"${text.replaceAll('"', '""')}"';
  }

  static String _xmlEscape(String value) => value
      .replaceAll('&', '&amp;')
      .replaceAll('<', '&lt;')
      .replaceAll('>', '&gt;')
      .replaceAll('"', '&quot;')
      .replaceAll("'", '&apos;');

  static String _xmlTag(String label, int index) {
    var tag = label.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '_');
    tag = tag.replaceAll(RegExp(r'^_+|_+$'), '');
    if (tag.isEmpty) tag = 'col_$index';
    if (RegExp(r'^[0-9]').hasMatch(tag)) tag = 'c_$tag';
    return tag;
  }

  static String _sqlIdentifier(String raw, {String? fallback}) {
    var id = raw.toLowerCase().replaceAll(RegExp(r'[^a-z0-9_]+'), '_');
    id = id.replaceAll(RegExp(r'^_+|_+$'), '');
    if (id.isEmpty) id = fallback ?? 'col';
    if (RegExp(r'^[0-9]').hasMatch(id)) id = 'c_$id';
    return id;
  }

  static String _sqlValue(Object? value) {
    if (value == null) return 'NULL';
    if (value is num) return value.toString();
    final escaped = value.toString().replaceAll("'", "''");
    return "'$escaped'";
  }

  static String baseFileName(String title) => title
      .toLowerCase()
      .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
      .replaceAll(RegExp(r'_+'), '_')
      .replaceAll(RegExp(r'^_|_$'), '');

  static String exportFileName(String title, String ext) {
    final base = baseFileName(title).isEmpty ? 'report' : baseFileName(title);
    final stamp = DateFormat('yyyyMMddHHmm').format(DateTime.now());
    return '${base}_$stamp.$ext';
  }
}
