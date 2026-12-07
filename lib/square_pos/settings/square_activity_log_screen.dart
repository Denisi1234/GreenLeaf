import 'dart:io';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../service/pos_local_store.dart';
import '../core/square_core.dart';

enum _LogWindow { all, today, week, month }

/// Brand-new 100% Square POS Mobile Activity & Audit Log screen.
/// Replaces legacy AuditTrailPage with mobile-first monochrome hairlines and SHA-256 verification.
class SquareActivityLogScreen extends StatefulWidget {
  const SquareActivityLogScreen({super.key});

  @override
  State<SquareActivityLogScreen> createState() =>
      _SquareActivityLogScreenState();
}

class _SquareActivityLogScreenState extends State<SquareActivityLogScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  String _query = '';
  _LogWindow _window = _LogWindow.all;
  AuditModule? _module;
  AuditSeverity? _severity;
  String? _actorName;
  bool _exporting = false;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  (DateTime?, DateTime?) _dateRange() {
    final now = DateTime.now();
    return switch (_window) {
      _LogWindow.all => (null, null),
      _LogWindow.today => (now, now),
      _LogWindow.week => (now.subtract(const Duration(days: 6)), now),
      _LogWindow.month => (now.subtract(const Duration(days: 29)), now),
    };
  }

  Future<void> _exportCsv(List<AuditLogEntry> entries, bool sw) async {
    if (_exporting || entries.isEmpty) return;
    setState(() => _exporting = true);
    try {
      String esc(String v) => '"${v.replaceAll('"', '""')}"';
      final buf = StringBuffer()
        ..writeln('Sequence,Timestamp,Module,Action,Severity,Actor,Role,Summary');
      for (final e in entries) {
        buf.writeln([
          e.sequence,
          esc(e.timestamp.toIso8601String()),
          esc(e.module.labelEn),
          esc(e.action),
          esc(e.severity.labelEn),
          esc(e.actorName),
          esc(e.actorRole),
          esc(e.summary),
        ].join(','));
      }
      final dir = await getTemporaryDirectory();
      final file = File(p.join(
        dir.path,
        'activity_log_${DateFormat('yyyyMMdd_HHmm').format(DateTime.now())}.csv',
      ));
      await file.writeAsString(buf.toString());
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(file.path)],
          subject: sw ? 'Kumbukumbu za mfumo' : 'Activity Log',
        ),
      );
    } catch (e) {
      if (mounted) showSqToast(context, e.toString(), isError: true);
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  void _showIntegrity(AuditIntegrityReport report, bool sw) {
    final head = report.headHash.length > 20
        ? '${report.headHash.substring(0, 20)}…'
        : report.headHash;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: SqColors.surface,
      builder: (ctx) => SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SqModalHeader(
              title: report.isValid
                  ? (sw ? 'Mnyororo ni salama' : 'Audit chain verified')
                  : (sw ? 'Tahadhari ya usalama' : 'Chain mismatch detected'),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    report.isValid
                        ? (sw
                            ? 'Rekodi zote ${report.totalChecked} zimekaguliwa kwa SHA-256 bila mabadiliko haramu.'
                            : 'All ${report.totalChecked} records passed SHA-256 hash-chain verification.')
                        : (sw
                            ? 'Rekodi ${report.brokenEntryIds.length} zinaonekana kubadilishwa au zina pengo.'
                            : '${report.brokenEntryIds.length} record(s) failed SHA-256 verification.'),
                    style: SqText.rowSubtitle.copyWith(fontSize: 14),
                  ),
                  const SizedBox(height: 16),
                  SqRow(
                    minHeight: 44,
                    title: sw ? 'Rekodi zilizokaguliwa' : 'Records checked',
                    trailingText: '${report.totalChecked}',
                  ),
                  SqRow(
                    minHeight: 44,
                    title: sw ? 'Mfuatano wa mwisho' : 'Latest sequence',
                    trailingText: '#${report.lastSequence}',
                  ),
                  SqRow(
                    minHeight: 44,
                    title: 'SHA-256 Head',
                    trailingText: head,
                    showDivider: false,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showEventDetail(AuditLogEntry entry, bool sw) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: SqColors.surface,
      builder: (ctx) => SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SqModalHeader(
              title: entry.action,
              subtitle:
                  '${entry.module.label(sw)} · ${DateFormat('MMM d, y · h:mm a').format(entry.timestamp)}',
            ),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                padding: const EdgeInsets.all(16),
                children: [
                  Text(entry.summary, style: SqText.rowTitle),
                  const SizedBox(height: 14),
                  SqRow(
                    minHeight: 42,
                    title: sw ? 'Mtumiaji' : 'Actor',
                    trailingText:
                        '${entry.actorName}${entry.actorRole.isNotEmpty ? ' (${entry.actorRole})' : ''}',
                  ),
                  SqRow(
                    minHeight: 42,
                    title: sw ? 'Kiwango' : 'Severity',
                    trailingText: entry.severity.label(sw),
                  ),
                  SqRow(
                    minHeight: 42,
                    title: sw ? 'Mfuatano' : 'Sequence',
                    trailingText: '#${entry.sequence}',
                    showDivider: entry.afterValues.isNotEmpty ||
                        entry.beforeValues.isNotEmpty ||
                        entry.metadata.isNotEmpty,
                  ),
                  if (entry.beforeValues.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Text(sw ? 'KABLA' : 'BEFORE', style: SqText.sectionLabel),
                    const SizedBox(height: 6),
                    for (final kv in entry.beforeValues.entries)
                      SqRow(
                        minHeight: 38,
                        title: kv.key,
                        trailingText: kv.value,
                      ),
                  ],
                  if (entry.afterValues.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Text(sw ? 'BAADA' : 'AFTER', style: SqText.sectionLabel),
                    const SizedBox(height: 6),
                    for (final kv in entry.afterValues.entries)
                      SqRow(
                        minHeight: 38,
                        title: kv.key,
                        trailingText: kv.value,
                      ),
                  ],
                  if (entry.metadata.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Text(sw ? 'MAELEZO YA ZIADA' : 'METADATA',
                        style: SqText.sectionLabel),
                    const SizedBox(height: 6),
                    for (final kv in entry.metadata.entries)
                      SqRow(
                        minHeight: 38,
                        title: kv.key,
                        trailingText: kv.value,
                      ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    SqThemeScope.watch(context);
    final store = context.watch<PosLocalStore>();
    final sw = store.languageCode == 'sw';
    final (startDate, endDate) = _dateRange();

    final entries = store.queryAuditLogs(
      query: _query,
      module: _module,
      severity: _severity,
      actorName: _actorName,
      startDate: startDate,
      endDate: endDate,
    );
    final actors = store.auditActors;
    final integrity = store.verifyAuditIntegrity();

    return Scaffold(
      backgroundColor: SqColors.canvas,
      body: Column(
        children: [
          SqTopBar(
            title: sw ? 'Kumbukumbu za mfumo' : 'Activity Log',
            showBack: true,
            showDivider: false,
            actions: [
              SqCircleButton(
                icon: integrity.isValid
                    ? Icons.verified_user_outlined
                    : Icons.gpp_maybe_outlined,
                iconColor: integrity.isValid
                    ? SqColors.positiveFg
                    : SqColors.negativeFg,
                tooltip: sw ? 'Kagua usalama' : 'Verify integrity',
                onTap: () => _showIntegrity(integrity, sw),
              ),
              const SizedBox(width: 8),
              SqCircleButton(
                icon: Icons.ios_share_rounded,
                tooltip: 'CSV',
                onTap: entries.isEmpty || _exporting
                    ? null
                    : () => _exportCsv(entries, sw),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SqSearchField(
                  controller: _searchCtrl,
                  hintText: sw ? 'Tafuta tukio au mtumiaji' : 'Search events',
                  onChanged: (v) => setState(() => _query = v),
                  onClear: () => setState(() => _query = ''),
                ),
                const SizedBox(height: 10),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      SqFilterChip(
                        label: sw ? 'Zote' : 'All',
                        selected: _window == _LogWindow.all,
                        onTap: () => setState(() => _window = _LogWindow.all),
                      ),
                      const SizedBox(width: 6),
                      SqFilterChip(
                        label: sw ? 'Leo' : 'Today',
                        selected: _window == _LogWindow.today,
                        onTap: () => setState(() => _window = _LogWindow.today),
                      ),
                      const SizedBox(width: 6),
                      SqFilterChip(
                        label: '7D',
                        selected: _window == _LogWindow.week,
                        onTap: () => setState(() => _window = _LogWindow.week),
                      ),
                      const SizedBox(width: 6),
                      SqFilterChip(
                        label: '30D',
                        selected: _window == _LogWindow.month,
                        onTap: () => setState(() => _window = _LogWindow.month),
                      ),
                      const SizedBox(width: 10),
                      for (final mod in AuditModule.values) ...[
                        SqFilterChip(
                          label: mod.label(sw),
                          selected: _module == mod,
                          onTap: () => setState(
                            () => _module = _module == mod ? null : mod,
                          ),
                        ),
                        const SizedBox(width: 6),
                      ],
                      const SizedBox(width: 4),
                      for (final sev in AuditSeverity.values) ...[
                        SqFilterChip(
                          label: sev.label(sw),
                          dotColor: sev == AuditSeverity.critical
                              ? SqColors.negativeFg
                              : sev == AuditSeverity.warning
                                  ? SqColors.warningDot
                                  : null,
                          selected: _severity == sev,
                          onTap: () => setState(
                            () => _severity = _severity == sev ? null : sev,
                          ),
                        ),
                        const SizedBox(width: 6),
                      ],
                      if (actors.length > 1) ...[
                        const SizedBox(width: 4),
                        for (final actor in actors) ...[
                          SqFilterChip(
                            label: actor,
                            selected: _actorName == actor,
                            onTap: () => setState(
                              () => _actorName =
                                  _actorName == actor ? null : actor,
                            ),
                          ),
                          const SizedBox(width: 6),
                        ],
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
          Divider(height: 1, thickness: 1, color: SqColors.divider),
          Expanded(
            child: entries.isEmpty
                ? Center(
                    child: Text(
                      sw ? 'Hakuna kumbukumbu' : 'No activity recorded',
                      style: SqText.rowSubtitle,
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.only(bottom: 28),
                    itemCount: entries.length,
                    itemBuilder: (context, index) {
                      final e = entries[index];
                      final sevColor = switch (e.severity) {
                        AuditSeverity.critical => SqColors.negativeFg,
                        AuditSeverity.warning => SqColors.warningFg,
                        AuditSeverity.info => SqColors.inkSecondary,
                      };
                      return SqRow(
                        minHeight: 62,
                        leading: Icon(e.module.icon, size: 20, color: sevColor),
                        title: e.summary.isNotEmpty ? e.summary : e.action,
                        subtitle:
                            '${e.actorName} · ${e.module.label(sw)} · ${DateFormat('MMM d, h:mm a').format(e.timestamp)}',
                        showChevron: true,
                        onTap: () => _showEventDetail(e, sw),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
