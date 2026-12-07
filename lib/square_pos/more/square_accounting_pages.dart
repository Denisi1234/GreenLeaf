import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../service/accounting_model.dart';
import '../../service/pos_local_store.dart';
import '../../utils/currency_formatter.dart';
import '../core/square_core.dart';

/// Brand-new 100% Square POS Mobile Chart of Accounts & Ledger screen.
class SquareChartOfAccountsScreen extends StatefulWidget {
  const SquareChartOfAccountsScreen({super.key});

  @override
  State<SquareChartOfAccountsScreen> createState() =>
      _SquareChartOfAccountsScreenState();
}

class _SquareChartOfAccountsScreenState
    extends State<SquareChartOfAccountsScreen> {
  int _tab = 0; // 0 = Accounts, 1 = Journal

  Future<void> _openAccountForm(
    PosLocalStore store, [
    Account? existing,
  ]) async {
    final sw = store.languageCode == 'sw';
    final codeCtrl = TextEditingController(text: existing?.code ?? '');
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final balCtrl = TextEditingController(
      text: existing == null || existing.openingBalance == 0
          ? ''
          : existing.openingBalance.toStringAsFixed(0),
    );
    var type = existing?.type ?? AccountType.asset;

    final saved = await showModalBottomSheet<Account>(
      context: context,
      isScrollControlled: true,
      backgroundColor: SqColors.surface,
      builder: (ctx) => SqSheetScope(
        disposables: [codeCtrl, nameCtrl, balCtrl],
        builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModal) => Padding(
          padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
          child: SafeArea(
            top: false,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SqModalHeader(
                    title: existing == null
                        ? (sw ? 'Ongeza akaunti' : 'Add account')
                        : (sw ? 'Hariri akaunti' : 'Edit account'),
                    actionLabel: sw ? 'Hifadhi' : 'Save',
                    onAction: () {
                      if (codeCtrl.text.trim().isEmpty ||
                          nameCtrl.text.trim().isEmpty) {
                        return;
                      }
                      Navigator.of(ctx).pop(
                        Account(
                          id: existing?.id,
                          code: codeCtrl.text.trim(),
                          name: nameCtrl.text.trim(),
                          type: type,
                          openingBalance: double.tryParse(
                                  balCtrl.text.trim().replaceAll(',', '')) ??
                              0,
                        ),
                      );
                    },
                  ),
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        TextField(
                          controller: codeCtrl,
                          keyboardType: TextInputType.number,
                          decoration: InputDecoration(
                            labelText: sw ? 'Msimbo *' : 'Account code *',
                            hintText: '1000',
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: nameCtrl,
                          textCapitalization: TextCapitalization.words,
                          decoration: InputDecoration(
                            labelText: sw ? 'Jina la akaunti *' : 'Name *',
                          ),
                        ),
                        const SizedBox(height: 14),
                        Text(sw ? 'AINA' : 'ACCOUNT TYPE',
                            style: SqText.sectionLabel),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: AccountType.values
                              .map(
                                (t) => SqFilterChip(
                                  label: t.localized(sw),
                                  selected: type == t,
                                  onTap: () => setModal(() => type = t),
                                ),
                              )
                              .toList(),
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: balCtrl,
                          keyboardType: const TextInputType.numberWithOptions(
                              decimal: true),
                          style: SqText.rowAmount,
                          decoration: InputDecoration(
                            labelText:
                                sw ? 'Salio la kuanzia' : 'Opening balance',
                            hintText: '0',
                          ),
                        ),
                        if (existing?.id != null) ...[
                          const SizedBox(height: 16),
                          SqSecondaryPillButton(
                            label: sw ? 'Futa akaunti' : 'Delete account',
                            destructive: true,
                            onPressed: () async {
                              Navigator.of(ctx).pop();
                              await store.deleteAccount(existing!.id!);
                              if (mounted) {
                                showSqToast(
                                  context,
                                  sw ? 'Akaunti imefutwa' : 'Account deleted',
                                );
                              }
                            },
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
      ),
    );

    if (saved != null && mounted) {
      await store.saveAccount(saved);
      if (mounted) {
        showSqToast(
          context,
          sw ? 'Akaunti imehifadhiwa' : 'Account saved',
        );
      }
    }
  }

  Future<void> _showAccountLedger(
    PosLocalStore store,
    String code,
    String name,
    Account? account,
  ) async {
    final sw = store.languageCode == 'sw';
    final currency = store.profile.currency;
    final postings = store
        .ledgerPostings()
        .where((p) => p.accountCode == code || p.accountCode.startsWith('$code-'))
        .toList();

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: SqColors.surface,
      builder: (sheetCtx) => ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(sheetCtx).height * 0.82,
        ),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SqModalHeader(
                title: '$code · $name',
                subtitle:
                    '${postings.length} ${sw ? 'miamala ya leja' : 'ledger postings'}',
                actionLabel: account != null ? (sw ? 'Hariri' : 'Edit') : null,
                onAction: account != null
                    ? () {
                        Navigator.of(sheetCtx).pop();
                        _openAccountForm(store, account);
                      }
                    : null,
              ),
              Flexible(
                child: postings.isEmpty
                    ? Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(
                          sw ? 'Hakuna miamala ya leja' : 'No postings yet',
                          style: SqText.rowSubtitle,
                        ),
                      )
                    : ListView.builder(
                        shrinkWrap: true,
                        itemCount: postings.length,
                        itemBuilder: (_, idx) {
                          final p = postings[idx];
                          final isDr = p.debit >= p.credit;
                          final amt = isDr ? p.debit : p.credit;
                          return SqRow(
                            minHeight: 54,
                            title: p.accountName,
                            subtitle: p.accountCode,
                            trailingText:
                                '${formatMoney(amt, currency)} ${isDr ? 'DR' : 'CR'}',
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    SqThemeScope.watch(context);
    final store = context.watch<PosLocalStore>();
    final sw = store.languageCode == 'sw';
    final currency = store.profile.currency;

    final rows = store.trialBalance();
    final totalDebit = rows.fold<double>(0, (s, r) => s + r.debit);
    final totalCredit = rows.fold<double>(0, (s, r) => s + r.credit);
    final journals = store.journalEntries;

    return Scaffold(
      backgroundColor: SqColors.canvas,
      body: Column(
        children: [
          SqTopBar(
            title: sw ? 'Orodha ya akaunti' : 'Chart of Accounts',
            showBack: true,
            showDivider: false,
            actions: [
              SizedBox(
                height: 36,
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: SqColors.primary,
                    foregroundColor: SqColors.onPrimary,
                    shape: const StadiumBorder(),
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    elevation: 0,
                  ),
                  onPressed: () {
                    if (_tab == 0) {
                      _openAccountForm(store);
                    } else {
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const SquareJournalEntryScreen(),
                        ),
                      );
                    }
                  },
                  child: Text(
                    _tab == 0
                        ? (sw ? 'Ongeza' : 'Add account')
                        : (sw ? 'Jarida jipya' : 'New entry'),
                    style: SqText.label.copyWith(color: SqColors.onPrimary),
                  ),
                ),
              ),
            ],
          ),
          SqModeTabs(
            tabs: [
              sw ? 'Akaunti (${rows.length})' : 'Accounts (${rows.length})',
              sw ? 'Jarida (${journals.length})' : 'Journal (${journals.length})',
            ],
            selectedIndex: _tab,
            onSelected: (i) => setState(() => _tab = i),
          ),
          if (_tab == 0) ...[
            IntrinsicHeight(
              child: Row(
                children: [
                  Expanded(
                    child: _LedgerStat(
                      label: sw ? 'JUMLA DENI (DR)' : 'TOTAL DEBIT',
                      value: formatMoney(totalDebit, currency),
                    ),
                  ),
                  VerticalDivider(
                      width: 1, thickness: 1, color: SqColors.divider),
                  Expanded(
                    child: _LedgerStat(
                      label: sw ? 'JUMLA MKOPO (CR)' : 'TOTAL CREDIT',
                      value: formatMoney(totalCredit, currency),
                    ),
                  ),
                ],
              ),
            ),
            Divider(height: 1, thickness: 1, color: SqColors.divider),
            Expanded(
              child: rows.isEmpty
                  ? Center(
                      child: Text(
                        sw ? 'Hakuna shughuli za leja bado' : 'No ledger activity yet',
                        style: SqText.rowSubtitle,
                      ),
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.only(bottom: 28),
                      itemCount: rows.length,
                      itemBuilder: (context, index) {
                        final r = rows[index];
                        final net = (r.debit - r.credit).abs();
                        final side = r.debit >= r.credit ? 'DR' : 'CR';
                        Account? match;
                        for (final a in store.accounts) {
                          if (a.code == r.code) {
                            match = a;
                            break;
                          }
                        }
                        return SqRow(
                          minHeight: 58,
                          leading: SizedBox(
                            width: 44,
                            child: Text(
                              r.code,
                              style: SqText.rowSubtitle.copyWith(
                                fontWeight: FontWeight.w600,
                                color: SqColors.ink,
                              ),
                            ),
                          ),
                          title: r.name,
                          subtitle: match?.type.localized(sw),
                          trailingText: '${formatMoney(net, currency)} $side',
                          showChevron: true,
                          onTap: () =>
                              _showAccountLedger(store, r.code, r.name, match),
                        );
                      },
                    ),
            ),
          ] else ...[
            Expanded(
              child: journals.isEmpty
                  ? Center(
                      child: Text(
                        sw
                            ? 'Hakuna kumbukumbu za jarida'
                            : 'No journal entries yet',
                        style: SqText.rowSubtitle,
                      ),
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.only(bottom: 28),
                      itemCount: journals.length,
                      itemBuilder: (context, index) {
                        final e = journals[index];
                        return SqRow(
                          minHeight: 62,
                          title: e.memo.trim().isNotEmpty
                              ? e.memo.trim()
                              : (sw ? 'Kumbukumbu ya jarida' : 'Journal entry'),
                          subtitle:
                              '${DateFormat('MMM d, y').format(e.date)} · ${e.lines.length} ${sw ? 'mistari' : 'lines'}',
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                formatMoney(e.debitTotal, currency),
                                style: SqText.rowAmount,
                              ),
                              if (e.id != null) ...[
                                const SizedBox(width: 8),
                                GestureDetector(
                                  onTap: () async {
                                    final ok = await showDialog<bool>(
                                      context: context,
                                      builder: (dCtx) => AlertDialog(
                                        title: Text(
                                          sw
                                              ? 'Futa kumbukumbu?'
                                              : 'Delete journal entry?',
                                        ),
                                        content: Text(
                                          sw
                                              ? 'Kumbukumbu hii itaondolewa kwenye leja.'
                                              : 'This entry will be permanently removed from the ledger.',
                                        ),
                                        actions: [
                                          TextButton(
                                            onPressed: () =>
                                                Navigator.of(dCtx).pop(false),
                                            child:
                                                Text(sw ? 'Ghairi' : 'Cancel'),
                                          ),
                                          TextButton(
                                            onPressed: () =>
                                                Navigator.of(dCtx).pop(true),
                                            child: Text(
                                              sw ? 'Futa' : 'Delete',
                                              style: TextStyle(
                                                color: SqColors.negativeFg,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    );
                                    if (ok != true) return;
                                    await store.deleteJournalEntry(e.id!);
                                    if (!context.mounted) return;
                                    showSqToast(
                                      context,
                                      sw
                                          ? 'Kumbukumbu imefutwa'
                                          : 'Entry deleted',
                                    );
                                  },
                                  child: Icon(
                                    Icons.delete_outline_rounded,
                                    size: 18,
                                    color: SqColors.negativeFg,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        );
                      },
                    ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Brand-new 100% Square POS Mobile Manual Journal Entry screen.
class SquareJournalEntryScreen extends StatefulWidget {
  const SquareJournalEntryScreen({super.key});

  @override
  State<SquareJournalEntryScreen> createState() =>
      _SquareJournalEntryScreenState();
}

class _DraftLine {
  int? accountId;
  bool isDebit = true;
  final TextEditingController amountCtrl = TextEditingController();

  double get amount =>
      double.tryParse(amountCtrl.text.trim().replaceAll(',', '')) ?? 0;
  double get debit => isDebit ? amount : 0;
  double get credit => isDebit ? 0 : amount;
}

class _SquareJournalEntryScreenState extends State<SquareJournalEntryScreen> {
  final TextEditingController _memoCtrl = TextEditingController();
  DateTime _entryDate = DateTime.now();
  final List<_DraftLine> _lines = [
    _DraftLine()..isDebit = true,
    _DraftLine()..isDebit = false,
  ];
  bool _saving = false;

  @override
  void dispose() {
    _memoCtrl.dispose();
    for (final l in _lines) {
      l.amountCtrl.dispose();
    }
    super.dispose();
  }

  double get _debitTotal => _lines.fold<double>(0, (s, l) => s + l.debit);
  double get _creditTotal => _lines.fold<double>(0, (s, l) => s + l.credit);
  bool get _balanced =>
      _debitTotal > 0 && (_debitTotal - _creditTotal).abs() < 0.01;

  Future<void> _save() async {
    if (_saving) return;
    final store = context.read<PosLocalStore>();
    final sw = store.languageCode == 'sw';

    final valid =
        _lines.where((l) => l.accountId != null && l.amount > 0).toList();
    if (valid.length < 2) {
      showSqToast(
        context,
        sw
            ? 'Weka angalau mistari 2 yenye akaunti na kiasi'
            : 'Add at least 2 lines with an account and amount',
        isError: true,
      );
      return;
    }
    if (!_balanced) {
      showSqToast(
        context,
        sw ? 'Deni lazima lilingane na mkopo' : 'Debit must equal credit',
        isError: true,
      );
      return;
    }

    setState(() => _saving = true);
    try {
      await store.saveJournalEntry(
        JournalEntry(
          date: _entryDate,
          memo: _memoCtrl.text.trim(),
          createdBy: store.currentUser?.name ?? store.profile.ownerName,
          lines: valid
              .map(
                (l) => JournalLine(
                  accountId: l.accountId,
                  debit: l.debit,
                  credit: l.credit,
                ),
              )
              .toList(),
        ),
      );
      if (!mounted) return;
      showSqToast(
        context,
        sw ? 'Kumbukumbu imehifadhiwa' : 'Journal entry posted',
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
    final store = context.watch<PosLocalStore>();
    final sw = store.languageCode == 'sw';
    final currency = store.profile.currency;
    final accounts = store.accounts;

    return Scaffold(
      backgroundColor: SqColors.canvas,
      body: Column(
        children: [
          SqModalHeader(
            title: sw ? 'Andika jarida' : 'New journal entry',
            actionLabel: _saving
                ? (sw ? 'Inahifadhi…' : 'Saving…')
                : (sw ? 'Hifadhi' : 'Post'),
            onAction: _saving ? null : _save,
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.only(bottom: 28),
              children: [
                Container(
                  color: SqColors.canvas,
                  child: Column(
                    children: [
                      SqRow(
                        minHeight: 54,
                        title: sw ? 'Tarehe ya jarida' : 'Entry date',
                        trailingText: DateFormat('MMM d, y').format(_entryDate),
                        showChevron: true,
                        onTap: () async {
                          final picked = await showDatePicker(
                            context: context,
                            initialDate: _entryDate,
                            firstDate: DateTime(2020),
                            lastDate: DateTime.now().add(
                              const Duration(days: 30),
                            ),
                          );
                          if (picked != null && mounted) {
                            setState(() => _entryDate = picked);
                          }
                        },
                      ),
                      Padding(
                        padding: const EdgeInsets.all(16),
                        child: TextField(
                          controller: _memoCtrl,
                          decoration: InputDecoration(
                            labelText: sw ? 'Maelezo (Memo)' : 'Memo',
                            hintText: sw
                                ? 'mf. Mizania ya kuanzia, marekebisho…'
                                : 'e.g. Opening balance, adjustment…',
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                SqSectionHeader(
                  title: sw ? 'MISTARI YA JARIDA' : 'JOURNAL LINES',
                  subtleBackground: true,
                ),
                for (var i = 0; i < _lines.length; i++)
                  Container(
                    color: SqColors.canvas,
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
                    margin: const EdgeInsets.only(bottom: 1),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Text(
                              '${sw ? 'Mstari' : 'Line'} ${i + 1}',
                              style: SqText.sectionLabel,
                            ),
                            const Spacer(),
                            SqFilterChip(
                              label: 'DR',
                              selected: _lines[i].isDebit,
                              onTap: () =>
                                  setState(() => _lines[i].isDebit = true),
                            ),
                            const SizedBox(width: 6),
                            SqFilterChip(
                              label: 'CR',
                              selected: !_lines[i].isDebit,
                              onTap: () =>
                                  setState(() => _lines[i].isDebit = false),
                            ),
                            if (_lines.length > 2) ...[
                              const SizedBox(width: 8),
                              GestureDetector(
                                onTap: () {
                                  final removed = _lines.removeAt(i);
                                  setState(() {});
                                  WidgetsBinding.instance.addPostFrameCallback(
                                    (_) => removed.amountCtrl.dispose(),
                                  );
                                },
                                child: Icon(Icons.close_rounded,
                                    size: 18, color: SqColors.inkSecondary),
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 10),
                        DropdownButtonFormField<int>(
                          initialValue: _lines[i].accountId,
                          isExpanded: true,
                          decoration: InputDecoration(
                            labelText: sw ? 'Akaunti' : 'Account',
                          ),
                          items: accounts
                              .where((a) => a.id != null)
                              .map(
                                (a) => DropdownMenuItem<int>(
                                  value: a.id!,
                                  child: Text(
                                    '${a.code} · ${a.name}',
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              )
                              .toList(),
                          onChanged: (v) =>
                              setState(() => _lines[i].accountId = v),
                        ),
                        const SizedBox(height: 10),
                        TextField(
                          controller: _lines[i].amountCtrl,
                          keyboardType: const TextInputType.numberWithOptions(
                              decimal: true),
                          style: SqText.rowAmount,
                          onChanged: (_) => setState(() {}),
                          decoration: InputDecoration(
                            labelText: sw ? 'Kiasi' : 'Amount',
                            prefixText: '$currency ',
                          ),
                        ),
                      ],
                    ),
                  ),
                Container(
                  color: SqColors.canvas,
                  padding: const EdgeInsets.all(16),
                  child: SqSecondaryPillButton(
                    height: 42,
                    label: sw ? '+ Ongeza mstari' : '+ Add line',
                    onPressed: () => setState(() => _lines.add(_DraftLine())),
                  ),
                ),
              ],
            ),
          ),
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
                  Row(
                    children: [
                      Text(
                        'DR ${formatMoney(_debitTotal, currency)}',
                        style: SqText.rowSubtitle,
                      ),
                      const SizedBox(width: 12),
                      Text(
                        'CR ${formatMoney(_creditTotal, currency)}',
                        style: SqText.rowSubtitle,
                      ),
                      const Spacer(),
                      Text(
                        _balanced
                            ? (sw ? 'Imelingana' : 'Balanced')
                            : (sw ? 'Haijalingana' : 'Unbalanced'),
                        style: SqText.label.copyWith(
                          color: _balanced
                              ? SqColors.positiveFg
                              : SqColors.negativeFg,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  SqPrimaryPillButton(
                    label: _saving
                        ? (sw ? 'Inahifadhi…' : 'Posting…')
                        : (sw ? 'Hifadhi kumbukumbu' : 'Post journal entry'),
                    onPressed: _saving ? null : _save,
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

/// Brand-new 100% Square POS Mobile Fixed Assets register screen.
class SquareFixedAssetsScreen extends StatelessWidget {
  const SquareFixedAssetsScreen({super.key});

  Future<void> _openForm(
    BuildContext context,
    PosLocalStore store, [
    FixedAsset? existing,
  ]) async {
    final sw = store.languageCode == 'sw';
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final catCtrl = TextEditingController(text: existing?.category ?? '');
    final costCtrl = TextEditingController(
      text: existing == null ? '' : existing.cost.toStringAsFixed(0),
    );
    final salvageCtrl = TextEditingController(
      text: existing == null ? '0' : existing.salvageValue.toStringAsFixed(0),
    );
    final lifeCtrl = TextEditingController(
      text: '${existing?.usefulLifeYears ?? 5}',
    );
    var purchaseDate = existing?.purchaseDate ?? DateTime.now();

    final saved = await showModalBottomSheet<FixedAsset>(
      context: context,
      isScrollControlled: true,
      backgroundColor: SqColors.surface,
      builder: (ctx) => SqSheetScope(
        disposables: [nameCtrl, catCtrl, costCtrl, salvageCtrl, lifeCtrl],
        builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModal) => Padding(
          padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
          child: SafeArea(
            top: false,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SqModalHeader(
                    title: existing == null
                        ? (sw ? 'Ongeza mali' : 'Add fixed asset')
                        : (sw ? 'Hariri mali' : 'Edit fixed asset'),
                    actionLabel: sw ? 'Hifadhi' : 'Save',
                    onAction: () {
                      final name = nameCtrl.text.trim();
                      final cost = double.tryParse(
                              costCtrl.text.trim().replaceAll(',', '')) ??
                          0;
                      final salvage = double.tryParse(
                              salvageCtrl.text.trim().replaceAll(',', '')) ??
                          0;
                      final life = int.tryParse(lifeCtrl.text.trim()) ?? 0;
                      if (name.isEmpty ||
                          cost <= 0 ||
                          salvage < 0 ||
                          salvage > cost ||
                          life <= 0) {
                        return;
                      }
                      Navigator.of(ctx).pop(
                        FixedAsset(
                          id: existing?.id,
                          name: name,
                          category: catCtrl.text.trim(),
                          purchaseDate: purchaseDate,
                          cost: cost,
                          salvageValue: salvage,
                          usefulLifeYears: life,
                        ),
                      );
                    },
                  ),
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        TextField(
                          controller: nameCtrl,
                          textCapitalization: TextCapitalization.words,
                          decoration: InputDecoration(
                            labelText: sw ? 'Jina la mali *' : 'Asset name *',
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: catCtrl,
                          decoration: InputDecoration(
                            labelText: sw ? 'Kundi' : 'Category',
                            hintText: sw
                                ? 'Vifaa, samani, gari…'
                                : 'Equipment, furniture, vehicle…',
                          ),
                        ),
                        const SizedBox(height: 12),
                        SqRow(
                          minHeight: 50,
                          title: sw ? 'Tarehe ya ununuzi' : 'Purchase date',
                          trailingText:
                              DateFormat('MMM d, y').format(purchaseDate),
                          showChevron: true,
                          onTap: () async {
                            final p = await showDatePicker(
                              context: ctx,
                              initialDate: purchaseDate,
                              firstDate: DateTime(2000),
                              lastDate: DateTime.now(),
                            );
                            if (p != null) setModal(() => purchaseDate = p);
                          },
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: costCtrl,
                          keyboardType: const TextInputType.numberWithOptions(
                              decimal: true),
                          style: SqText.rowAmount,
                          decoration: InputDecoration(
                            labelText: sw
                                ? 'Gharama ya ununuzi *'
                                : 'Purchase cost *',
                          ),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: salvageCtrl,
                                keyboardType:
                                    const TextInputType.numberWithOptions(
                                        decimal: true),
                                style: SqText.rowAmount,
                                decoration: InputDecoration(
                                  labelText: sw ? 'Mabaki' : 'Salvage value',
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: TextField(
                                controller: lifeCtrl,
                                keyboardType: TextInputType.number,
                                style: SqText.rowAmount,
                                decoration: InputDecoration(
                                  labelText: sw ? 'Miaka' : 'Useful life (yrs)',
                                ),
                              ),
                            ),
                          ],
                        ),
                        if (existing?.id != null) ...[
                          const SizedBox(height: 16),
                          SqSecondaryPillButton(
                            label: sw ? 'Futa mali' : 'Delete asset',
                            destructive: true,
                            onPressed: () async {
                              Navigator.of(ctx).pop();
                              await store.deleteFixedAsset(existing!.id!);
                              if (context.mounted) {
                                showSqToast(
                                  context,
                                  sw ? 'Mali imefutwa' : 'Asset deleted',
                                );
                              }
                            },
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
      ),
    );

    if (saved != null && context.mounted) {
      await store.saveFixedAsset(saved);
      if (context.mounted) {
        showSqToast(
          context,
          sw ? 'Mali imehifadhiwa' : 'Asset saved',
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    SqThemeScope.watch(context);
    final store = context.watch<PosLocalStore>();
    final sw = store.languageCode == 'sw';
    final currency = store.profile.currency;

    final assets = store.fixedAssets;
    final totalNbv = assets.fold<double>(0, (s, a) => s + a.netBookValue());
    final totalCost = assets.fold<double>(0, (s, a) => s + a.cost);

    return Scaffold(
      backgroundColor: SqColors.canvas,
      body: Column(
        children: [
          SqTopBar(
            title: sw ? 'Mali za kudumu' : 'Fixed Assets',
            showBack: true,
            actions: [
              SizedBox(
                height: 36,
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: SqColors.primary,
                    foregroundColor: SqColors.onPrimary,
                    shape: const StadiumBorder(),
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    elevation: 0,
                  ),
                  onPressed: () => _openForm(context, store),
                  child: Text(
                    sw ? 'Ongeza' : 'Add asset',
                    style: SqText.label.copyWith(color: SqColors.onPrimary),
                  ),
                ),
              ),
            ],
          ),
          IntrinsicHeight(
            child: Row(
              children: [
                Expanded(
                  child: _LedgerStat(
                    label: sw ? 'THAMANI YA SASA (NBV)' : 'NET BOOK VALUE',
                    value: formatMoney(totalNbv, currency),
                  ),
                ),
                VerticalDivider(
                    width: 1, thickness: 1, color: SqColors.divider),
                Expanded(
                  child: _LedgerStat(
                    label: sw ? 'GHARAMA YA AWALI' : 'ORIGINAL COST',
                    value: formatMoney(totalCost, currency),
                  ),
                ),
              ],
            ),
          ),
          Divider(height: 1, thickness: 1, color: SqColors.divider),
          Expanded(
            child: assets.isEmpty
                ? Center(
                    child: Text(
                      sw
                          ? 'Hakuna mali zilizosajiliwa'
                          : 'No fixed assets registered',
                      style: SqText.rowSubtitle,
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.only(bottom: 28),
                    itemCount: assets.length,
                    itemBuilder: (context, index) {
                      final a = assets[index];
                      return SqRow(
                        minHeight: 62,
                        title: a.name,
                        subtitle: [
                          if (a.category.trim().isNotEmpty) a.category.trim(),
                          '${a.usefulLifeYears} ${sw ? 'miaka' : 'yrs'}',
                          '${sw ? 'Gharama' : 'Cost'} ${formatMoney(a.cost, currency)}',
                        ].join(' · '),
                        trailingText: formatMoney(a.netBookValue(), currency),
                        showChevron: true,
                        onTap: () => _openForm(context, store, a),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

/// Brand-new 100% Square POS Mobile Bank Reconciliation screen.
class SquareBankReconciliationScreen extends StatefulWidget {
  const SquareBankReconciliationScreen({super.key});

  @override
  State<SquareBankReconciliationScreen> createState() =>
      _SquareBankReconciliationScreenState();
}

class _SquareBankReconciliationScreenState
    extends State<SquareBankReconciliationScreen> {
  String _filter = 'all'; // all, open, matched

  Future<void> _addLine(PosLocalStore store) async {
    final sw = store.languageCode == 'sw';
    final descCtrl = TextEditingController();
    final amtCtrl = TextEditingController();
    final refCtrl = TextEditingController();
    final accCtrl = TextEditingController(text: 'Bank');
    var inflow = true;
    var txDate = DateTime.now();

    final tx = await showModalBottomSheet<BankTransaction>(
      context: context,
      isScrollControlled: true,
      backgroundColor: SqColors.surface,
      builder: (ctx) => SqSheetScope(
        disposables: [descCtrl, amtCtrl, refCtrl, accCtrl],
        builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModal) => Padding(
          padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
          child: SafeArea(
            top: false,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SqModalHeader(
                    title: sw ? 'Ongeza mstari wa benki' : 'Add statement line',
                    actionLabel: sw ? 'Hifadhi' : 'Save',
                    onAction: () {
                      final desc = descCtrl.text.trim();
                      final raw = double.tryParse(
                              amtCtrl.text.trim().replaceAll(',', '')) ??
                          0;
                      if (desc.isEmpty || raw <= 0) return;
                      Navigator.of(ctx).pop(
                        BankTransaction(
                          date: txDate,
                          description: desc,
                          amount: inflow ? raw : -raw,
                          reference: refCtrl.text.trim(),
                          accountName: accCtrl.text.trim().isEmpty
                              ? 'Bank'
                              : accCtrl.text.trim(),
                        ),
                      );
                    },
                  ),
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        SqRow(
                          minHeight: 48,
                          title: sw ? 'Tarehe' : 'Date',
                          trailingText: DateFormat('MMM d, y').format(txDate),
                          showChevron: true,
                          onTap: () async {
                            final picked = await showDatePicker(
                              context: ctx,
                              initialDate: txDate,
                              firstDate: DateTime(2020),
                              lastDate: DateTime.now().add(
                                const Duration(days: 30),
                              ),
                            );
                            if (picked != null) setModal(() => txDate = picked);
                          },
                        ),
                        const SizedBox(height: 12),
                        SqSegmentedControl<bool>(
                          value: inflow,
                          options: [
                            (
                              value: true,
                              label: sw ? 'Pesa imeingia' : 'Money in',
                            ),
                            (
                              value: false,
                              label: sw ? 'Pesa imetoka' : 'Money out',
                            ),
                          ],
                          onChanged: (v) => setModal(() => inflow = v),
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: descCtrl,
                          decoration: InputDecoration(
                            labelText: sw ? 'Maelezo *' : 'Description *',
                            hintText: sw
                                ? 'mf. Amana ya M-Pesa'
                                : 'e.g. M-Pesa deposit',
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: amtCtrl,
                          keyboardType: const TextInputType.numberWithOptions(
                              decimal: true),
                          style: SqText.rowAmount,
                          decoration: InputDecoration(
                            labelText: sw ? 'Kiasi *' : 'Amount *',
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: refCtrl,
                          decoration: InputDecoration(
                            labelText:
                                sw ? 'Rejea (hiari)' : 'Reference (optional)',
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: accCtrl,
                          decoration: InputDecoration(
                            labelText: sw ? 'Akaunti' : 'Account name',
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
      ),
    );

    if (tx != null && mounted) {
      await store.addBankTransaction(tx);
      if (mounted) {
        showSqToast(
          context,
          sw ? 'Mstari umeongezwa' : 'Statement line added',
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    SqThemeScope.watch(context);
    final store = context.watch<PosLocalStore>();
    final sw = store.languageCode == 'sw';
    final currency = store.profile.currency;

    final all = [...store.bankTransactions]
      ..sort((a, b) => b.date.compareTo(a.date));
    final openCount = all.where((e) => !e.matched).length;
    final matchedCount = all.length - openCount;
    final visible = switch (_filter) {
      'open' => all.where((e) => !e.matched).toList(),
      'matched' => all.where((e) => e.matched).toList(),
      _ => all,
    };
    final net = all.fold<double>(0, (s, e) => s + e.amount);

    return Scaffold(
      backgroundColor: SqColors.canvas,
      body: Column(
        children: [
          SqTopBar(
            title: sw ? 'Ulinganisho wa benki' : 'Bank Reconciliation',
            showBack: true,
            showDivider: false,
            actions: [
              if (openCount > 0) ...[
                SqSecondaryPillButton(
                  height: 36,
                  label: sw ? 'Oanisha' : 'Auto-match',
                  onPressed: () async {
                    final matched = await store.autoMatchBankTransactions();
                    if (!context.mounted) return;
                    showSqToast(
                      context,
                      matched > 0
                          ? (sw
                              ? 'Mistari $matched imeoanishwa'
                              : 'Matched $matched statement line${matched == 1 ? '' : 's'}')
                          : (sw
                              ? 'Hakuna mistari mipya inayolingana'
                              : 'No new matching transactions found'),
                    );
                  },
                ),
                const SizedBox(width: 8),
              ],
              SizedBox(
                height: 36,
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: SqColors.primary,
                    foregroundColor: SqColors.onPrimary,
                    shape: const StadiumBorder(),
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    elevation: 0,
                  ),
                  onPressed: () => _addLine(store),
                  child: Text(
                    sw ? 'Ongeza' : 'Add line',
                    style: SqText.label.copyWith(color: SqColors.onPrimary),
                  ),
                ),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  SqFilterChip(
                    label: '${sw ? 'Zote' : 'All'} (${all.length})',
                    selected: _filter == 'all',
                    onTap: () => setState(() => _filter = 'all'),
                  ),
                  const SizedBox(width: 8),
                  SqFilterChip(
                    label: '${sw ? 'Wazi' : 'Open'} ($openCount)',
                    dotColor: openCount > 0 ? SqColors.negativeFg : null,
                    selected: _filter == 'open',
                    onTap: () => setState(() => _filter = 'open'),
                  ),
                  const SizedBox(width: 8),
                  SqFilterChip(
                    label: '${sw ? 'Zimeoanishwa' : 'Matched'} ($matchedCount)',
                    selected: _filter == 'matched',
                    onTap: () => setState(() => _filter = 'matched'),
                  ),
                ],
              ),
            ),
          ),
          Divider(height: 1, thickness: 1, color: SqColors.divider),
          IntrinsicHeight(
            child: Row(
              children: [
                Expanded(
                  child: _LedgerStat(
                    label: sw ? 'MTIRIRIKO HALISI' : 'NET STATEMENT',
                    value: formatMoney(net, currency),
                  ),
                ),
                VerticalDivider(
                    width: 1, thickness: 1, color: SqColors.divider),
                Expanded(
                  child: _LedgerStat(
                    label: sw ? 'HAZIJAOANISHWA' : 'UNMATCHED',
                    value: '$openCount',
                  ),
                ),
              ],
            ),
          ),
          Divider(height: 1, thickness: 1, color: SqColors.divider),
          Expanded(
            child: visible.isEmpty
                ? Center(
                    child: Text(
                      sw ? 'Hakuna mistari ya benki' : 'No statement lines',
                      style: SqText.rowSubtitle,
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.only(bottom: 28),
                    itemCount: visible.length,
                    itemBuilder: (context, index) {
                      final e = visible[index];
                      return SqRow(
                        minHeight: 62,
                        leading: Icon(
                          e.matched
                              ? Icons.check_circle_rounded
                              : Icons.radio_button_unchecked_rounded,
                          size: 20,
                          color: e.matched
                              ? SqColors.positiveFg
                              : SqColors.inkTertiary,
                        ),
                        title: e.description.trim().isNotEmpty
                            ? e.description.trim()
                            : e.accountName,
                        subtitle: [
                          DateFormat('MMM d, y').format(e.date),
                          e.accountName,
                          if (e.reference.trim().isNotEmpty) e.reference.trim(),
                        ].join(' · '),
                        trailing: Text(
                          '${e.isInflow ? '+' : '−'}${formatMoney(e.amount.abs(), currency)}',
                          style: SqText.rowAmount.copyWith(
                            color: e.isInflow
                                ? SqColors.positiveFg
                                : SqColors.negativeFg,
                          ),
                        ),
                        onTap: e.id == null
                            ? null
                            : () => store.setBankTransactionMatched(
                                e.id!, !e.matched),
                        onLongPress: e.id == null
                            ? null
                            : () async {
                                final ok = await showDialog<bool>(
                                  context: context,
                                  builder: (dCtx) => AlertDialog(
                                    title: Text(
                                      sw
                                          ? 'Futa mstari wa benki?'
                                          : 'Delete statement line?',
                                    ),
                                    content: Text(
                                      sw
                                          ? 'Ondoa "${e.description}" kwenye orodha ya ulinganisho?'
                                          : 'Remove "${e.description}" from bank reconciliation?',
                                    ),
                                    actions: [
                                      TextButton(
                                        onPressed: () =>
                                            Navigator.of(dCtx).pop(false),
                                        child: Text(sw ? 'Ghairi' : 'Cancel'),
                                      ),
                                      TextButton(
                                        onPressed: () =>
                                            Navigator.of(dCtx).pop(true),
                                        child: Text(
                                          sw ? 'Futa' : 'Delete',
                                          style: TextStyle(
                                            color: SqColors.negativeFg,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                );
                                if (ok != true) return;
                                await store.deleteBankTransaction(e.id!);
                                if (!context.mounted) return;
                                showSqToast(
                                  context,
                                  sw ? 'Mstari umefutwa' : 'Line deleted',
                                );
                              },
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

class _LedgerStat extends StatelessWidget {
  const _LedgerStat({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: SqText.sectionLabel),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(value, style: SqText.kpiValue.copyWith(fontSize: 17)),
          ),
        ],
      ),
    );
  }
}
