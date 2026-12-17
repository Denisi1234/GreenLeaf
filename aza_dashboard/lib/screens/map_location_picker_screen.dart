import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart' hide Path;

import '../services/location_service.dart';
import '../services/mapbox_service.dart';
import '../theme/marketplace_theme.dart';
import '../widgets/aza_ui.dart';

/// Full-screen real Mapbox interactive location picker:
/// - Search any town, street, or landmark worldwide via Mapbox Geocoding
/// - Pan/drag the map smoothly under the center pin with live reverse geocoding
/// - One-tap GPS locate button to jump directly to the user's current position
class MapLocationPickerScreen extends StatefulWidget {
  const MapLocationPickerScreen({
    super.key,
    required this.initialPoint,
    this.isSwahili = false,
    this.confirmLabel,
  });

  final LatLng initialPoint;
  final bool isSwahili;
  final String? confirmLabel;

  @override
  State<MapLocationPickerScreen> createState() =>
      _MapLocationPickerScreenState();
}

class _MapLocationPickerScreenState extends State<MapLocationPickerScreen> {
  final MapController _mapController = MapController();
  final MapboxService _mapbox = MapboxService();
  final TextEditingController _searchCtrl = TextEditingController();

  late LatLng _pinnedPoint = widget.initialPoint;
  late MapboxPlace _resolvedPlace = MapboxService.fallbackPlace(
    widget.initialPoint,
  );
  List<MapboxPlace> _searchResults = const <MapboxPlace>[];
  bool _resolving = false;
  bool _searching = false;
  bool _locating = false;
  Timer? _geocodeDebounce;
  Timer? _searchDebounce;

  @override
  void initState() {
    super.initState();
    _reverseGeocode(_pinnedPoint);
  }

  @override
  void dispose() {
    _geocodeDebounce?.cancel();
    _searchDebounce?.cancel();
    _searchCtrl.dispose();
    _mapController.dispose();
    super.dispose();
  }

  void _onCameraMoved(LatLng center) {
    _pinnedPoint = center;
    _geocodeDebounce?.cancel();
    _geocodeDebounce = Timer(const Duration(milliseconds: 420), () {
      _reverseGeocode(center);
    });
  }

  Future<void> _reverseGeocode(LatLng point) async {
    if (!mounted) return;
    setState(() => _resolving = true);
    final place = await _mapbox.reverseGeocode(point);
    if (!mounted) return;
    setState(() {
      _resolvedPlace = place;
      _resolving = false;
    });
  }

  void _onSearchChanged(String raw) {
    _searchDebounce?.cancel();
    if (raw.trim().length < 2) {
      setState(() {
        _searchResults = const <MapboxPlace>[];
        _searching = false;
      });
      return;
    }
    setState(() => _searching = true);
    _searchDebounce = Timer(const Duration(milliseconds: 350), () async {
      final results = await _mapbox.searchPlaces(
        raw,
        proximity: _pinnedPoint,
      );
      if (!mounted) return;
      setState(() {
        _searchResults = results;
        _searching = false;
      });
    });
  }

  void _selectSearchResult(MapboxPlace place) {
    HapticFeedback.selectionClick();
    FocusScope.of(context).unfocus();
    setState(() {
      _pinnedPoint = place.point;
      _resolvedPlace = place;
      _searchResults = const <MapboxPlace>[];
      _searchCtrl.clear();
    });
    try {
      _mapController.move(place.point, 15.2);
    } catch (_) {}
  }

  Future<void> _locateMe() async {
    if (_locating) return;
    HapticFeedback.selectionClick();
    setState(() => _locating = true);
    final res = await LocationService(mapboxService: _mapbox)
        .detectCurrentLocation();
    if (!mounted) return;
    setState(() => _locating = false);
    if (res.ok && res.location != null) {
      final loc = res.location!;
      final pt = LatLng(loc.latitude, loc.longitude);
      setState(() {
        _pinnedPoint = pt;
        _resolvedPlace = MapboxPlace(
          latitude: loc.latitude,
          longitude: loc.longitude,
          area: loc.area,
          street: loc.street,
          fullLabel: '${loc.street}, ${loc.area}',
        );
      });
      try {
        _mapController.move(pt, 15.5);
      } catch (_) {}
    } else if (res.errorMessage != null) {
      showAzaToast(context, res.errorMessage!, isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final sw = widget.isSwahili;

    return Scaffold(
      backgroundColor: MarketplaceTheme.surface,
      body: Column(
        children: [
          AzaModalHeader(
            title: sw ? 'Chagua eneo kwenye ramani' : 'Choose location',
            useBack: true,
            showDragHandle: false,
            showDivider: false,
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
            child: AzaSearchField(
              controller: _searchCtrl,
              hintText: sw
                  ? 'Tafuta mtaa, mji au alama yoyote...'
                  : 'Search any street, area, or city...',
              onChanged: _onSearchChanged,
              onClear: () => setState(() {
                _searchResults = const <MapboxPlace>[];
                _searching = false;
              }),
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: Stack(
              children: [
                FlutterMap(
                  mapController: _mapController,
                  options: MapOptions(
                    initialCenter: _pinnedPoint,
                    initialZoom: 14.2,
                    minZoom: 4,
                    maxZoom: 18,
                    interactionOptions: const InteractionOptions(
                      flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
                    ),
                    onPositionChanged: (camera, hasGesture) {
                      if (hasGesture) {
                        _onCameraMoved(camera.center);
                      }
                    },
                  ),
                  children: [
                    TileLayer(
                      urlTemplate: MapboxService.tileUrlTemplate,
                      additionalOptions: <String, String>{
                        'styleId': MapboxMapStyle.streets.styleId,
                        'accessToken': MapboxService.accessToken,
                      },
                      tileDimension: 512,
                      zoomOffset: -1.0,
                      userAgentPackageName: 'com.azamarket.aza_dashboard',
                      evictErrorTileStrategy: EvictErrorTileStrategy.dispose,
                      errorTileCallback: (_, _, _) {},
                    ),
                  ],
                ),

                // Centered precision map pin
                IgnorePointer(
                  child: Center(
                    child: Transform.translate(
                      offset: const Offset(0, -18),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 38,
                            height: 38,
                            decoration: BoxDecoration(
                              color: MarketplaceTheme.primary,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: Colors.white,
                                width: 3,
                              ),
                              boxShadow: const [
                                BoxShadow(
                                  color: Color(0x33000000),
                                  blurRadius: 10,
                                  offset: Offset(0, 4),
                                ),
                              ],
                            ),
                            child: const Icon(
                              Icons.location_on_rounded,
                              size: 20,
                              color: Colors.white,
                            ),
                          ),
                          Container(
                            width: 2.5,
                            height: 10,
                            color: MarketplaceTheme.primary,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),

                // Mapbox attribution
                Positioned(
                  left: 12,
                  bottom: 12,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.9),
                      borderRadius: BorderRadius.circular(AzaRadius.pill),
                    ),
                    child: const Text(
                      '© Mapbox',
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                        color: MarketplaceTheme.subInk,
                      ),
                    ),
                  ),
                ),

                // Live GPS recenter button
                Positioned(
                  right: 16,
                  bottom: 16,
                  child: Material(
                    color: MarketplaceTheme.surface,
                    shape: const CircleBorder(),
                    elevation: 3,
                    child: InkWell(
                      customBorder: const CircleBorder(),
                      onTap: _locating ? null : _locateMe,
                      child: SizedBox(
                        width: 46,
                        height: 46,
                        child: Center(
                          child: _locating
                              ? const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: MarketplaceTheme.ink,
                                  ),
                                )
                              : const Icon(
                                  Icons.my_location_rounded,
                                  size: 20,
                                  color: MarketplaceTheme.ink,
                                ),
                        ),
                      ),
                    ),
                  ),
                ),

                // Live Mapbox autocomplete search overlay
                if (_searching || _searchResults.isNotEmpty)
                  Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    child: Material(
                      color: MarketplaceTheme.surface,
                      elevation: 4,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (_searching)
                            const LinearProgressIndicator(
                              minHeight: 2,
                              color: MarketplaceTheme.ink,
                              backgroundColor: MarketplaceTheme.hairline,
                            ),
                          for (var i = 0; i < _searchResults.length; i++)
                            AzaRow(
                              leading: const Icon(
                                Icons.location_on_outlined,
                                size: 20,
                                color: MarketplaceTheme.ink,
                              ),
                              title: _searchResults[i].street,
                              subtitle: _searchResults[i].area,
                              showDivider: i < _searchResults.length - 1,
                              onTap: () =>
                                  _selectSearchResult(_searchResults[i]),
                            ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),

          // Pinned clean bottom confirmation footer
          Container(
            decoration: const BoxDecoration(
              color: MarketplaceTheme.surface,
              border: Border(
                top: BorderSide(color: MarketplaceTheme.divider),
              ),
            ),
            child: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        const Icon(
                          Icons.location_on_outlined,
                          size: 20,
                          color: MarketplaceTheme.ink,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _resolving
                                    ? (sw
                                        ? 'Inatambua eneo...'
                                        : 'Finding address...')
                                    : _resolvedPlace.area,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AzaText.rowTitle.copyWith(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                _resolvedPlace.street,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AzaText.caption,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    AzaPrimaryPillButton(
                      label: widget.confirmLabel ??
                          (sw ? 'Thibitisha eneo hili' : 'Confirm location'),
                      onPressed: () {
                        Navigator.of(context).pop<MapboxPlace>(
                          MapboxPlace(
                            latitude: _pinnedPoint.latitude,
                            longitude: _pinnedPoint.longitude,
                            area: _resolvedPlace.area,
                            street: _resolvedPlace.street,
                            fullLabel: _resolvedPlace.fullLabel,
                          ),
                        );
                      },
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
