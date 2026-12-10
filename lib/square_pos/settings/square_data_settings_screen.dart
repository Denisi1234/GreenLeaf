import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../service/app_crash_reporter.dart';
import '../../service/daily_sales_report_service.dart';
import '../../service/pos_local_store.dart';
import '../core/square_core.dart';

class SquareDataSettingsScreen extends StatefulWidget {
  const SquareDataSettingsScreen({super.key});

  @override
  State<SquareDataSettingsScreen> createState() =>
      _SquareDataSettingsScreenState();
}

class _SquareDataSettingsScreenState extends State<SquareDataSettingsScreen> {
  final _phone = TextEditingController();
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _phone.text = DailySalesReportService.resolveRecipientPhone(
      context.read<PosLocalStore>(),
    );
  }

  @override
  void dispose() {
    _phone.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() action, {String? message}) async {
    if (_busy ||
        !context.read<PosLocalStore>().hasPermission('System Settings')) {
      return;
    }
    setState(() => _busy = true);
    try {
      await action();
      if (mounted && message != null) showSqToast(context, message);
    } catch (error) {
      if (mounted) showSqToast(context, error.toString(), isError: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _sendDailySms(PosLocalStore store) async {
    final phone = _phone.text.trim();
    if (phone != store.storePreferences.ownerSmsPhone) {
      await store.setOwnerSmsPhone(phone);
    }
    final result = await store.sendDailySmsNow(
      overridePhone: phone.isEmpty ? null : phone,
    );
    if (!mounted) return;

    final text = result.smsText;
    final target = result.targetPhone;
    if (!result.deliveredByServer && text != null && target != null) {
      final sms = Uri(
        scheme: 'sms',
        path: target,
        query: 'body=${Uri.encodeComponent(text)}',
      );
      var opened = false;
      try {
        opened = await launchUrl(sms, mode: LaunchMode.externalApplication);
      } on PlatformException {
        // A device without an SMS composer can still share the prepared report.
      } on MissingPluginException {
        // Desktop builds may have no launcher registered.
      }
      if (!opened && mounted) {
        final box = context.findRenderObject()! as RenderBox;
        await SharePlus.instance.share(
          ShareParams(
            text: text,
            sharePositionOrigin: box.localToGlobal(Offset.zero) & box.size,
          ),
        );
      }
    }
    if (mounted) showSqToast(context, result.message, isError: !result.success);
  }

  Future<void> _exportBackup(PosLocalStore store) async {
    final payload = <String, dynamic>{
      'app': 'Aza POS',
      'exported_at': DateTime.now().toIso8601String(),
      'profile': {
        'store_name': store.profile.storeName,
        'owner_name': store.profile.ownerName,
        'role_title': store.profile.roleTitle,
        'phone': store.profile.contactNumber,
        'email': store.profile.emailAddress,
        'address': store.profile.physicalAddress,
        'tax_id': store.profile.taxId,
      },
      'receipt_settings': {
        'header': store.receiptSettings.header,
        'footer': store.receiptSettings.footer,
      },
      'customers': store.customers
          .map(
            (c) => {
              'id': c.id,
              'name': c.name,
              'phone': c.phone,
              'email': c.email,
              'address': c.address,
              'debit_balance': c.debitBalance,
              'created_at': c.createdAt.toIso8601String(),
            },
          )
          .toList(),
      'debit_ledger': store.debitEntries
          .map(
            (e) => {
              'id': e.id,
              'customer': e.customerName,
              'type': e.type.value,
              'amount': e.amount,
              'note': e.note,
              'created_at': e.createdAt.toIso8601String(),
            },
          )
          .toList(),
      'sales': store.orders
          .map(
            (o) => {
              'id': o.id,
              'date_time': o.dateTime,
              'status': o.status,
              'total': o.total,
              'discount': o.discountAmount,
              'payment_method': o.paymentMethod,
              'cashier': o.cashierName,
              'register': o.register,
              'customer': o.customerName,
              'lines': o.lines
                  .map(
                    (l) => {
                      'code': l.itemCode,
                      'name': l.itemName,
                      'qty': l.quantity,
                      'unit': l.unit,
                      'unit_price': l.unitPriceValue,
                      'unit_cost': l.unitCost,
                      'line_total': l.lineTotal,
                    },
                  )
                  .toList(),
            },
          )
          .toList(),
      'register_shifts': store.registerShifts.map((s) => s.toMap()).toList(),
      'suppliers': store.suppliers.map((s) => s.toMap()).toList(),
      'receivings': store.receivings.map((r) => r.toMap()).toList(),
      'accounts': store.accounts.map((a) => a.toMap()).toList(),
      'inventory': store.inventory
          .map(
            (i) => {
              'code': i.code,
              'name': i.name,
              'category': i.category,
              'stock': i.stockCount,
              'unit': i.unit,
              'cost': i.purchasePrice,
              'price': i.sellingPrice,
              'pack_name': i.packName,
              'pack_size': i.packSize,
            },
          )
          .toList(),
      'expenses': store.expenses
          .map(
            (e) => {
              'id': e.id,
              'title': e.title,
              'amount': e.amount,
              'category': e.category,
              'date': e.date.toIso8601String(),
            },
          )
          .toList(),
      'staff': store.staffMembers
          .map((s) => {'id': s.id, 'name': s.name, 'phone': s.phone})
          .toList(),
    };
    final stamp = DateFormat('yyyyMMdd_HHmmss').format(DateTime.now());
    final name = 'azapos_backup_$stamp.json';
    final bytes = Uint8List.fromList(
      utf8.encode(const JsonEncoder.withIndent('  ').convert(payload)),
    );
    final box = context.findRenderObject()! as RenderBox;
    await SharePlus.instance.share(
      ShareParams(
        files: [
          XFile.fromData(bytes, name: name, mimeType: 'application/json'),
        ],
        fileNameOverrides: [name],
        sharePositionOrigin: box.localToGlobal(Offset.zero) & box.size,
      ),
    );
  }

  Future<void> _exportDiagnostics(PosLocalStore store) async {
    final health = await store.syncHealth();
    final crashLog = await AppCrashReporter.readLog();
    final report = StringBuffer()
      ..writeln('Aza POS Diagnostics')
      ..writeln('Generated: ${DateTime.now().toUtc().toIso8601String()}')
      ..writeln('Store ID: ${store.activeStoreId}')
      ..writeln('Store Name: ${store.profile.storeName}')
      ..writeln('Inventory Items: ${store.inventory.length}')
      ..writeln('Orders Count: ${store.orders.length}')
      ..writeln('Sync Outbox Pending: ${health.pending}')
      ..writeln('Sync Outbox Failed: ${health.failed}')
      ..writeln(
        'Last Persistence Error: ${store.lastPersistenceError ?? 'none'}',
      )
      ..writeln('')
      ..writeln('--- CRASH & ERROR LOG ---')
      ..writeln(crashLog.trim().isEmpty ? 'No recorded errors.' : crashLog.trim());
    if (!mounted) return;
    final stamp = DateFormat('yyyyMMdd_HHmmss').format(DateTime.now());
    final name = 'azapos_diagnostics_$stamp.txt';
    final bytes = Uint8List.fromList(utf8.encode(report.toString()));
    final box = context.findRenderObject()! as RenderBox;
    await SharePlus.instance.share(
      ShareParams(
        files: [
          XFile.fromData(bytes, name: name, mimeType: 'text/plain'),
        ],
        fileNameOverrides: [name],
        sharePositionOrigin: box.localToGlobal(Offset.zero) & box.size,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    SqThemeScope.watch(context);
    final store = context.watch<PosLocalStore>();
    final prefs = store.storePreferences;
    final sw = store.languageCode == 'sw';
    final canManage = store.hasPermission('System Settings');
    String t(String en, String swahili) => sw ? swahili : en;
    final times = <String>{
      '18:00',
      '19:00',
      '20:00',
      '21:00',
      '22:00',
      prefs.dailySmsTime,
    }.toList()..sort();

    return Scaffold(
      body: Column(
        children: [
          SqTopBar(
            title: t('Data & reports', 'Data na ripoti'),
            showBack: true,
          ),
          if (_busy) const SqSkeletonBar(),
          if (canManage)
            Expanded(
              child: ListView(
                padding: const EdgeInsets.only(bottom: 24),
                children: [
                  SqSectionHeader(
                    title: t('DAILY SMS REPORT', 'RIPOTI YA SMS YA KILA SIKU'),
                    subtleBackground: true,
                  ),
                  SqSwitchRow(
                    title: t('Send automatically', 'Tuma kiotomatiki'),
                    value: prefs.autoDailySmsReport,
                    onChanged: (value) {
                      if (_busy) return;
                      _run(
                        () => store.setStorePreferences(
                          store.storePreferences.copyWith(
                            autoDailySmsReport: value,
                          ),
                        ),
                      );
                    },
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        TextField(
                          controller: _phone,
                          enabled: !_busy,
                          keyboardType: TextInputType.phone,
                          onSubmitted: (v) => _run(
                            () => store.setOwnerSmsPhone(v.trim()),
                            message: t('SMS number saved', 'Namba imehifadhiwa'),
                          ),
                          decoration: InputDecoration(
                            labelText: t(
                              'Owner phone number',
                              'Namba ya simu ya mmiliki',
                            ),
                            suffixIcon: IconButton(
                              icon: Icon(SqIcons.check,
                                  size: 18, color: SqColors.ink),
                              tooltip: t('Save number', 'Hifadhi namba'),
                              onPressed: _busy
                                  ? null
                                  : () => _run(
                                        () => store.setOwnerSmsPhone(
                                            _phone.text.trim()),
                                        message: t(
                                          'SMS number saved',
                                          'Namba imehifadhiwa',
                                        ),
                                      ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        DropdownButtonFormField<String>(
                          key: ValueKey(prefs.dailySmsTime),
                          initialValue: prefs.dailySmsTime,
                          decoration: InputDecoration(
                            labelText: t(
                              'Delivery time (EAT)',
                              'Muda wa kutuma (EAT)',
                            ),
                          ),
                          items: [
                            for (final time in times)
                              DropdownMenuItem(value: time, child: Text(time)),
                          ],
                          onChanged: _busy
                              ? null
                              : (time) {
                                  if (time == null) return;
                                  _run(
                                    () => store.setStorePreferences(
                                      store.storePreferences.copyWith(
                                        dailySmsTime: time,
                                      ),
                                    ),
                                  );
                                },
                        ),
                        const SizedBox(height: 12),
                        SqPrimaryPillButton(
                          label: t(
                            'Send daily report via SMS',
                            'Tuma ripoti kwa SMS',
                          ),
                          onPressed: _busy
                              ? null
                              : () => _run(() => _sendDailySms(store)),
                        ),
                      ],
                    ),
                  ),
                  SqSectionHeader(
                    title: t('SYNC & BACKUP', 'USAWAZISHAJI NA NAKALA'),
                    subtleBackground: true,
                  ),
                  SqRow(
                    leading: Icon(SqIcons.sync, size: 20, color: SqColors.ink),
                    title: t('Sync now', 'Sawazisha sasa'),
                    showChevron: true,
                    onTap: _busy
                        ? null
                        : () => _run(
                            store.refreshFromServer,
                            message: t(
                              'Cloud sync completed',
                              'Usawazishaji umekamilika',
                            ),
                          ),
                  ),
                  SqRow(
                    leading: Icon(Icons.save_outlined,
                        size: 20, color: SqColors.ink),
                    title: t('Save local backup', 'Hifadhi nakala ya ndani'),
                    showChevron: true,
                    onTap: _busy
                        ? null
                        : () => _run(
                            store.writeAutoBackupSnapshot,
                            message: t(
                              'Local backup saved',
                              'Nakala ya ndani imehifadhiwa',
                            ),
                          ),
                  ),
                  SqRow(
                    leading: Icon(Icons.ios_share_rounded,
                        size: 20, color: SqColors.ink),
                    title: t('Export backup', 'Hamisha nakala'),
                    showChevron: true,
                    onTap: _busy
                        ? null
                        : () => _run(() => _exportBackup(store)),
                  ),
                  SqRow(
                    leading: Icon(Icons.bug_report_outlined,
                        size: 20, color: SqColors.ink),
                    title: t('Export diagnostic log', 'Hamisha ripoti ya hitilafu'),
                    showChevron: true,
                    onTap: _busy
                        ? null
                        : () => _run(() => _exportDiagnostics(store)),
                  ),
                  SqRow(
                    leading: Icon(Icons.refresh_rounded,
                        size: 20, color: SqColors.ink),
                    title: t('Reload local data', 'Pakia data upya'),
                    showDivider: false,
                    showChevron: true,
                    onTap: _busy
                        ? null
                        : () => _run(
                            store.reloadFromLocal,
                            message: t(
                              'Local data refreshed',
                              'Data ya ndani imesasishwa',
                            ),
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
