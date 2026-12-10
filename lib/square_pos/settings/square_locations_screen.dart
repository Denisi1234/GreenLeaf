import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../service/pos_local_store.dart';
import '../../service/pos_order_models.dart';
import '../../service/store_models.dart';
import '../../ui/products/inventory_product_item.dart';
import '../../utils/currency_formatter.dart';
import '../../utils/quantity_formatter.dart';
import '../core/square_core.dart';
import '../reports/square_reports_hub_screen.dart';

/// Square POS Mobile Multi-Store Locations hub:
/// - Branch directory with live sales, catalog size & low-stock indicators
/// - Create branch with optional catalog & stock copy from the active location
/// - Instant branch switching, rename/edit, delete, cross-branch stock transfers,
///   and shortcut to Multi-Store comparison reports.
class SquareLocationsScreen extends StatefulWidget {
  const SquareLocationsScreen({super.key});

  @override
  State<SquareLocationsScreen> createState() => _SquareLocationsScreenState();
}

class _SquareLocationsScreenState extends State<SquareLocationsScreen> {
  Map<String, _BranchStats> _statsByStore = const <String, _BranchStats>{};
  bool _loadingSnapshots = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _refreshSnapshots());
  }

  Future<void> _refreshSnapshots() async {
    if (!mounted || _loadingSnapshots) return;
    setState(() => _loadingSnapshots = true);
    try {
      final store = context.read<PosLocalStore>();
      final snaps = await store.loadAllStoreSnapshots();
      if (!mounted) return;
      final next = <String, _BranchStats>{};
      for (final snap in snaps) {
        final orders = snap.orders.whereType<CompletedOrder>().where(
              (o) => !o.isReversed,
            );
        var salesTotal = 0.0;
        var salesCount = 0;
        for (final order in orders) {
          salesTotal += order.total;
          salesCount++;
        }
        final items = snap.inventory.whereType<InventoryProductItem>().toList();
        final lowCount = items
            .where((i) => i.stockState != InventoryStockState.inStock)
            .length;
        next[snap.store.id] = _BranchStats(
          salesTotal: salesTotal,
          salesCount: salesCount,
          productCount: items.length,
          lowStockCount: lowCount,
        );
      }
      setState(() => _statsByStore = next);
    } catch (_) {
      // Keep UI responsive even if snapshots fail during store transitions.
    } finally {
      if (mounted) setState(() => _loadingSnapshots = false);
    }
  }

  Future<void> _openForm(
    BuildContext context,
    PosLocalStore store, [
    Store? existing,
  ]) async {
    final sw = store.languageCode == 'sw';
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final addrCtrl = TextEditingController(text: existing?.address ?? '');
    final contactCtrl = TextEditingController(text: existing?.contact ?? '');
    final hasActiveProducts = existing == null && store.inventory.isNotEmpty;
    var copyProducts = false;
    var copyStock = false;

    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: SqColors.surface,
      builder: (ctx) => SqSheetScope(
        disposables: [nameCtrl, addrCtrl, contactCtrl],
        builder: (ctx) => StatefulBuilder(
          builder: (ctx, setSheetState) => Padding(
            padding:
                EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
            child: SafeArea(
              top: false,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SqModalHeader(
                      title: existing == null
                          ? (sw ? 'Ongeza tawi' : 'Add location')
                          : (sw ? 'Hariri tawi' : 'Edit location'),
                      actionLabel: sw ? 'Hifadhi' : 'Save',
                      onAction: () => Navigator.of(ctx).pop(true),
                    ),
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        children: [
                          TextField(
                            controller: nameCtrl,
                            autofocus: true,
                            textCapitalization: TextCapitalization.words,
                            decoration: InputDecoration(
                              labelText:
                                  sw ? 'Jina la duka *' : 'Location name *',
                              hintText: sw
                                  ? 'mf. Tawi Kuu, Duka la Mjini'
                                  : 'e.g. Main Branch',
                            ),
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            controller: addrCtrl,
                            textCapitalization: TextCapitalization.sentences,
                            decoration: InputDecoration(
                              labelText: sw ? 'Anwani / Eneo' : 'Address',
                            ),
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            controller: contactCtrl,
                            decoration: InputDecoration(
                              labelText: sw ? 'Mawasiliano' : 'Phone or email',
                            ),
                          ),
                          if (hasActiveProducts) ...[
                            const SizedBox(height: 14),
                            Container(
                              decoration: BoxDecoration(
                                color: SqColors.surfaceSubtle,
                                borderRadius: BorderRadius.circular(SqRadius.md),
                                border: Border.all(color: SqColors.border),
                              ),
                              child: Column(
                                children: [
                                  SqSwitchRow(
                                    title: sw
                                        ? 'Nakili orodha ya bidhaa'
                                        : 'Copy product catalog',
                                    subtitle: sw
                                        ? 'Bidhaa ${store.inventory.length} kutoka ${store.activeStoreName}'
                                        : '${store.inventory.length} items from ${store.activeStoreName}',
                                    value: copyProducts,
                                    showDivider: copyProducts,
                                    onChanged: (v) => setSheetState(() {
                                      copyProducts = v;
                                      if (!v) copyStock = false;
                                    }),
                                  ),
                                  if (copyProducts)
                                    SqSwitchRow(
                                      title: sw
                                          ? 'Jumuisha idadi ya stoo'
                                          : 'Include current stock levels',
                                      subtitle: sw
                                          ? 'Zima ili kuanza tawi jipya na stoo 0'
                                          : 'Leave off to start branch with 0 stock',
                                      value: copyStock,
                                      showDivider: false,
                                      onChanged: (v) =>
                                          setSheetState(() => copyStock = v),
                                    ),
                                ],
                              ),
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

    final name = nameCtrl.text.trim();
    final address = addrCtrl.text.trim();
    final contact = contactCtrl.text.trim();

    if (ok != true || name.isEmpty || !context.mounted) return;
    try {
      if (existing == null) {
        await store.createStore(
          name: name,
          address: address,
          contact: contact,
          copyProductsFromStoreId: copyProducts ? store.activeStoreId : null,
          copyStockQuantities: copyStock,
        );
      } else {
        await store.saveStore(
          existing.copyWith(
            name: name,
            address: address,
            contact: contact,
          ),
        );
      }
      unawaited(_refreshSnapshots());
      if (context.mounted) {
        showSqToast(
          context,
          existing == null
              ? (sw ? 'Tawi limeongezwa' : 'Location added')
              : (sw ? 'Tawi limesasishwa' : 'Location updated'),
        );
      }
    } catch (e) {
      if (context.mounted) showSqToast(context, e.toString(), isError: true);
    }
  }

  Future<void> _openStockTransfer(
    BuildContext context,
    PosLocalStore store, {
    String? initialFromId,
    String? initialToId,
  }) async {
    final transferred = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: SqColors.surface,
      builder: (_) => _StockTransferSheet(
        initialFromId: initialFromId ?? store.activeStoreId,
        initialToId: initialToId,
      ),
    );
    if (transferred == true && mounted) {
      unawaited(_refreshSnapshots());
    }
  }

  Future<void> _openLocationActions(
    BuildContext context,
    PosLocalStore store,
    Store item,
    bool isActive,
    bool canDelete,
    bool canManageSettings,
    bool canManageInventory,
  ) async {
    final sw = store.languageCode == 'sw';
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: SqColors.surface,
      builder: (ctx) => SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SqModalHeader(
              title: item.name.trim().isEmpty ? item.id : item.name.trim(),
              subtitle: isActive ? (sw ? 'Inatumika sasa' : 'Active') : null,
            ),
            if (!isActive)
              SqRow(
                leading: Icon(Icons.swap_horiz_rounded,
                    size: 20, color: SqColors.ink),
                title: sw ? 'Hamia kwenye tawi hili' : 'Switch to this location',
                onTap: () async {
                  Navigator.of(ctx).pop();
                  await store.switchStore(item.id);
                  unawaited(_refreshSnapshots());
                  if (context.mounted) {
                    showSqToast(
                      context,
                      sw
                          ? 'Umehamia ${item.name}'
                          : 'Switched to ${item.name}',
                    );
                  }
                },
              ),
            if (canManageInventory && store.stores.length > 1)
              SqRow(
                leading: Icon(Icons.local_shipping_outlined,
                    size: 20, color: SqColors.ink),
                title: sw ? 'Hamisha stoo' : 'Transfer stock',
                subtitle: sw
                    ? (isActive
                        ? 'Tuma bidhaa kwenda tawi jingine'
                        : 'Hamisha kutoka au kwenda ${item.name}')
                    : (isActive
                        ? 'Send stock to another branch'
                        : 'Move items to or from ${item.name}'),
                showDivider: canManageSettings ||
                    (canManageInventory && item.id != 'store-default'),
                onTap: () {
                  Navigator.of(ctx).pop();
                  _openStockTransfer(
                    context,
                    store,
                    initialFromId: store.activeStoreId,
                    initialToId: isActive ? null : item.id,
                  );
                },
              ),
            if (canManageSettings)
              SqRow(
                leading:
                    Icon(Icons.edit_outlined, size: 20, color: SqColors.ink),
                title: sw ? 'Hariri taarifa' : 'Edit details',
                showDivider:
                    (canManageInventory && item.id != 'store-default') ||
                        (canManageSettings && canDelete && !isActive),
                onTap: () {
                  Navigator.of(ctx).pop();
                  _openForm(context, store, item);
                },
              ),
            if (canManageInventory && item.id != 'store-default')
              SqRow(
                leading: Icon(Icons.layers_clear_outlined,
                    size: 20, color: SqColors.warningFg),
                title: sw ? 'Futa bidhaa za tawi hili' : 'Clear branch items',
                subtitle: sw
                    ? 'Safisha bidhaa zilizopo tawi hili bila kugusa Default Store'
                    : 'Empty this branch catalog without affecting other stores',
                showDivider: canManageSettings && canDelete && !isActive,
                onTap: () async {
                  Navigator.of(ctx).pop();
                  await _confirmClearBranchInventory(context, store, item);
                },
              ),
            if (canManageSettings && canDelete && !isActive)
              SqRow(
                leading: Icon(Icons.delete_outline_rounded,
                    size: 20, color: SqColors.negativeFg),
                title: sw ? 'Futa tawi' : 'Delete location',
                titleColor: SqColors.negativeFg,
                showDivider: false,
                onTap: () async {
                  Navigator.of(ctx).pop();
                  await store.deleteStore(item.id);
                  unawaited(_refreshSnapshots());
                  if (context.mounted) {
                    showSqToast(
                      context,
                      sw ? 'Tawi limeondolewa' : 'Location removed',
                    );
                  }
                },
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  Future<void> _confirmClearBranchInventory(
    BuildContext context,
    PosLocalStore store,
    Store item,
  ) async {
    final sw = store.languageCode == 'sw';
    final confirmed = await showSqConfirmSheet(
      context,
      title: sw ? 'Futa bidhaa za tawi?' : 'Clear branch items?',
      message: sw
          ? 'Hii itaondoa bidhaa zote zilizopo kwenye ${item.name} bila kugusa Default Store au matawi mengine.'
          : 'This removes all catalog items currently stored in ${item.name}. Default Store and other branches will not be affected.',
      cancelLabel: sw ? 'Ghairi' : 'Cancel',
      confirmLabel: sw ? 'Futa zote' : 'Clear items',
    );
    if (!confirmed || !context.mounted) return;
    final removed = await store.clearStoreInventory(item.id);
    unawaited(_refreshSnapshots());
    if (context.mounted) {
      showSqToast(
        context,
        sw
            ? 'Bidhaa $removed zimeondolewa kwenye ${item.name}'
            : 'Cleared $removed item(s) from ${item.name}',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    SqThemeScope.watch(context);
    final store = context.watch<PosLocalStore>();
    final sw = store.languageCode == 'sw';
    final currency = store.profile.currency;
    final stores = store.stores;
    final activeId = store.activeStoreId;
    final canManageSettings = store.hasPermission('System Settings');
    final canManageInventory = store.hasPermission('Manage Inventory');
    final canViewReports = store.hasPermission('View Reports');

    return Scaffold(
      backgroundColor: SqColors.canvas,
      body: Column(
        children: [
          SqTopBar(
            title: sw ? 'Maduka / Matawi' : 'Locations',
            showBack: true,
            actions: [
              if (canManageSettings)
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
                      sw ? 'Ongeza' : 'Add location',
                      style: SqText.label.copyWith(color: SqColors.onPrimary),
                    ),
                  ),
                ),
            ],
          ),
          if (_loadingSnapshots) const SqSkeletonBar(),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.only(bottom: 28),
              children: [
                if (stores.length > 1 &&
                    (canManageInventory || canViewReports)) ...[
                  SqSectionHeader(
                    title: sw ? 'USIMAMIZI WA MATAWI' : 'MULTI-STORE TOOLS',
                    subtleBackground: true,
                  ),
                  if (canManageInventory)
                    SqRow(
                      minHeight: 54,
                      leading: Icon(Icons.local_shipping_outlined,
                          size: 20, color: SqColors.ink),
                      title: sw ? 'Hamisha stoo kati ya matawi' : 'Transfer stock between branches',
                      subtitle: sw
                          ? 'Punguza tawi chanzo na ongeza tawi lengwa'
                          : 'Move units cleanly from one location to another',
                      showDivider: canViewReports,
                      showChevron: true,
                      onTap: () => _openStockTransfer(context, store),
                    ),
                  if (canViewReports)
                    SqRow(
                      minHeight: 54,
                      leading: Icon(Icons.analytics_outlined,
                          size: 20, color: SqColors.ink),
                      title: sw ? 'Ripoti za matawi yote' : 'Multi-store comparison reports',
                      subtitle: sw
                          ? 'Linganisha mauzo, faida na stoo kwa matawi ${stores.length}'
                          : 'Compare sales, profit, and stock across ${stores.length} locations',
                      showDivider: false,
                      showChevron: true,
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const SquareReportsHubScreen(
                            initialChip: 'multistore',
                          ),
                        ),
                      ),
                    ),
                ],
                SqSectionHeader(
                  title: sw
                      ? 'MATAWI YOTE (${stores.length})'
                      : 'ALL LOCATIONS (${stores.length})',
                  subtleBackground: true,
                ),
                for (var i = 0; i < stores.length; i++) ...[
                  Builder(
                    builder: (context) {
                      final item = stores[i];
                      final active = item.id == activeId;
                      final canDelete =
                          item.id != 'store-default' && stores.length > 1;
                      final stats = _statsByStore[item.id];
                      final detailParts = <String>[
                        if (item.address.trim().isNotEmpty) item.address.trim(),
                        if (item.contact.trim().isNotEmpty) item.contact.trim(),
                      ];
                      final metricsLine = stats == null
                          ? null
                          : sw
                              ? '${stats.productCount} bidhaa · ${stats.salesCount} mauzo (${formatMoney(stats.salesTotal, currency)})${stats.lowStockCount > 0 ? ' · ${stats.lowStockCount} chache' : ''}'
                              : '${stats.productCount} items · ${stats.salesCount} sales (${formatMoney(stats.salesTotal, currency)})${stats.lowStockCount > 0 ? ' · ${stats.lowStockCount} low stock' : ''}';
                      final sub = [
                        if (detailParts.isNotEmpty) detailParts.join(' · '),
                        if (metricsLine != null) metricsLine,
                      ].join('\n');

                      return SqRow(
                        minHeight: 72,
                        leading: Icon(
                          SqIcons.store,
                          size: 22,
                          color: active ? SqColors.ink : SqColors.inkSecondary,
                        ),
                        title: item.name.trim().isEmpty
                            ? item.id
                            : item.name.trim(),
                        subtitle: sub.isEmpty ? null : sub,
                        subtitleMaxLines: 2,
                        trailing: active
                            ? Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  SqStatusPill(
                                    label: sw ? 'Inatumika' : 'Active',
                                    tone: SqTone.positive,
                                  ),
                                  const SizedBox(width: 6),
                                  Icon(SqIcons.check,
                                      size: 18, color: SqColors.ink),
                                ],
                              )
                            : null,
                        showDivider: i < stores.length - 1,
                        showChevron: true,
                        onTap: () => _openLocationActions(
                          context,
                          store,
                          item,
                          active,
                          canDelete,
                          canManageSettings,
                          canManageInventory,
                        ),
                      );
                    },
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _BranchStats {
  const _BranchStats({
    required this.salesTotal,
    required this.salesCount,
    required this.productCount,
    required this.lowStockCount,
  });

  final double salesTotal;
  final int salesCount;
  final int productCount;
  final int lowStockCount;
}

class _StockTransferSheet extends StatefulWidget {
  const _StockTransferSheet({
    required this.initialFromId,
    this.initialToId,
  });

  final String initialFromId;
  final String? initialToId;

  @override
  State<_StockTransferSheet> createState() => _StockTransferSheetState();
}

class _StockTransferSheetState extends State<_StockTransferSheet> {
  final TextEditingController _qtyCtrl = TextEditingController(text: '1');
  final TextEditingController _noteCtrl = TextEditingController();
  late String _fromStoreId;
  late String _toStoreId;
  String? _selectedCode;
  List<InventoryProductItem> _sourceItems = const <InventoryProductItem>[];
  bool _loadingItems = true;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    final store = context.read<PosLocalStore>();
    final stores = store.stores;
    _fromStoreId = stores.any((s) => s.id == widget.initialFromId)
        ? widget.initialFromId
        : stores.first.id;
    final candidateTo = widget.initialToId;
    if (candidateTo != null &&
        candidateTo != _fromStoreId &&
        stores.any((s) => s.id == candidateTo)) {
      _toStoreId = candidateTo;
    } else {
      _toStoreId = stores
          .firstWhere(
            (s) => s.id != _fromStoreId,
            orElse: () => stores.first,
          )
          .id;
    }
    _loadSourceItems();
  }

  @override
  void dispose() {
    _qtyCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadSourceItems() async {
    setState(() => _loadingItems = true);
    try {
      final store = context.read<PosLocalStore>();
      final items = _fromStoreId == store.activeStoreId
          ? store.inventory
          : (await store.loadAllStoreSnapshots())
              .firstWhere((s) => s.store.id == _fromStoreId)
              .inventory
              .whereType<InventoryProductItem>()
              .toList();
      if (!mounted) return;
      final eligible = items.where((i) => !i.isAmountOnly).toList();
      setState(() {
        _sourceItems = eligible;
        if (eligible.isEmpty) {
          _selectedCode = null;
        } else if (!eligible.any((i) => i.code == _selectedCode)) {
          _selectedCode = eligible.first.code;
        }
        _loadingItems = false;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _sourceItems = const <InventoryProductItem>[];
          _selectedCode = null;
          _loadingItems = false;
        });
      }
    }
  }

  Future<void> _submit() async {
    if (_busy) return;
    final store = context.read<PosLocalStore>();
    final sw = store.languageCode == 'sw';
    final code = _selectedCode;
    final qty = double.tryParse(_qtyCtrl.text.trim()) ?? 0;

    if (code == null || code.isEmpty) {
      showSqToast(
        context,
        sw ? 'Chagua bidhaa ya kuhamisha' : 'Select a product to transfer',
        isError: true,
      );
      return;
    }
    if (qty <= 0) {
      showSqToast(
        context,
        sw ? 'Weka kiasi sahihi' : 'Enter a valid quantity',
        isError: true,
      );
      return;
    }

    setState(() => _busy = true);
    try {
      await store.transferStockBetweenStores(
        fromStoreId: _fromStoreId,
        toStoreId: _toStoreId,
        productCode: code,
        quantity: qty,
        notes: _noteCtrl.text.trim(),
      );
      if (!mounted) return;
      showSqToast(
        context,
        sw ? 'Stoo imehamishwa kwa mafanikio' : 'Stock transferred',
      );
      Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) showSqToast(context, e.toString(), isError: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<PosLocalStore>();
    final sw = store.languageCode == 'sw';
    final stores = store.stores;
    final selectedItem = _sourceItems.cast<InventoryProductItem?>().firstWhere(
          (i) => i?.code == _selectedCode,
          orElse: () => null,
        );

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SqModalHeader(
                title: sw ? 'Hamisha stoo' : 'Transfer stock',
                actionLabel:
                    _busy ? (sw ? 'Inatuma…' : 'Sending…') : (sw ? 'Hamisha' : 'Transfer'),
                onAction: _busy ? null : _submit,
              ),
              Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    DropdownButtonFormField<String>(
                      initialValue: _fromStoreId,
                      decoration: InputDecoration(
                        labelText: sw ? 'Kutoka tawi' : 'From location',
                      ),
                      items: [
                        for (final s in stores)
                          DropdownMenuItem(value: s.id, child: Text(s.name)),
                      ],
                      onChanged: _busy
                          ? null
                          : (val) {
                              if (val == null || val == _fromStoreId) return;
                              setState(() {
                                _fromStoreId = val;
                                if (_toStoreId == val) {
                                  _toStoreId = stores
                                      .firstWhere((s) => s.id != val)
                                      .id;
                                }
                              });
                              _loadSourceItems();
                            },
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      initialValue: _toStoreId,
                      decoration: InputDecoration(
                        labelText: sw ? 'Kwenda tawi' : 'To location',
                      ),
                      items: [
                        for (final s in stores.where((s) => s.id != _fromStoreId))
                          DropdownMenuItem(value: s.id, child: Text(s.name)),
                      ],
                      onChanged: _busy
                          ? null
                          : (val) {
                              if (val == null) return;
                              setState(() => _toStoreId = val);
                            },
                    ),
                    const SizedBox(height: 12),
                    if (_loadingItems)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 8),
                        child: SqCardSkeleton(compact: true),
                      )
                    else if (_sourceItems.isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: Text(
                          sw
                              ? 'Hakuna bidhaa zinazofuatiliwa kwenye tawi chanzo.'
                              : 'No transferable products in the source location.',
                          style: SqText.rowSubtitle,
                        ),
                      )
                    else ...[
                      DropdownButtonFormField<String>(
                        key: ValueKey('$_fromStoreId-$_selectedCode'),
                        initialValue: _selectedCode,
                        isExpanded: true,
                        decoration: InputDecoration(
                          labelText: sw ? 'Bidhaa' : 'Product',
                        ),
                        items: [
                          for (final item in _sourceItems)
                            DropdownMenuItem(
                              value: item.code,
                              child: Text(
                                '${item.name} (${formatQuantity(item.stockCount)} ${item.unit})',
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                        ],
                        onChanged: _busy
                            ? null
                            : (val) => setState(() => _selectedCode = val),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _qtyCtrl,
                        enabled: !_busy,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: InputDecoration(
                          labelText: sw ? 'Kiasi cha kuhamisha' : 'Quantity',
                          helperText: selectedItem != null && selectedItem.trackStock
                              ? (sw
                                  ? 'Stoo iliyopo: ${formatQuantity(selectedItem.stockCount)} ${selectedItem.unit}'
                                  : 'Available: ${formatQuantity(selectedItem.stockCount)} ${selectedItem.unit}')
                              : null,
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _noteCtrl,
                        enabled: !_busy,
                        decoration: InputDecoration(
                          labelText: sw ? 'Maelezo (hiari)' : 'Notes (optional)',
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
