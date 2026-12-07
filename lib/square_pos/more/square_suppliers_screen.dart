import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../service/pos_local_store.dart';
import '../../service/supplier_model.dart';
import '../../utils/currency_formatter.dart';
import '../core/square_core.dart';
import 'square_receiving_screen.dart';
import 'square_supplier_detail_screen.dart';

/// Brand-new 100% Square POS Mobile Suppliers & Stock Receiving directory.
class SquareSuppliersScreen extends StatefulWidget {
  const SquareSuppliersScreen({super.key});

  @override
  State<SquareSuppliersScreen> createState() => _SquareSuppliersScreenState();
}

class _SquareSuppliersScreenState extends State<SquareSuppliersScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    SqThemeScope.watch(context);
    final store = context.watch<PosLocalStore>();
    final sw = store.languageCode == 'sw';
    final currency = store.profile.currency;

    final suppliers = store.suppliers;
    final q = _query.trim().toLowerCase();
    final filtered = q.isEmpty
        ? suppliers
        : suppliers
            .where((s) =>
                s.name.toLowerCase().contains(q) ||
                s.phone.toLowerCase().contains(q) ||
                s.email.toLowerCase().contains(q))
            .toList();

    final totalPayable = suppliers.fold<double>(
      0,
      (sum, s) => sum + store.supplierBalance(s.id ?? 0),
    );
    final totalReceived = store.receivings.fold<double>(
      0,
      (sum, r) => sum + r.total,
    );

    return Scaffold(
      backgroundColor: SqColors.canvas,
      body: Column(
        children: [
          SqTopBar(
            title: sw ? 'Wasambazaji' : 'Suppliers',
            showBack: true,
            showDivider: false,
            actions: [
              SqSecondaryPillButton(
                height: 36,
                label: sw ? 'Pokea mzigo' : 'Receive',
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                        builder: (_) => const SquareReceivingHistoryScreen()),
                  );
                },
              ),
              const SizedBox(width: 8),
              FilledButton(
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<Supplier>(
                        builder: (_) => const SquareSupplierFormScreen()),
                  );
                },
                style: FilledButton.styleFrom(
                  backgroundColor: SqColors.primary,
                  foregroundColor: SqColors.onPrimary,
                  minimumSize: const Size(0, 36),
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  shape: const StadiumBorder(),
                  textStyle: SqText.button.copyWith(fontSize: 13),
                ),
                child: Text(sw ? 'Ongeza' : 'Add'),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
            child: SqSearchField(
              controller: _searchCtrl,
              hintText: sw ? 'Tafuta msambazaji' : 'Search suppliers',
              onChanged: (v) => setState(() => _query = v),
              onClear: () => setState(() => _query = ''),
            ),
          ),
          Divider(height: 1, thickness: 1, color: SqColors.divider),
          IntrinsicHeight(
            child: Row(
              children: [
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(sw ? 'MADENI YA KULIPA' : 'TOTAL PAYABLE',
                            style: SqText.sectionLabel),
                        const SizedBox(height: 4),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text(
                            formatMoney(totalPayable, currency),
                            style: SqText.kpiValue.copyWith(
                              fontSize: 18,
                              color: totalPayable > 0
                                  ? SqColors.negativeFg
                                  : SqColors.ink,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                VerticalDivider(
                    width: 1, thickness: 1, color: SqColors.divider),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(sw ? 'MIZIGO ILIYOINGIA' : 'RECEIVED TOTAL',
                            style: SqText.sectionLabel),
                        const SizedBox(height: 4),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text(
                            formatMoney(totalReceived, currency),
                            style: SqText.kpiValue.copyWith(fontSize: 18),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          Divider(height: 1, thickness: 1, color: SqColors.divider),
          Expanded(
            child: filtered.isEmpty
                ? Center(
                    child: Text(
                      sw ? 'Hakuna wasambazaji' : 'No suppliers yet',
                      style: SqText.rowSubtitle.copyWith(fontSize: 15),
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.only(bottom: 24),
                    itemCount: filtered.length,
                    itemBuilder: (context, index) {
                      final s = filtered[index];
                      final bal = store.supplierBalance(s.id ?? 0);
                      return SqRow(
                        minHeight: 62,
                        leading: SqMonogram(name: s.name, size: 40),
                        title: s.name,
                        subtitle: s.phone.trim().isNotEmpty
                            ? s.phone.trim()
                            : (s.email.trim().isNotEmpty
                                ? s.email.trim()
                                : null),
                        trailing: bal > 0
                            ? Text(
                                formatMoney(bal, currency),
                                style: SqText.rowAmount
                                    .copyWith(color: SqColors.negativeFg),
                              )
                            : null,
                        showChevron: true,
                        onTap: s.id == null
                            ? null
                            : () {
                                Navigator.of(context).push(
                                  MaterialPageRoute<void>(
                                    builder: (_) => SquareSupplierDetailScreen(
                                        supplierId: s.id!),
                                  ),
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
