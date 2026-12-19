import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/marketplace_models.dart';
import '../services/bolt_launcher_service.dart';
import '../services/mapbox_service.dart';
import '../state/marketplace_state.dart';
import '../theme/marketplace_theme.dart';
import '../widgets/aza_mapbox_map.dart';
import '../widgets/aza_ui.dart';
import 'order_detail_screen.dart';

export 'order_detail_screen.dart' show OrderLiveMapScreen;

/// Calm Orders List screen:
/// - Active delivery orders display a compact live Mapbox preview + 2-line summary
/// - Pickup & past orders display crisp compact summary rows
/// - Tapping any order opens `OrderDetailScreen` with the full 5-stage timeline,
///   itemized breakdown, Bolt courier controls, PDF receipt, rating & reorder.
class OrdersScreen extends StatefulWidget {
  const OrdersScreen({super.key, this.onBrowseShops, this.onOpenCart});

  final VoidCallback? onBrowseShops;
  final VoidCallback? onOpenCart;

  @override
  State<OrdersScreen> createState() => _OrdersScreenState();
}

class _OrdersScreenState extends State<OrdersScreen> {
  int _filterIdx = 0; // 0 = Active, 1 = Past
  final Map<String, MapboxRouteResult> _liveRoutes =
      <String, MapboxRouteResult>{};

  Future<void> _openBolt(
    BuildContext context,
    MarketplaceState state,
    MarketplaceOrder order,
  ) async {
    final shop = state.shopById(order.shopId);
    final res = await BoltLauncherService().openBoltForDelivery(
      shopName: order.shopName,
      shopAddress: shop?.address ?? 'Dar es Salaam',
      dropoffAddress: order.deliveryAddress ?? state.activeAddress.street,
      orderId: order.id,
    );
    if (!context.mounted) return;
    final msg = switch (res.status) {
      BoltLaunchStatus.openedBoltApp =>
        'Bolt app opened — pickup & drop-off copied',
      BoltLaunchStatus.openedStoreOrWeb =>
        'Opened Bolt — delivery details copied',
      BoltLaunchStatus.copiedDetailsOnly =>
        'Delivery pickup & drop-off copied for Bolt',
    };
    showAzaToast(context, msg);
  }

  Future<void> _callShop(String? phone) async {
    if (phone == null || phone.trim().isEmpty) return;
    final uri = Uri(scheme: 'tel', path: phone.replaceAll(' ', ''));
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri);
    }
  }

  void _openOrderDetail(BuildContext context, MarketplaceOrder order) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => OrderDetailScreen(
          orderId: order.id,
          onOpenCart: widget.onOpenCart,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<MarketplaceState>();
    final sw = state.isSwahili;
    final activeOrders =
        state.orders.where((o) => o.stage != OrderStage.completed).toList();
    final pastOrders =
        state.orders.where((o) => o.stage == OrderStage.completed).toList();
    final displayed = _filterIdx == 0 ? activeOrders : pastOrders;

    return ColoredBox(
      color: MarketplaceTheme.surface,
      child: Column(
        children: [
          AzaTopBar(
            title: sw ? 'Oda Zangu' : 'Orders',
            showDivider: false,
          ),
          AzaModeTabs(
            tabs: <String>[
              '${sw ? 'Zinazoendelea' : 'Active'} (${activeOrders.length})',
              '${sw ? 'Zilizopita' : 'Past'} (${pastOrders.length})',
            ],
            selectedIndex: _filterIdx,
            onSelected: (i) => setState(() => _filterIdx = i),
          ),
          Expanded(
            child: displayed.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(32),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 64,
                            height: 64,
                            alignment: Alignment.center,
                            decoration: const BoxDecoration(
                              color: MarketplaceTheme.controlFill,
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.receipt_long_outlined,
                              size: 28,
                              color: MarketplaceTheme.ink,
                            ),
                          ),
                          const SizedBox(height: 16),
                          Text(
                            _filterIdx == 0
                                ? 'No active orders'
                                : 'No past orders yet',
                            style: AzaText.modalTitle,
                          ),
                          const SizedBox(height: 6),
                          const Text(
                            'Place an order from any nearby shop to track your live delivery route and receipt here.',
                            textAlign: TextAlign.center,
                            style: AzaText.rowSubtitle,
                          ),
                          if (widget.onBrowseShops != null) ...[
                            const SizedBox(height: 20),
                            SizedBox(
                              width: 220,
                              child: AzaPrimaryPillButton(
                                label: 'Browse nearby shops',
                                onPressed: widget.onBrowseShops,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  )
                : RefreshIndicator(
                    color: MarketplaceTheme.positiveFg,
                    backgroundColor: MarketplaceTheme.surface,
                    onRefresh: () async {
                      HapticFeedback.lightImpact();
                      await state.refreshCatalog();
                    },
                    child: ListView.separated(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
                      itemCount: displayed.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 12),
                      itemBuilder: (context, idx) {
                        final order = displayed[idx];
                        final shop = state.shopById(order.shopId);
                        final itemCount = order.items
                            .fold<int>(0, (sum, i) => sum + i.quantity);
                        final isActiveDelivery =
                            order.stage != OrderStage.completed &&
                                order.fulfilment == FulfilmentType.delivery;

                        if (!isActiveDelivery) {
                          return Material(
                            color: MarketplaceTheme.surface,
                            borderRadius: BorderRadius.circular(AzaRadius.lg),
                            clipBehavior: Clip.antiAlias,
                            child: InkWell(
                              onTap: () => _openOrderDetail(context, order),
                              child: Container(
                                decoration: BoxDecoration(
                                  borderRadius:
                                      BorderRadius.circular(AzaRadius.lg),
                                  border: Border.all(
                                    color: MarketplaceTheme.hairline,
                                  ),
                                ),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 14,
                                ),
                                child: Row(
                                  children: [
                                    Container(
                                      width: 40,
                                      height: 40,
                                      decoration: BoxDecoration(
                                        color: MarketplaceTheme.controlFill,
                                        borderRadius: BorderRadius.circular(
                                          AzaRadius.md,
                                        ),
                                      ),
                                      alignment: Alignment.center,
                                      child: const Icon(
                                        AzaIcons.shop,
                                        size: 19,
                                        color: MarketplaceTheme.ink,
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            order.shopName,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: AzaText.rowTitle.copyWith(
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            '${order.stage.label} · $itemCount ${itemCount == 1 ? 'item' : 'items'} · ${order.id}',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: AzaText.caption,
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      formatTzs(order.totalTzs),
                                      style: AzaText.rowAmount,
                                    ),
                                    const SizedBox(width: 4),
                                    const Icon(
                                      Icons.chevron_right_rounded,
                                      size: 20,
                                      color: MarketplaceTheme.chevron,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        }

                        // Active delivery: compact live Mapbox preview + clean 2-line footer
                        final shopLatLng = LatLng(
                          shop?.latitude ?? -6.7685,
                          shop?.longitude ?? 39.2570,
                        );
                        final dropoffLatLng = LatLng(
                          order.dropoffLatitude,
                          order.dropoffLongitude,
                        );
                        final routeInfo = _liveRoutes[order.id];
                        final etaSummary = routeInfo != null
                            ? '${routeInfo.durationMinutes} min · ${routeInfo.distanceKm} km'
                            : 'Est. ${order.etaLabel}';

                        return Container(
                          decoration: MarketplaceTheme.elevatedCard(
                            radius: AzaRadius.xl,
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              SizedBox(
                                height: 170,
                                width: double.infinity,
                                child: Stack(
                                  children: [
                                    AzaMapboxRouteMap(
                                      shopLocation: shopLatLng,
                                      dropoffLocation: dropoffLatLng,
                                      shopName: order.shopName,
                                      dropoffLabel: state.activeAddress.label,
                                      stage: order.stage,
                                      onRouteLoaded: (r) {
                                        if (!mounted) return;
                                        setState(
                                          () => _liveRoutes[order.id] = r,
                                        );
                                      },
                                    ),
                                    Positioned(
                                      top: 12,
                                      left: 12,
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 6,
                                        ),
                                        decoration: BoxDecoration(
                                          color: Colors.white,
                                          borderRadius: BorderRadius.circular(
                                            AzaRadius.pill,
                                          ),
                                          border: Border.all(
                                            color: MarketplaceTheme.hairline,
                                          ),
                                          boxShadow:
                                              MarketplaceTheme.dishDashShadow,
                                        ),
                                        child: Text(
                                          '${order.stage.label} · $etaSummary',
                                          style: AzaText.label.copyWith(
                                            fontSize: 11.5,
                                          ),
                                        ),
                                      ),
                                    ),
                                    Positioned(
                                      top: 12,
                                      right: 12,
                                      child: AzaCircleButton(
                                        size: 36,
                                        iconSize: 17,
                                        icon: Icons.open_in_full_rounded,
                                        backgroundColor: Colors.white,
                                        tooltip: 'Full-screen live map',
                                        onTap: () {
                                          Navigator.of(context).push(
                                            MaterialPageRoute<void>(
                                              builder: (_) =>
                                                  OrderLiveMapScreen(
                                                order: order,
                                                shop: shop,
                                                shopLocation: shopLatLng,
                                                dropoffLocation: dropoffLatLng,
                                                dropoffLabel:
                                                    state.activeAddress.label,
                                                onOpenBolt: () => _openBolt(
                                                  context,
                                                  state,
                                                  order,
                                                ),
                                                onCallShop: shop?.phone != null
                                                    ? () =>
                                                        _callShop(shop?.phone)
                                                    : null,
                                              ),
                                            ),
                                          );
                                        },
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Material(
                                color: Colors.transparent,
                                child: InkWell(
                                  onTap: () => _openOrderDetail(context, order),
                                  child: Padding(
                                    padding: const EdgeInsets.fromLTRB(
                                      14,
                                      12,
                                      12,
                                      13,
                                    ),
                                    child: Row(
                                      children: [
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                order.shopName,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: AzaText.modalTitle,
                                              ),
                                              const SizedBox(height: 2),
                                              Text(
                                                '${order.id} · $itemCount ${itemCount == 1 ? 'item' : 'items'} · ${sw ? 'Angalia maelezo' : 'Track & receipt'}',
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: AzaText.caption,
                                              ),
                                            ],
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Text(
                                          formatTzs(order.totalTzs),
                                          style: AzaText.rowAmount,
                                        ),
                                        const SizedBox(width: 4),
                                        const Icon(
                                          Icons.chevron_right_rounded,
                                          size: 20,
                                          color: MarketplaceTheme.chevron,
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}
