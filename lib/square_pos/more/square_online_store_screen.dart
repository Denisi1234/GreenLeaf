import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../service/marketplace_merchant_service.dart';
import '../../service/pos_local_store.dart';
import '../../service/store_preferences.dart';
import '../../ui/widgets/app_image.dart';
import '../../utils/currency_formatter.dart';
import '../../utils/quantity_formatter.dart';
import '../core/square_core.dart';

/// Clean bottom-sheet Business Type picker reusable from Online Store and
/// Business Profile, matching pure Square monochrome hairline rows.
Future<BusinessTypePreset?> showBusinessTypePickerSheet(
  BuildContext context, {
  required String selectedId,
}) {
  final sw = context.read<PosLocalStore>().languageCode == 'sw';
  return showModalBottomSheet<BusinessTypePreset>(
    context: context,
    isScrollControlled: true,
    backgroundColor: SqColors.surface,
    builder: (sheetCtx) => SizedBox(
      height: MediaQuery.sizeOf(sheetCtx).height * 0.78,
      child: SafeArea(
        top: false,
        child: Column(
          children: [
            SqModalHeader(
              title: sw ? 'Aina ya biashara' : 'Business type',
              subtitle: sw
                  ? 'Hurekebisha makundi na vipimo vya bidhaa'
                  : 'Tailors categories and default item units',
            ),
            Expanded(
              child: ListView.builder(
                padding: const EdgeInsets.only(bottom: 20),
                itemCount: BusinessTypeCatalog.all.length,
                itemBuilder: (_, idx) {
                  final preset = BusinessTypeCatalog.all[idx];
                  final active = preset.id == selectedId;
                  return SqRow(
                    minHeight: 60,
                    leading: Icon(preset.icon, size: 20, color: SqColors.ink),
                    title: preset.label(sw),
                    subtitle: preset.subtitle(sw),
                    trailing: active
                        ? Icon(SqIcons.check, size: 20, color: SqColors.ink)
                        : null,
                    showDivider: idx < BusinessTypeCatalog.all.length - 1,
                    onTap: () {
                      HapticFeedback.selectionClick();
                      Navigator.of(sheetCtx).pop(preset);
                    },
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

/// Clean, minimal-first Online Store & Availability hub aligned 100% with
/// Square POS monochrome hairline design (zero bordered cards, zero colored
/// status badges). Detailed delivery fees, service area, fulfilment toggles,
/// and tagline live on the dedicated supporting screen (`SquareStorefrontSetupScreen`).
class SquareOnlineStoreScreen extends StatefulWidget {
  const SquareOnlineStoreScreen({super.key, this.initialTab = 0});

  final int initialTab; // 0 = Availability, 1 = Online Catalog, 2 = Online Orders

  @override
  State<SquareOnlineStoreScreen> createState() =>
      _SquareOnlineStoreScreenState();
}

class _SquareOnlineStoreScreenState extends State<SquareOnlineStoreScreen> {
  late int _tab = widget.initialTab.clamp(0, 2);
  final TextEditingController _catalogSearchCtrl = TextEditingController();
  String _catalogQuery = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      MarketplaceMerchantService.instance.refreshOrders(
        context.read<PosLocalStore>(),
      );
    });
  }

  @override
  void dispose() {
    _catalogSearchCtrl.dispose();
    super.dispose();
  }

  Future<void> _setAvailability(
    PosLocalStore store,
    StoreAvailabilityStatus next,
    bool sw,
  ) async {
    HapticFeedback.selectionClick();
    await store.setStoreAvailability(next);
    if (!mounted) return;
    showSqToast(
      context,
      sw
          ? 'Hali ya duka: ${next.label(true)}'
          : 'Store status set to ${next.label(false)}',
    );
  }

  Future<void> _pickBusinessType(PosLocalStore store, bool sw) async {
    final picked = await showBusinessTypePickerSheet(
      context,
      selectedId: store.businessPreset.id,
    );
    if (picked == null || !mounted) return;
    await store.applyBusinessType(picked.id);
    if (!mounted) return;
    showSqToast(
      context,
      sw
          ? 'Aina ya biashara: ${picked.label(true)}'
          : 'Configured for ${picked.label(false)}',
    );
  }

  void _openStorefrontSetup() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => const SquareStorefrontSetupScreen(),
      ),
    );
  }

  Future<void> _callCustomer(String phone) async {
    final cleaned = phone.replaceAll(' ', '').trim();
    if (cleaned.isEmpty) return;
    final uri = Uri(scheme: 'tel', path: cleaned);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri);
    }
  }

  Future<void> _setAllCatalogOnline(
    PosLocalStore store,
    bool listed,
    bool sw,
  ) async {
    for (final item in store.inventory) {
      if (item.isListedOnline != listed) {
        await store.setProductOnlineVisibility(item.code, listed);
      }
    }
    if (!mounted) return;
    showSqToast(
      context,
      listed
          ? (sw ? 'Bidhaa zote zinaonekana mtandaoni' : 'All items listed online')
          : (sw ? 'Bidhaa zote zimefichwa mtandaoni' : 'All items hidden online'),
    );
  }

  String _setupSummary(StorePreferences prefs, String currency, bool sw) {
    final channels = <String>[
      if (prefs.supportsDelivery) (sw ? 'Usafiri' : 'Delivery'),
      if (prefs.supportsPickup) (sw ? 'Kuchukua' : 'Pickup'),
      if (prefs.supportsDineInOrBooking) (sw ? 'Huduma' : 'Booking'),
    ];
    final parts = <String>[
      if (channels.isNotEmpty) channels.join(' · '),
      if (prefs.supportsDelivery)
        formatMoney(prefs.deliveryFeeTzs.toDouble(), currency),
      '${prefs.prepTimeMinutes} min',
    ];
    return parts.join(' · ');
  }

  String _orderStatusLabel(String status, bool sw) {
    return switch (status) {
      'placed' => sw ? 'Oda mpya' : 'New',
      'confirmed' => sw ? 'Imethibitishwa' : 'Confirmed',
      'paid' => sw ? 'Imelipiwa' : 'Paid',
      'fulfilling' => sw ? 'Inaandaliwa' : 'Preparing',
      'completed' => sw ? 'Imekamilika' : 'Completed',
      'cancelled' => sw ? 'Imefutwa' : 'Cancelled',
      _ => status,
    };
  }

  @override
  Widget build(BuildContext context) {
    SqThemeScope.watch(context);
    final store = context.watch<PosLocalStore>();
    final sw = store.languageCode == 'sw';
    final prefs = store.storePreferences;
    final preset = store.businessPreset;
    final status = store.storeAvailabilityStatus;

    return AnimatedBuilder(
      animation: MarketplaceMerchantService.instance,
      builder: (context, _) {
        final orderSvc = MarketplaceMerchantService.instance;
        final pendingOrders = orderSvc.pendingCount;

        return Scaffold(
          backgroundColor: SqColors.canvas,
          body: Column(
            children: [
              SqTopBar(
                title: sw ? 'Duka Mtandaoni' : 'Online Store',
                subtitle: store.activeStoreName.isNotEmpty
                    ? store.activeStoreName
                    : null,
                showBack: true,
                showDivider: false,
              ),
              SqModeTabs(
                tabs: <String>[
                  sw ? 'Upatikanaji' : 'Availability',
                  '${sw ? 'Bidhaa' : 'Catalog'} (${store.onlineListedCount})',
                  pendingOrders > 0
                      ? '${sw ? 'Oda' : 'Orders'} ($pendingOrders)'
                      : (sw ? 'Oda' : 'Orders'),
                ],
                selectedIndex: _tab,
                evenlySpaced: true,
                onSelected: (i) => setState(() => _tab = i),
              ),
              Expanded(
                child: switch (_tab) {
                  0 => _buildAvailabilityTab(store, prefs, preset, status, sw),
                  1 => _buildCatalogTab(store, sw),
                  _ => _buildOrdersTab(store, orderSvc, sw),
                },
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildAvailabilityTab(
    PosLocalStore store,
    StorePreferences prefs,
    BusinessTypePreset preset,
    StoreAvailabilityStatus status,
    bool sw,
  ) {
    final currency = store.profile.currency;

    return ListView(
      padding: const EdgeInsets.only(bottom: 32),
      children: [
        // 1. Minimal primary toggle
        SqSwitchRow(
          title: sw
              ? 'Onyesha duka kwenye Aza Market'
              : 'Show store on Aza Market',
          subtitle: sw
              ? 'Sawazisha bei na stoo kiotomatiki'
              : 'Publish live prices and stock to nearby shoppers',
          value: prefs.marketplaceEnabled,
          onChanged: (v) =>
              store.updateOnlineStoreSettings(marketplaceEnabled: v),
        ),

        // 2. Clean inline availability control (no card box, no colored dot badge)
        if (prefs.marketplaceEnabled) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  sw ? 'HALI YA DUKA' : 'STORE STATUS',
                  style: SqText.sectionLabel,
                ),
                const SizedBox(height: 10),
                SqSegmentedControl<StoreAvailabilityStatus>(
                  value: status,
                  options: <({StoreAvailabilityStatus value, String label})>[
                    (
                      value: StoreAvailabilityStatus.open,
                      label: StoreAvailabilityStatus.open.label(sw),
                    ),
                    (
                      value: StoreAvailabilityStatus.busy,
                      label: StoreAvailabilityStatus.busy.label(sw),
                    ),
                    (
                      value: StoreAvailabilityStatus.closed,
                      label: StoreAvailabilityStatus.closed.label(sw),
                    ),
                  ],
                  onChanged: (next) => _setAvailability(store, next, sw),
                ),
                const SizedBox(height: 8),
                Text(
                  status.subtitle(sw),
                  style: SqText.caption,
                ),
              ],
            ),
          ),
          Divider(height: 1, thickness: 1, color: SqColors.hairline),
        ],

        // 3. Minimal supporting rows
        SqRow(
          minHeight: 62,
          leading: Icon(preset.icon, size: 20, color: SqColors.ink),
          title: sw ? 'Aina ya biashara' : 'Business type',
          subtitle: preset.label(sw),
          showChevron: true,
          onTap: () => _pickBusinessType(store, sw),
        ),
        SqRow(
          minHeight: 64,
          leading: Icon(Icons.tune_rounded, size: 20, color: SqColors.ink),
          title: sw
              ? 'Usafiri na mipangilio ya duka'
              : 'Delivery & storefront setup',
          subtitle: _setupSummary(prefs, currency, sw),
          showChevron: true,
          showDivider: false,
          onTap: _openStorefrontSetup,
        ),
      ],
    );
  }

  Widget _buildCatalogTab(PosLocalStore store, bool sw) {
    final currency = store.profile.currency;
    final all = store.inventory;
    final q = _catalogQuery.trim().toLowerCase();
    final filtered = q.isEmpty
        ? all
        : all
            .where((i) =>
                i.name.toLowerCase().contains(q) ||
                i.code.toLowerCase().contains(q) ||
                i.category.toLowerCase().contains(q))
            .toList();

    final listedCount = all.where((i) => i.isListedOnline).length;
    final hiddenCount = all.length - listedCount;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  sw
                      ? '$listedCount mtandaoni · $hiddenCount zimefichwa'
                      : '$listedCount live online · $hiddenCount hidden',
                  style: SqText.rowSubtitle.copyWith(
                    color: SqColors.ink,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              if (all.isNotEmpty)
                TextButton(
                  onPressed: () => _setAllCatalogOnline(
                    store,
                    hiddenCount > 0,
                    sw,
                  ),
                  child: Text(
                    hiddenCount > 0
                        ? (sw ? 'Onyesha zote' : 'Show all')
                        : (sw ? 'Ficha zote' : 'Hide all'),
                  ),
                ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
          child: SqSearchField(
            controller: _catalogSearchCtrl,
            hintText: sw ? 'Tafuta bidhaa' : 'Search items',
            onChanged: (v) => setState(() => _catalogQuery = v),
            onClear: () => setState(() => _catalogQuery = ''),
          ),
        ),
        Divider(height: 1, thickness: 1, color: SqColors.divider),
        Expanded(
          child: filtered.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      all.isEmpty
                          ? (sw
                              ? 'Ongeza bidhaa kwenye kichupo cha Bidhaa ili zionekane mtandaoni.'
                              : 'Add items in the Items tab to publish them online.')
                          : (sw ? 'Hakuna bidhaa inayolingana.' : 'No matching items.'),
                      textAlign: TextAlign.center,
                      style: SqText.rowSubtitle,
                    ),
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.only(bottom: 24),
                  itemCount: filtered.length,
                  itemBuilder: (context, idx) {
                    final item = filtered[idx];
                    final isOut = item.trackStock && item.stockCount <= 0;
                    final hasImg = item.imagePath?.trim().isNotEmpty == true;
                    return SqRow(
                      minHeight: 64,
                      leading: hasImg
                          ? ClipRRect(
                              borderRadius: BorderRadius.circular(SqRadius.md),
                              child: Image(
                                image: appImageProvider(context, item.imagePath!),
                                width: 42,
                                height: 42,
                                fit: BoxFit.cover,
                                errorBuilder: (_, __, ___) => SqMonogram(
                                  name: item.name,
                                  size: 42,
                                ),
                              ),
                            )
                          : SqMonogram(
                              name: item.name,
                              size: 42,
                            ),
                      title: item.name,
                      subtitle:
                          '${formatMoney(item.sellingPrice, currency)} · ${!item.trackStock ? (sw ? 'Wazi' : 'Available') : (isOut ? (sw ? 'Imeisha stoo' : 'Out of stock') : formatStockWithUnit(item.stockCount, item.unit))}',
                      showDivider: idx < filtered.length - 1,
                      trailing: Switch.adaptive(
                        value: item.isListedOnline,
                        onChanged: (val) {
                          HapticFeedback.selectionClick();
                          store.setProductOnlineVisibility(item.code, val);
                        },
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildOrdersTab(
    PosLocalStore store,
    MarketplaceMerchantService svc,
    bool sw,
  ) {
    final currency = store.profile.currency;
    final orders = svc.orders;

    if (svc.loading && orders.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }

    if (orders.isEmpty) {
      return RefreshIndicator(
        color: SqColors.primary,
        onRefresh: () => svc.refreshOrders(store),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(32),
          children: [
            const SizedBox(height: 60),
            Icon(Icons.shopping_bag_outlined, size: 38, color: SqColors.inkMuted),
            const SizedBox(height: 14),
            Text(
              sw ? 'Hakuna oda mpya za mtandaoni' : 'No online orders yet',
              textAlign: TextAlign.center,
              style: SqText.modalTitle,
            ),
            const SizedBox(height: 6),
            Text(
              sw
                  ? 'Oda kutoka Aza Market zitaonekana hapa ili uthibitishe stoo na kukamilisha mauzo.'
                  : 'Incoming Aza Market orders appear here so you can confirm stock and complete sales.',
              textAlign: TextAlign.center,
              style: SqText.rowSubtitle,
            ),
            const SizedBox(height: 18),
            Center(
              child: SizedBox(
                width: 180,
                child: SqSecondaryPillButton(
                  label: sw ? 'Onyesha upya' : 'Refresh orders',
                  onPressed: () => svc.refreshOrders(store),
                ),
              ),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      color: SqColors.primary,
      onRefresh: () => svc.refreshOrders(store),
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.only(bottom: 32),
        itemCount: orders.length,
        separatorBuilder: (_, __) =>
            Divider(height: 1, thickness: 1, color: SqColors.hairline),
        itemBuilder: (context, idx) {
          final order = orders[idx];
          return Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${order.customerName} · ${order.id}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: SqText.rowTitle.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      formatMoney(order.totalTzs.toDouble(), currency),
                      style: SqText.rowAmount,
                    ),
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  '${_orderStatusLabel(order.status, sw)} · ${order.isDelivery ? (sw ? 'Usafiri wa Bolt' : 'Bolt Delivery') : (sw ? 'Kuchukua Dukani' : 'Shop Pickup')} · ${order.paymentMethod}',
                  style: SqText.caption,
                ),
                if (order.isDelivery && order.deliveryAddress.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(order.deliveryAddress, style: SqText.caption),
                ],
                const SizedBox(height: 10),
                for (final item in order.items)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            '${formatQuantity(item.quantity)} × ${item.name}',
                            style: SqText.rowSubtitle.copyWith(
                              color: SqColors.ink,
                            ),
                          ),
                        ),
                        Text(
                          formatMoney(item.lineTotal, currency),
                          style: SqText.caption,
                        ),
                      ],
                    ),
                  ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    if (order.customerPhone.isNotEmpty) ...[
                      SqSecondaryPillButton(
                        height: 38,
                        label: sw ? 'Piga simu' : 'Call',
                        onPressed: () => _callCustomer(order.customerPhone),
                      ),
                      const SizedBox(width: 8),
                    ],
                    if (order.status == 'placed') ...[
                      SqSecondaryPillButton(
                        height: 38,
                        label: sw ? 'Kataa' : 'Decline',
                        destructive: true,
                        onPressed: () async {
                          await svc.updateStatus(
                            store: store,
                            order: order,
                            nextStatus: 'cancelled',
                          );
                        },
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: SqPrimaryPillButton(
                          height: 38,
                          label: sw ? 'Thibitisha stoo' : 'Confirm stock',
                          onPressed: () async {
                            await svc.updateStatus(
                              store: store,
                              order: order,
                              nextStatus: 'confirmed',
                            );
                          },
                        ),
                      ),
                    ] else if (order.status == 'confirmed' ||
                        order.status == 'paid') ...[
                      Expanded(
                        child: SqPrimaryPillButton(
                          height: 38,
                          label: sw ? 'Anza kuandaa' : 'Mark preparing',
                          onPressed: () async {
                            await svc.updateStatus(
                              store: store,
                              order: order,
                              nextStatus: 'fulfilling',
                            );
                          },
                        ),
                      ),
                    ] else if (order.status == 'fulfilling') ...[
                      Expanded(
                        child: SqPrimaryPillButton(
                          height: 38,
                          label: sw
                              ? 'Kamilisha na rekodi mauzo'
                              : 'Complete & record sale',
                          onPressed: () async {
                            await svc.updateStatus(
                              store: store,
                              order: order,
                              nextStatus: 'completed',
                            );
                            if (context.mounted) {
                              showSqToast(
                                context,
                                sw
                                    ? 'Oda imekamilika na kurekodiwa kwenye mauzo'
                                    : 'Order completed & recorded in POS sales',
                              );
                            }
                          },
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// Dedicated supporting screen for delivery fees, fulfilment channels,
/// service area, prep time, and store tagline so Online Store stays minimal first.
class SquareStorefrontSetupScreen extends StatefulWidget {
  const SquareStorefrontSetupScreen({super.key});

  @override
  State<SquareStorefrontSetupScreen> createState() =>
      _SquareStorefrontSetupScreenState();
}

class _SquareStorefrontSetupScreenState
    extends State<SquareStorefrontSetupScreen> {
  late bool _supportsDelivery;
  late bool _supportsPickup;
  late bool _supportsDineIn;
  late final TextEditingController _areaCtrl;
  late final TextEditingController _feeCtrl;
  late final TextEditingController _freeCtrl;
  late final TextEditingController _prepCtrl;
  late final TextEditingController _taglineCtrl;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final prefs = context.read<PosLocalStore>().storePreferences;
    _supportsDelivery = prefs.supportsDelivery;
    _supportsPickup = prefs.supportsPickup;
    _supportsDineIn = prefs.supportsDineInOrBooking;
    _areaCtrl = TextEditingController(text: prefs.serviceArea);
    _feeCtrl = TextEditingController(text: '${prefs.deliveryFeeTzs}');
    _freeCtrl = TextEditingController(
      text: prefs.freeDeliveryOverTzs > 0 ? '${prefs.freeDeliveryOverTzs}' : '',
    );
    _prepCtrl = TextEditingController(text: '${prefs.prepTimeMinutes}');
    _taglineCtrl = TextEditingController(text: prefs.storeTagline);
  }

  @override
  void dispose() {
    _areaCtrl.dispose();
    _feeCtrl.dispose();
    _freeCtrl.dispose();
    _prepCtrl.dispose();
    _taglineCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    final store = context.read<PosLocalStore>();
    final sw = store.languageCode == 'sw';
    final prefs = store.storePreferences;

    setState(() => _saving = true);
    try {
      final fee = int.tryParse(_feeCtrl.text.trim().replaceAll(',', '')) ??
          prefs.deliveryFeeTzs;
      final freeOver =
          int.tryParse(_freeCtrl.text.trim().replaceAll(',', '')) ?? 0;
      final prep = int.tryParse(_prepCtrl.text.trim().replaceAll(',', '')) ??
          prefs.prepTimeMinutes;
      await store.updateOnlineStoreSettings(
        supportsDelivery: _supportsDelivery,
        supportsPickup: _supportsPickup,
        supportsDineInOrBooking: _supportsDineIn,
        serviceArea: _areaCtrl.text.trim().isEmpty
            ? prefs.serviceArea
            : _areaCtrl.text.trim(),
        deliveryFeeTzs: fee.clamp(0, 500000),
        freeDeliveryOverTzs: freeOver.clamp(0, 10000000),
        prepTimeMinutes: prep.clamp(5, 240),
        storeTagline: _taglineCtrl.text.trim(),
      );
      if (!mounted) return;
      showSqToast(
        context,
        sw ? 'Mipangilio ya duka imehifadhiwa' : 'Storefront setup saved',
      );
      Navigator.of(context).pop();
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

    return Scaffold(
      backgroundColor: SqColors.canvas,
      body: Column(
        children: [
          SqModalHeader(
            title: sw ? 'Usafiri na duka' : 'Delivery & storefront',
            useBack: true,
            actionLabel: _saving
                ? (sw ? 'Inahifadhi…' : 'Saving…')
                : (sw ? 'Hifadhi' : 'Save'),
            onAction: _saving ? null : _save,
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.only(bottom: 32),
              children: [
                SqSectionHeader(
                  title: sw ? 'NJIA ZA KUPOKEA ODA' : 'FULFILMENT',
                  subtleBackground: true,
                ),
                SqSwitchRow(
                  title: sw ? 'Usafiri wa Bolt / Bodaboda' : 'Courier delivery',
                  subtitle: sw
                      ? 'Wateja wanaweza kuagiza usafiri wa Bolt kutoka dukani'
                      : 'Allow customers to book Bolt delivery from your store',
                  value: _supportsDelivery,
                  onChanged: (v) => setState(() => _supportsDelivery = v),
                ),
                SqSwitchRow(
                  title: sw ? 'Kuchukua dukani (Pickup)' : 'Store pickup',
                  subtitle: sw
                      ? 'Wateja huagiza na kuchukua bila ada ya usafiri'
                      : 'Order ahead and collect in store with no delivery fee',
                  value: _supportsPickup,
                  onChanged: (v) => setState(() => _supportsPickup = v),
                ),
                SqSwitchRow(
                  title: sw ? 'Huduma ya meza / Miadi' : 'Dine-in / Appointments',
                  subtitle: sw
                      ? 'Kwa migahawa, saluni na biashara za huduma'
                      : 'Table service or appointment bookings',
                  value: _supportsDineIn,
                  showDivider: false,
                  onChanged: (v) => setState(() => _supportsDineIn = v),
                ),
                SqSectionHeader(
                  title: sw ? 'MAENEO NA ADA' : 'DELIVERY & PROFILE',
                  subtleBackground: true,
                ),
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      TextField(
                        controller: _areaCtrl,
                        decoration: InputDecoration(
                          labelText: sw
                              ? 'Eneo la huduma'
                              : 'Service area / neighborhood',
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _feeCtrl,
                              keyboardType: TextInputType.number,
                              decoration: InputDecoration(
                                labelText:
                                    sw ? 'Ada ya usafiri' : 'Delivery fee',
                                prefixText: '$currency ',
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: TextField(
                              controller: _prepCtrl,
                              keyboardType: TextInputType.number,
                              decoration: InputDecoration(
                                labelText:
                                    sw ? 'Muda wa kuandaa' : 'Prep time',
                                suffixText: 'min',
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _freeCtrl,
                        keyboardType: TextInputType.number,
                        decoration: InputDecoration(
                          labelText: sw
                              ? 'Usafiri bure kuanzia (0 = hakuna)'
                              : 'Free delivery over (0 = off)',
                          prefixText: '$currency ',
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _taglineCtrl,
                        maxLength: 80,
                        decoration: InputDecoration(
                          labelText: sw
                              ? 'Maelezo mafupi ya duka (hiari)'
                              : 'Short store tagline (optional)',
                          hintText: sw
                              ? 'mf. Bidhaa safi na bei za uwazi'
                              : 'e.g. Fresh stock & clear daily prices',
                        ),
                      ),
                    ],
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
            child: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
                child: SqPrimaryPillButton(
                  label: _saving
                      ? (sw ? 'Inahifadhi…' : 'Saving…')
                      : (sw ? 'Hifadhi mipangilio' : 'Save changes'),
                  onPressed: _saving ? null : _save,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
