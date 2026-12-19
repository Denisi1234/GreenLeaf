import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart' hide Path;

import '../models/marketplace_models.dart';
import '../services/mapbox_service.dart';
import '../theme/marketplace_theme.dart';
import 'aza_ui.dart';
import 'minimal_thumb.dart';

/// Real interactive Mapbox delivery route map powered by Mapbox Retina Styles
/// and Mapbox Directions street routing.
class AzaMapboxRouteMap extends StatefulWidget {
  const AzaMapboxRouteMap({
    super.key,
    required this.shopLocation,
    required this.dropoffLocation,
    required this.shopName,
    required this.dropoffLabel,
    required this.stage,
    this.interactive = true,
    this.initialStyle = MapboxMapStyle.streets,
    this.showControls = true,
    this.onRouteLoaded,
  });

  final LatLng shopLocation;
  final LatLng dropoffLocation;
  final String shopName;
  final String dropoffLabel;
  final OrderStage stage;
  final bool interactive;
  final MapboxMapStyle initialStyle;
  final bool showControls;
  final ValueChanged<MapboxRouteResult>? onRouteLoaded;

  @override
  State<AzaMapboxRouteMap> createState() => _AzaMapboxRouteMapState();
}

class _AzaMapboxRouteMapState extends State<AzaMapboxRouteMap> {
  final MapController _mapController = MapController();
  final MapboxService _mapboxService = MapboxService();

  late MapboxMapStyle _style;
  late MapboxRouteResult _route;

  @override
  void initState() {
    super.initState();
    _style = widget.initialStyle;
    _route = MapboxService.fallbackRoute(
      widget.shopLocation,
      widget.dropoffLocation,
    );
    _loadRoute();
  }

  @override
  void didUpdateWidget(covariant AzaMapboxRouteMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.shopLocation != widget.shopLocation ||
        oldWidget.dropoffLocation != widget.dropoffLocation) {
      _route = MapboxService.fallbackRoute(
        widget.shopLocation,
        widget.dropoffLocation,
      );
      _loadRoute();
    }
  }

  @override
  void dispose() {
    _mapController.dispose();
    super.dispose();
  }

  Future<void> _loadRoute() async {
    final result = await _mapboxService.fetchDrivingRoute(
      origin: widget.shopLocation,
      destination: widget.dropoffLocation,
    );
    if (!mounted) return;
    setState(() => _route = result);
    widget.onRouteLoaded?.call(result);
  }

  LatLng _courierPoint() {
    final pts = _route.points;
    if (pts.length < 2) return widget.shopLocation;
    final fraction = switch (widget.stage) {
      OrderStage.placed => 0.08,
      OrderStage.confirmed => 0.25,
      OrderStage.paid => 0.45,
      OrderStage.fulfilling => 0.72,
      OrderStage.completed => 1.0,
    };
    final idx = ((pts.length - 1) * fraction).round().clamp(0, pts.length - 1);
    return pts[idx];
  }

  void _cycleStyle() {
    const styles = MapboxMapStyle.values;
    final next = styles[(_style.index + 1) % styles.length];
    setState(() => _style = next);
  }

  void _recenter() {
    if (!mounted) return;
    final bounds = LatLngBounds.fromPoints(<LatLng>[
      widget.shopLocation,
      widget.dropoffLocation,
      ..._route.points,
    ]);
    try {
      _mapController.fitCamera(
        CameraFit.bounds(
          bounds: bounds,
          padding: const EdgeInsets.fromLTRB(48, 56, 48, 56),
        ),
      );
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final bounds = LatLngBounds.fromPoints(<LatLng>[
      widget.shopLocation,
      widget.dropoffLocation,
      ..._route.points,
    ]);
    final showCourier = widget.stage != OrderStage.completed;
    final courierPt = _courierPoint();

    return ColoredBox(
      color: MarketplaceTheme.surfaceSubtle,
      child: Stack(
        children: [
          FlutterMap(
            mapController: _mapController,
            options: MapOptions(
              initialCameraFit: CameraFit.bounds(
                bounds: bounds,
                padding: const EdgeInsets.fromLTRB(48, 56, 48, 56),
              ),
              minZoom: 10,
              maxZoom: 18,
              interactionOptions: InteractionOptions(
                flags: widget.interactive
                    ? InteractiveFlag.all & ~InteractiveFlag.rotate
                    : InteractiveFlag.none,
              ),
            ),
            children: [
              if (MapboxService.hasAccessToken)
                TileLayer(
                  urlTemplate: MapboxService.tileUrlTemplate,
                  additionalOptions: <String, String>{
                    'styleId': _style.styleId,
                    'accessToken': MapboxService.accessToken,
                  },
                  tileDimension: 512,
                  zoomOffset: -1.0,
                  userAgentPackageName: 'com.azamarket.aza_dashboard',
                  evictErrorTileStrategy: EvictErrorTileStrategy.dispose,
                  errorTileCallback: (_, _, _) {},
                ),
              PolylineLayer(
                polylines: <Polyline>[
                  Polyline(
                    points: _route.points,
                    strokeWidth: 4.5,
                    color: _style == MapboxMapStyle.satellite
                        ? Colors.white
                        : MarketplaceTheme.primary,
                    borderStrokeWidth: 2.5,
                    borderColor: _style == MapboxMapStyle.satellite
                        ? MarketplaceTheme.primary
                        : Colors.white,
                  ),
                ],
              ),
              MarkerLayer(
                markers: <Marker>[
                  // Shop pickup marker
                  Marker(
                    point: widget.shopLocation,
                    width: 140,
                    height: 46,
                    alignment: Alignment.topCenter,
                    child: _MapPinBadge(
                      icon: AzaIcons.shopActive,
                      label: widget.shopName,
                      background: MarketplaceTheme.primary,
                      foreground: Colors.white,
                    ),
                  ),
                  // Customer drop-off marker
                  Marker(
                    point: widget.dropoffLocation,
                    width: 120,
                    height: 46,
                    alignment: Alignment.topCenter,
                    child: _MapPinBadge(
                      icon: Icons.location_on_rounded,
                      label: widget.dropoffLabel,
                      background: MarketplaceTheme.accentBlue,
                      foreground: Colors.white,
                    ),
                  ),
                  if (showCourier)
                    Marker(
                      point: courierPt,
                      width: 34,
                      height: 34,
                      child: Container(
                        decoration: BoxDecoration(
                          color: Colors.white,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: MarketplaceTheme.primary,
                            width: 2.5,
                          ),
                          boxShadow: MarketplaceTheme.dishDashShadow,
                        ),
                        alignment: Alignment.center,
                        child: const Icon(
                          Icons.delivery_dining_rounded,
                          size: 16,
                          color: MarketplaceTheme.primary,
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),

          // Subtle Mapbox attribution pill
          Positioned(
            left: 10,
            bottom: 10,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.88),
                borderRadius: BorderRadius.circular(AzaRadius.sm),
              ),
              child: Text(
                '© Mapbox',
                style: AzaText.caption.copyWith(
                  fontSize: 9.5,
                  fontWeight: FontWeight.w600,
                  color: MarketplaceTheme.ink,
                ),
              ),
            ),
          ),

          if (widget.showControls)
            Positioned(
              right: 12,
              bottom: 12,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AzaCircleButton(
                    size: 36,
                    iconSize: 17,
                    icon: Icons.layers_outlined,
                    backgroundColor: Colors.white,
                    tooltip: 'Style: ${_style.label}',
                    onTap: _cycleStyle,
                  ),
                  const SizedBox(height: 8),
                  AzaCircleButton(
                    size: 36,
                    iconSize: 17,
                    icon: Icons.my_location_rounded,
                    backgroundColor: Colors.white,
                    tooltip: 'Recenter route',
                    onTap: _recenter,
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// Real interactive Mapbox nearby-shops map used in `StoresScreen`.
class AzaMapboxShopsMap extends StatefulWidget {
  const AzaMapboxShopsMap({
    super.key,
    required this.shops,
    required this.userLocation,
    required this.itemCountForShop,
    required this.onOpenShop,
  });

  final List<MarketplaceShop> shops;
  final LatLng userLocation;
  final int Function(String shopId) itemCountForShop;
  final ValueChanged<MarketplaceShop> onOpenShop;

  @override
  State<AzaMapboxShopsMap> createState() => _AzaMapboxShopsMapState();
}

class _AzaMapboxShopsMapState extends State<AzaMapboxShopsMap> {
  final MapController _mapController = MapController();
  MapboxMapStyle _style = MapboxMapStyle.streets;
  String? _selectedShopId;

  MarketplaceShop? get _selectedShop {
    if (widget.shops.isEmpty) return null;
    return widget.shops
            .where((s) => s.id == _selectedShopId)
            .firstOrNull ??
        widget.shops.first;
  }

  @override
  void dispose() {
    _mapController.dispose();
    super.dispose();
  }

  void _cycleStyle() {
    const styles = MapboxMapStyle.values;
    setState(() => _style = styles[(_style.index + 1) % styles.length]);
  }

  void _fitAll() {
    if (!mounted) return;
    final pts = <LatLng>[
      widget.userLocation,
      ...widget.shops.map((s) => LatLng(s.latitude, s.longitude)),
    ];
    if (pts.length < 2) return;
    try {
      _mapController.fitCamera(
        CameraFit.bounds(
          bounds: LatLngBounds.fromPoints(pts),
          padding: const EdgeInsets.fromLTRB(44, 56, 44, 150),
        ),
      );
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final selected = _selectedShop;
    final pts = <LatLng>[
      widget.userLocation,
      ...widget.shops.map((s) => LatLng(s.latitude, s.longitude)),
    ];
    final initialFit = pts.length >= 2
        ? CameraFit.bounds(
            bounds: LatLngBounds.fromPoints(pts),
            padding: const EdgeInsets.fromLTRB(44, 56, 44, 150),
          )
        : null;

    return ColoredBox(
      color: MarketplaceTheme.surfaceSubtle,
      child: Stack(
        children: [
          FlutterMap(
            mapController: _mapController,
            options: MapOptions(
              initialCenter: widget.userLocation,
              initialZoom: 13.2,
              initialCameraFit: initialFit,
              minZoom: 10,
              maxZoom: 18,
              interactionOptions: const InteractionOptions(
                flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
              ),
            ),
            children: [
              if (MapboxService.hasAccessToken)
                TileLayer(
                  urlTemplate: MapboxService.tileUrlTemplate,
                  additionalOptions: <String, String>{
                    'styleId': _style.styleId,
                    'accessToken': MapboxService.accessToken,
                  },
                  tileDimension: 512,
                  zoomOffset: -1.0,
                  userAgentPackageName: 'com.azamarket.aza_dashboard',
                  evictErrorTileStrategy: EvictErrorTileStrategy.dispose,
                  errorTileCallback: (_, _, _) {},
                ),
              MarkerLayer(
                markers: <Marker>[
                  // Customer location blue dot
                  Marker(
                    point: widget.userLocation,
                    width: 24,
                    height: 24,
                    child: Container(
                      decoration: BoxDecoration(
                        color: MarketplaceTheme.accentBlue,
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 3),
                        boxShadow: MarketplaceTheme.dishDashShadow,
                      ),
                    ),
                  ),
                  // Participating shop pins
                  for (final shop in widget.shops)
                    Marker(
                      point: LatLng(shop.latitude, shop.longitude),
                      width: 144,
                      height: 44,
                      alignment: Alignment.topCenter,
                      child: GestureDetector(
                        onTap: () {
                          setState(() => _selectedShopId = shop.id);
                          try {
                            _mapController.move(
                              LatLng(shop.latitude, shop.longitude),
                              14.5,
                            );
                          } catch (_) {}
                        },
                        child: _MapPinBadge(
                          icon: AzaIcons.shopActive,
                          label:
                              '${shop.name.split(' ').first} · ★${shop.rating.toStringAsFixed(1)}',
                          background: selected?.id == shop.id
                              ? MarketplaceTheme.primary
                              : Colors.white,
                          foreground: selected?.id == shop.id
                              ? Colors.white
                              : MarketplaceTheme.ink,
                          bordered: selected?.id != shop.id,
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),

          // Floating style & recenter buttons
          Positioned(
            top: 12,
            right: 12,
            child: Column(
              children: [
                AzaCircleButton(
                  size: 38,
                  iconSize: 18,
                  icon: Icons.layers_outlined,
                  backgroundColor: Colors.white,
                  tooltip: 'Style: ${_style.label}',
                  onTap: _cycleStyle,
                ),
                const SizedBox(height: 8),
                AzaCircleButton(
                  size: 38,
                  iconSize: 18,
                  icon: Icons.my_location_rounded,
                  backgroundColor: Colors.white,
                  tooltip: 'Fit all shops',
                  onTap: _fitAll,
                ),
              ],
            ),
          ),

          // Mapbox attribution
          Positioned(
            left: 12,
            top: 12,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.92),
                borderRadius: BorderRadius.circular(AzaRadius.sm),
                border: Border.all(color: MarketplaceTheme.hairline),
              ),
              child: Text(
                '© Mapbox · ${_style.label}',
                style: AzaText.caption.copyWith(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w600,
                  color: MarketplaceTheme.ink,
                ),
              ),
            ),
          ),

          // Selected shop floating Aza card at bottom
          if (selected != null)
            Positioned(
              left: 16,
              right: 16,
              bottom: 16,
              child: Material(
                color: MarketplaceTheme.surface,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AzaRadius.lg),
                  side: const BorderSide(color: MarketplaceTheme.border),
                ),
                elevation: 4,
                shadowColor: const Color(0x1F000000),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () => widget.onOpenShop(selected),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Row(
                      children: [
                        ShopPhoto(
                          shopId: selected.id,
                          imageUrl: selected.imageUrl,
                          width: 58,
                          height: 58,
                          radius: AzaRadius.md,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                selected.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AzaText.modalTitle.copyWith(
                                  fontSize: 15,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${selected.distanceKm.toStringAsFixed(1)} km · ${selected.etaMinutes} · ${widget.itemCountForShop(selected.id)} items',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AzaText.caption,
                              ),
                              const SizedBox(height: 3),
                              Row(
                                children: [
                                  const Icon(
                                    Icons.star_rounded,
                                    size: 14,
                                    color: MarketplaceTheme.star,
                                  ),
                                  const SizedBox(width: 3),
                                  Text(
                                    '${selected.rating.toStringAsFixed(1)} (${selected.reviewCount})',
                                    style: AzaText.label.copyWith(fontSize: 12),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    'Delivery ${formatTzs(selected.deliveryFeeTzs)}',
                                    style: AzaText.caption,
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        SizedBox(
                          width: 78,
                          child: AzaPrimaryPillButton(
                            height: 38,
                            label: 'Open',
                            onPressed: () => widget.onOpenShop(selected),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _MapPinBadge extends StatelessWidget {
  const _MapPinBadge({
    required this.icon,
    required this.label,
    required this.background,
    required this.foreground,
    this.bordered = false,
  });

  final IconData icon;
  final String label;
  final Color background;
  final Color foreground;
  final bool bordered;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          constraints: const BoxConstraints(maxWidth: 136),
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
          decoration: BoxDecoration(
            color: background,
            borderRadius: BorderRadius.circular(AzaRadius.pill),
            border: bordered
                ? Border.all(color: MarketplaceTheme.ink, width: 1.2)
                : Border.all(color: Colors.white, width: 1.5),
            boxShadow: MarketplaceTheme.dishDashShadow,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 13, color: foreground),
              const SizedBox(width: 4),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: AzaText.fontFamily,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: foreground,
                  ),
                ),
              ),
            ],
          ),
        ),
        CustomPaint(
          size: const Size(10, 6),
          painter: _PinTailPainter(color: background),
        ),
      ],
    );
  }
}

class _PinTailPainter extends CustomPainter {
  const _PinTailPainter({required this.color});
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width / 2, size.height)
      ..lineTo(size.width, 0)
      ..close();
    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(covariant _PinTailPainter oldDelegate) =>
      oldDelegate.color != color;
}
