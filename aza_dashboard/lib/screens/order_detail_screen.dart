import 'package:flutter/material.dart';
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
import '../widgets/minimal_thumb.dart';
import 'order_receipt_screen.dart';

/// Dedicated Order Detail & Tracking screen separated from the main Orders list
/// so the list stays scannable while full timeline, route, items, receipt,
/// shop rating, and Bolt courier controls live here cleanly.
class OrderDetailScreen extends StatefulWidget {
  const OrderDetailScreen({
    super.key,
    required this.orderId,
    this.onOpenCart,
  });

  final String orderId;
  final VoidCallback? onOpenCart;

  @override
  State<OrderDetailScreen> createState() => _OrderDetailScreenState();
}

class _OrderDetailScreenState extends State<OrderDetailScreen> {
  MapboxRouteResult? _liveRoute;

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

  void _openReceipt(BuildContext context, MarketplaceOrder order) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => OrderReceiptScreen(order: order),
      ),
    );
  }

  Future<void> _showRateShopSheet(
    BuildContext context,
    MarketplaceState state,
    MarketplaceOrder order,
  ) async {
    final existing = state.reviewForOrder(order.id);
    var stars = existing?.rating ?? 5;
    final ctrl = TextEditingController(text: existing?.comment ?? '');

    await showAzaModalSheet<void>(
      context: context,
      builder: (ctx) => AzaSheetScope(
        disposables: <ChangeNotifier>[ctrl],
        builder: (ctx) => StatefulBuilder(
          builder: (ctx, setSheet) {
            return Padding(
              padding: EdgeInsets.only(
                bottom: MediaQuery.viewInsetsOf(ctx).bottom,
              ),
              child: SafeArea(
                top: false,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    AzaModalHeader(
                      title: 'Rate ${order.shopName}',
                      subtitle: 'Verified order · ${order.id}',
                    ),
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: List<Widget>.generate(5, (i) {
                              final filled = i < stars;
                              return IconButton(
                                onPressed: () => setSheet(() => stars = i + 1),
                                icon: Icon(
                                  filled
                                      ? Icons.star_rounded
                                      : Icons.star_border_rounded,
                                  size: 32,
                                  color: filled
                                      ? MarketplaceTheme.star
                                      : MarketplaceTheme.borderStrong,
                                ),
                              );
                            }),
                          ),
                          const SizedBox(height: 10),
                          TextField(
                            controller: ctrl,
                            minLines: 2,
                            maxLines: 3,
                            decoration: const InputDecoration(
                              labelText: 'Feedback (optional)',
                              hintText: 'Packing quality, accuracy, speed...',
                            ),
                          ),
                          const SizedBox(height: 16),
                          AzaPrimaryPillButton(
                            label: 'Submit rating',
                            onPressed: () {
                              state.submitShopReview(
                                shopId: order.shopId,
                                orderId: order.id,
                                rating: stars,
                                comment: ctrl.text,
                              );
                              Navigator.of(ctx).pop();
                              showAzaToast(context, 'Thanks for your review');
                            },
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<MarketplaceState>();
    final sw = state.isSwahili;
    final order =
        state.orders.where((o) => o.id == widget.orderId).firstOrNull;

    if (order == null) {
      return Scaffold(
        backgroundColor: MarketplaceTheme.canvas,
        body: Column(
          children: [
            AzaTopBar(
              title: sw ? 'Oda' : 'Order',
              leading: AzaCircleButton(
                icon: Icons.arrow_back_rounded,
                onTap: () => Navigator.of(context).pop(),
              ),
            ),
            const Expanded(
              child: Center(
                child: Text('Order not found', style: AzaText.rowSubtitle),
              ),
            ),
          ],
        ),
      );
    }

    final shop = state.shopById(order.shopId);
    final shopLatLng = LatLng(
      shop?.latitude ?? -6.7685,
      shop?.longitude ?? 39.2570,
    );
    final dropoffLatLng = LatLng(
      order.dropoffLatitude,
      order.dropoffLongitude,
    );
    final etaSummary = order.stage == OrderStage.completed
        ? 'Delivered'
        : _liveRoute != null
            ? '${_liveRoute!.durationMinutes} min · ${_liveRoute!.distanceKm} km'
            : 'Est. ${order.etaLabel}';
    final review = state.reviewForOrder(order.id);
    final itemCount = order.items.fold<int>(0, (sum, i) => sum + i.quantity);

    return Scaffold(
      backgroundColor: MarketplaceTheme.canvas,
      body: Column(
        children: [
          AzaTopBar(
            title: order.id,
            subtitle: order.shopName,
            leading: AzaCircleButton(
              icon: Icons.arrow_back_rounded,
              onTap: () => Navigator.of(context).pop(),
            ),
            actions: [
              AzaCircleButton(
                icon: Icons.receipt_long_outlined,
                tooltip: sw ? 'Risiti PDF' : 'PDF receipt',
                onTap: () => _openReceipt(context, order),
              ),
            ],
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.only(bottom: 24),
              children: [
                if (order.fulfilment == FulfilmentType.delivery) ...[
                  SizedBox(
                    height: 210,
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
                            setState(() => _liveRoute = r);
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
                              boxShadow: MarketplaceTheme.dishDashShadow,
                            ),
                            child: Text(
                              '${order.stage.label} · $etaSummary',
                              style: AzaText.label.copyWith(fontSize: 11.5),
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
                                  builder: (_) => OrderLiveMapScreen(
                                    order: order,
                                    shop: shop,
                                    shopLocation: shopLatLng,
                                    dropoffLocation: dropoffLatLng,
                                    dropoffLabel: state.activeAddress.label,
                                    onOpenBolt: () =>
                                        _openBolt(context, state, order),
                                    onCallShop: shop?.phone != null
                                        ? () => _callShop(shop?.phone)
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

                  // Pickup -> Drop-off strip + Open Bolt
                  Container(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                    decoration: const BoxDecoration(
                      color: MarketplaceTheme.surfaceSubtle,
                      border: Border(
                        top: BorderSide(color: MarketplaceTheme.divider),
                        bottom: BorderSide(color: MarketplaceTheme.divider),
                      ),
                    ),
                    child: Row(
                      children: [
                        Column(
                          children: [
                            Container(
                              width: 8,
                              height: 8,
                              decoration: const BoxDecoration(
                                color: MarketplaceTheme.primary,
                                shape: BoxShape.circle,
                              ),
                            ),
                            Container(
                              width: 1.5,
                              height: 16,
                              color: MarketplaceTheme.borderStrong,
                            ),
                            Container(
                              width: 8,
                              height: 8,
                              decoration: const BoxDecoration(
                                color: MarketplaceTheme.accentBlue,
                                shape: BoxShape.circle,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                shop?.address ?? order.shopName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AzaText.label.copyWith(fontSize: 12.5),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                order.deliveryAddress ??
                                    state.activeAddress.street,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AzaText.caption,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 10),
                        SizedBox(
                          width: 104,
                          child: AzaPrimaryPillButton(
                            height: 36,
                            icon: Icons.open_in_new_rounded,
                            label: 'Bolt',
                            onPressed: () => _openBolt(context, state, order),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],

                // 5-stage connected order progress
                AzaSectionHeader(
                  title: sw ? 'HALI YA ODA' : 'STATUS',
                  subtleBackground: true,
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                  child: Column(
                    children: OrderStage.values.map((stage) {
                      final isLast = stage == OrderStage.values.last;
                      final isCurrent = stage == order.stage;
                      final done = stage.index < order.stage.index ||
                          (isCurrent && order.stage == OrderStage.completed);
                      final lineDone = stage.index < order.stage.index;

                      return IntrinsicHeight(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            SizedBox(
                              width: 22,
                              child: Column(
                                children: [
                                  Container(
                                    width: isCurrent ? 18 : 14,
                                    height: isCurrent ? 18 : 14,
                                    margin: EdgeInsets.only(
                                      top: isCurrent ? 1 : 3,
                                    ),
                                    alignment: Alignment.center,
                                    decoration: BoxDecoration(
                                      color: done
                                          ? MarketplaceTheme.positiveFg
                                          : isCurrent
                                              ? MarketplaceTheme.positiveBg
                                              : MarketplaceTheme.surface,
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color: done || isCurrent
                                            ? MarketplaceTheme.positiveFg
                                            : MarketplaceTheme.borderStrong,
                                        width: isCurrent ? 2 : 1.5,
                                      ),
                                    ),
                                    child: done
                                        ? const Icon(
                                            Icons.check_rounded,
                                            size: 10,
                                            color: Colors.white,
                                          )
                                        : isCurrent
                                            ? Container(
                                                width: 6,
                                                height: 6,
                                                decoration: const BoxDecoration(
                                                  color: MarketplaceTheme
                                                      .positiveFg,
                                                  shape: BoxShape.circle,
                                                ),
                                              )
                                            : null,
                                  ),
                                  if (!isLast)
                                    Expanded(
                                      child: Container(
                                        width: 1.6,
                                        margin: const EdgeInsets.symmetric(
                                          vertical: 2,
                                        ),
                                        color: lineDone
                                            ? MarketplaceTheme.positiveFg
                                            : MarketplaceTheme.divider,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Padding(
                                padding: EdgeInsets.only(
                                  bottom: isLast ? 0 : 12,
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      stage.label,
                                      style: AzaText.label.copyWith(
                                        fontSize: 13,
                                        fontWeight: (done || isCurrent)
                                            ? FontWeight.w700
                                            : FontWeight.w500,
                                        color: (done || isCurrent)
                                            ? MarketplaceTheme.ink
                                            : MarketplaceTheme.subInk,
                                      ),
                                    ),
                                    Text(
                                      stage.subtitle,
                                      style: AzaText.caption
                                          .copyWith(fontSize: 11.5),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    }).toList(),
                  ),
                ),

                // Itemized list + totals
                AzaSectionHeader(
                  title: sw ? 'BIDHAA ($itemCount)' : 'ITEMS ($itemCount)',
                  subtleBackground: true,
                ),
                ...order.items.map((item) {
                  final prod = state.productById(item.productId);
                  return Container(
                    decoration: const BoxDecoration(
                      border: Border(
                        bottom: BorderSide(color: MarketplaceTheme.hairline),
                      ),
                    ),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 11,
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          padding: const EdgeInsets.all(4),
                          decoration: BoxDecoration(
                            color: MarketplaceTheme.surfaceSubtle,
                            borderRadius: BorderRadius.circular(AzaRadius.sm),
                            border: Border.all(
                              color: MarketplaceTheme.hairline,
                            ),
                          ),
                          child: ProductPhoto(
                            skuKey: prod?.skuKey ?? item.itemCode,
                            category: prod?.category ?? 'General',
                            radius: 4,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            '${item.quantity} × ${item.brand} ${item.name}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AzaText.rowTitle.copyWith(fontSize: 14),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          formatTzs(item.lineTotalTzs),
                          style: AzaText.rowAmount.copyWith(fontSize: 13.5),
                        ),
                      ],
                    ),
                  );
                }),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            sw ? 'Jumla ndogo' : 'Subtotal',
                            style: AzaText.rowSubtitle,
                          ),
                          Text(
                            formatTzs(order.subtotalTzs),
                            style: AzaText.rowSubtitle,
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            order.fulfilment == FulfilmentType.delivery
                                ? (sw ? 'Usafiri' : 'Delivery')
                                : (sw ? 'Chukua dukani' : 'Shop pickup'),
                            style: AzaText.rowSubtitle,
                          ),
                          Text(
                            order.deliveryFeeTzs == 0
                                ? 'Free'
                                : formatTzs(order.deliveryFeeTzs),
                            style: AzaText.rowSubtitle,
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            '${sw ? 'Jumla' : 'Total'} · ${order.paymentMethod.label}',
                            style: AzaText.modalTitle.copyWith(fontSize: 15),
                          ),
                          Text(
                            formatTzs(order.totalTzs),
                            style: AzaText.kpiValue.copyWith(fontSize: 16),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                // Clean hairline action rows
                AzaSectionHeader(
                  title: sw ? 'VITENDO' : 'ACTIONS',
                  subtleBackground: true,
                ),
                AzaRow(
                  leading: const Icon(
                    Icons.receipt_long_outlined,
                    size: 20,
                    color: MarketplaceTheme.ink,
                  ),
                  title: sw
                      ? 'Angalia na pakua risiti (PDF)'
                      : 'View & download PDF receipt',
                  showChevron: true,
                  onTap: () => _openReceipt(context, order),
                ),
                if (shop?.phone != null)
                  AzaRow(
                    leading: const Icon(
                      Icons.call_outlined,
                      size: 20,
                      color: MarketplaceTheme.ink,
                    ),
                    title: sw ? 'Piga simu dukani' : 'Call shop',
                    subtitle: shop!.phone,
                    showChevron: true,
                    onTap: () => _callShop(shop.phone),
                  ),
                AzaRow(
                  leading: Icon(
                    review != null
                        ? Icons.star_rounded
                        : Icons.star_border_rounded,
                    size: 20,
                    color: review != null
                        ? MarketplaceTheme.star
                        : MarketplaceTheme.ink,
                  ),
                  title: review != null
                      ? 'Rated ${review.rating}/5'
                      : (sw ? 'Kadiria duka' : 'Rate shop'),
                  subtitle: review?.comment.isNotEmpty == true
                      ? review!.comment
                      : null,
                  showChevron: true,
                  showDivider: false,
                  onTap: () => _showRateShopSheet(context, state, order),
                ),
              ],
            ),
          ),

          // Pinned Reorder CTA
          const Divider(
            height: 1,
            thickness: 1,
            color: MarketplaceTheme.divider,
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
              child: AzaPrimaryPillButton(
                label: sw ? 'Agiza tena' : 'Reorder items',
                onPressed: () {
                  state.reorder(order);
                  showAzaToast(context, 'Items added to your cart');
                  Navigator.of(context).pop();
                  widget.onOpenCart?.call();
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Full-Screen Live Mapbox Order Tracking screen pushed when expanding the map.
class OrderLiveMapScreen extends StatefulWidget {
  const OrderLiveMapScreen({
    super.key,
    required this.order,
    required this.shop,
    required this.shopLocation,
    required this.dropoffLocation,
    required this.dropoffLabel,
    required this.onOpenBolt,
    this.onCallShop,
  });

  final MarketplaceOrder order;
  final MarketplaceShop? shop;
  final LatLng shopLocation;
  final LatLng dropoffLocation;
  final String dropoffLabel;
  final VoidCallback onOpenBolt;
  final VoidCallback? onCallShop;

  @override
  State<OrderLiveMapScreen> createState() => _OrderLiveMapScreenState();
}

class _OrderLiveMapScreenState extends State<OrderLiveMapScreen> {
  MapboxRouteResult? _route;

  @override
  Widget build(BuildContext context) {
    final order = widget.order;
    final etaText = _route != null
        ? '${_route!.durationMinutes} min · ${_route!.distanceKm} km via ${_route!.roadSummary}'
        : 'Est. ${order.etaLabel}';

    return Scaffold(
      backgroundColor: MarketplaceTheme.canvas,
      body: Column(
        children: [
          Expanded(
            child: Stack(
              children: [
                AzaMapboxRouteMap(
                  shopLocation: widget.shopLocation,
                  dropoffLocation: widget.dropoffLocation,
                  shopName: order.shopName,
                  dropoffLabel: widget.dropoffLabel,
                  stage: order.stage,
                  onRouteLoaded: (r) {
                    if (mounted) setState(() => _route = r);
                  },
                ),
                SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                    child: Row(
                      children: [
                        AzaCircleButton(
                          icon: Icons.arrow_back_rounded,
                          backgroundColor: Colors.white,
                          onTap: () => Navigator.of(context).pop(),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 9,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(
                                AzaRadius.pill,
                              ),
                              boxShadow: MarketplaceTheme.dishDashShadow,
                            ),
                            child: Text(
                              '${order.id} · ${order.stage.label}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AzaText.label,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Docked Live Delivery Bottom Sheet
          Container(
            decoration: const BoxDecoration(
              color: MarketplaceTheme.canvas,
              border: Border(top: BorderSide(color: MarketplaceTheme.divider)),
            ),
            child: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            order.shopName,
                            style: AzaText.pageTitle.copyWith(fontSize: 19),
                          ),
                        ),
                        AzaStatusPill(
                          label: order.stage.label,
                          tone: order.stage == OrderStage.completed
                              ? AzaTone.positive
                              : AzaTone.neutral,
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(etaText, style: AzaText.rowSubtitle),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        if (widget.onCallShop != null) ...[
                          AzaSecondaryPillButton(
                            icon: Icons.call_outlined,
                            label: 'Call shop',
                            onPressed: widget.onCallShop,
                          ),
                          const SizedBox(width: 10),
                        ],
                        Expanded(
                          child: AzaPrimaryPillButton(
                            icon: Icons.open_in_new_rounded,
                            label: 'Open Bolt App',
                            onPressed: widget.onOpenBolt,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
