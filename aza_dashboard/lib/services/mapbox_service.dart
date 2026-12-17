import 'dart:convert';
import 'dart:math' as math;

import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';

enum MapboxMapStyle {
  streets('streets-v12', 'Streets'),
  light('light-v11', 'Minimal'),
  satellite('satellite-streets-v12', 'Satellite');

  const MapboxMapStyle(this.styleId, this.label);
  final String styleId;
  final String label;
}

class MapboxPlace {
  const MapboxPlace({
    required this.latitude,
    required this.longitude,
    required this.area,
    required this.street,
    required this.fullLabel,
  });

  final double latitude;
  final double longitude;
  final String area;
  final String street;
  final String fullLabel;

  LatLng get point => LatLng(latitude, longitude);
}

class MapboxRouteResult {
  const MapboxRouteResult({
    required this.points,
    required this.distanceKm,
    required this.durationMinutes,
    required this.roadSummary,
    required this.isLiveDirections,
  });

  final List<LatLng> points;
  final double distanceKm;
  final int durationMinutes;
  final String roadSummary;
  final bool isLiveDirections;
}

/// Live Mapbox Styles, Directions & Geocoding integration for Aza Market.
class MapboxService {
  MapboxService({http.Client? client}) : _client = client ?? _sharedClient;

  static final http.Client _sharedClient = http.Client();

  static const String accessToken = String.fromEnvironment(
    'MAPBOX_ACCESS_TOKEN',
  );

  static bool get hasAccessToken => accessToken.trim().isNotEmpty;

  static const String tileUrlTemplate =
      'https://api.mapbox.com/styles/v1/mapbox/{styleId}/tiles/512/{z}/{x}/{y}@2x?access_token={accessToken}';

  static final Map<String, MapboxRouteResult> _routeCache =
      <String, MapboxRouteResult>{};

  final http.Client _client;

  static String _cacheKey(LatLng a, LatLng b) =>
      '${a.latitude.toStringAsFixed(4)},${a.longitude.toStringAsFixed(4)}->'
      '${b.latitude.toStringAsFixed(4)},${b.longitude.toStringAsFixed(4)}';

  /// Returns an immediate fallback route before or when offline.
  static MapboxRouteResult fallbackRoute(LatLng origin, LatLng destination) {
    final km = haversineKm(origin, destination);
    final mins = math.max(5, (km * 3.8).round());
    return MapboxRouteResult(
      points: <LatLng>[origin, destination],
      distanceKm: double.parse(km.toStringAsFixed(1)),
      durationMinutes: mins,
      roadSummary: 'Direct route',
      isLiveDirections: false,
    );
  }

  /// Reverse-geocodes any real GPS or map-pinned coordinate into a readable
  /// area and street anywhere in the world via Mapbox Geocoding API.
  Future<MapboxPlace> reverseGeocode(LatLng point) async {
    if (!hasAccessToken) return fallbackPlace(point);
    try {
      final uri = Uri.parse(
        'https://api.mapbox.com/geocoding/v5/mapbox.places/'
        '${point.longitude},${point.latitude}.json'
        '?types=address,poi,neighborhood,locality,place,district&limit=1'
        '&access_token=$accessToken',
      );
      final res = await _client.get(uri).timeout(const Duration(seconds: 6));
      if (res.statusCode == 200) {
        final decoded = jsonDecode(res.body) as Map<String, dynamic>;
        final features = decoded['features'] as List<dynamic>?;
        if (features != null && features.isNotEmpty) {
          final parsed = _parseFeature(
            features.first as Map<String, dynamic>,
            fallbackPoint: point,
          );
          if (parsed != null) return parsed;
        }
      }
    } catch (_) {
      // Offline or test environments fall back cleanly to coordinate label.
    }
    return fallbackPlace(point);
  }

  /// Searches real streets, neighborhoods, landmarks, and cities worldwide
  /// using Mapbox Forward Geocoding API.
  Future<List<MapboxPlace>> searchPlaces(
    String query, {
    LatLng? proximity,
  }) async {
    final trimmed = query.trim();
    if (trimmed.length < 2 || !hasAccessToken) return const <MapboxPlace>[];
    try {
      final prox = proximity != null
          ? '&proximity=${proximity.longitude},${proximity.latitude}'
          : '';
      final uri = Uri.parse(
        'https://api.mapbox.com/geocoding/v5/mapbox.places/'
        '${Uri.encodeComponent(trimmed)}.json'
        '?autocomplete=true&limit=5$prox&access_token=$accessToken',
      );
      final res = await _client.get(uri).timeout(const Duration(seconds: 6));
      if (res.statusCode == 200) {
        final decoded = jsonDecode(res.body) as Map<String, dynamic>;
        final features = decoded['features'] as List<dynamic>? ?? const [];
        final results = <MapboxPlace>[];
        for (final raw in features.whereType<Map<String, dynamic>>()) {
          final parsed = _parseFeature(raw);
          if (parsed != null) results.add(parsed);
        }
        return results;
      }
    } catch (_) {
      // Fall through cleanly when offline.
    }
    return const <MapboxPlace>[];
  }

  static MapboxPlace fallbackPlace(LatLng point) {
    final coords =
        '${point.latitude.toStringAsFixed(4)}, ${point.longitude.toStringAsFixed(4)}';
    return MapboxPlace(
      latitude: point.latitude,
      longitude: point.longitude,
      area: 'Pinned location',
      street: coords,
      fullLabel: coords,
    );
  }

  static MapboxPlace? _parseFeature(
    Map<String, dynamic> feature, {
    LatLng? fallbackPoint,
  }) {
    final center = feature['center'] as List<dynamic>?;
    final double lat;
    final double lng;
    if (center != null && center.length >= 2) {
      lng = (center[0] as num).toDouble();
      lat = (center[1] as num).toDouble();
    } else if (fallbackPoint != null) {
      lat = fallbackPoint.latitude;
      lng = fallbackPoint.longitude;
    } else {
      return null;
    }

    final text = (feature['text'] as String? ?? '').trim();
    final placeName = (feature['place_name'] as String? ?? '').trim();
    final contextList = feature['context'] as List<dynamic>? ?? const [];

    String? neighborhood;
    String? locality;
    String? place;
    String? region;
    for (final rawCtx in contextList.whereType<Map<String, dynamic>>()) {
      final id = (rawCtx['id'] as String? ?? '').toLowerCase();
      final ctxText = (rawCtx['text'] as String? ?? '').trim();
      if (ctxText.isEmpty) continue;
      if (id.startsWith('neighborhood')) {
        neighborhood ??= ctxText;
      } else if (id.startsWith('locality')) {
        locality ??= ctxText;
      } else if (id.startsWith('place')) {
        place ??= ctxText;
      } else if (id.startsWith('region')) {
        region ??= ctxText;
      }
    }

    final primaryArea = neighborhood ??
        locality ??
        (text.isNotEmpty ? text : null) ??
        place ??
        'Pinned location';
    final secondaryCity = (place != null && place != primaryArea)
        ? place
        : (region != null && region != primaryArea ? region : null);
    final area = secondaryCity != null ? '$primaryArea, $secondaryCity' : primaryArea;
    final street = text.isNotEmpty
        ? text
        : (placeName.isNotEmpty
            ? placeName.split(',').first.trim()
            : '${lat.toStringAsFixed(4)}, ${lng.toStringAsFixed(4)}');

    return MapboxPlace(
      latitude: lat,
      longitude: lng,
      area: area,
      street: street,
      fullLabel: placeName.isNotEmpty ? placeName : area,
    );
  }

  /// Fetches real street-level driving route from Mapbox Directions API.
  Future<MapboxRouteResult> fetchDrivingRoute({
    required LatLng origin,
    required LatLng destination,
  }) async {
    final key = _cacheKey(origin, destination);
    final cached = _routeCache[key];
    if (cached != null) return cached;
    if (!hasAccessToken) return fallbackRoute(origin, destination);

    try {
      final uri = Uri.parse(
        'https://api.mapbox.com/directions/v5/mapbox/driving/'
        '${origin.longitude},${origin.latitude};'
        '${destination.longitude},${destination.latitude}'
        '?geometries=geojson&overview=full&access_token=$accessToken',
      );
      final res = await _client.get(uri).timeout(const Duration(seconds: 8));
      if (res.statusCode == 200) {
        final jsonMap = jsonDecode(res.body) as Map<String, dynamic>;
        final routes = jsonMap['routes'] as List<dynamic>?;
        if (routes != null && routes.isNotEmpty) {
          final first = routes.first as Map<String, dynamic>;
          final geometry = first['geometry'] as Map<String, dynamic>?;
          final coords = geometry?['coordinates'] as List<dynamic>?;
          if (coords != null && coords.length >= 2) {
            final points = coords
                .whereType<List<dynamic>>()
                .where((c) => c.length >= 2)
                .map(
                  (c) => LatLng(
                    (c[1] as num).toDouble(),
                    (c[0] as num).toDouble(),
                  ),
                )
                .toList();
            final distanceMeters = (first['distance'] as num?)?.toDouble() ?? 0;
            final durationSeconds =
                (first['duration'] as num?)?.toDouble() ?? 0;
            final legs = first['legs'] as List<dynamic>?;
            final summary = (legs != null && legs.isNotEmpty)
                ? ((legs.first as Map<String, dynamic>)['summary'] as String? ??
                    'Direct route')
                : 'Direct route';

            final result = MapboxRouteResult(
              points: points,
              distanceKm:
                  double.parse((distanceMeters / 1000).toStringAsFixed(1)),
              durationMinutes: math.max(3, (durationSeconds / 60).round()),
              roadSummary: summary.trim().isEmpty ? 'Direct route' : summary,
              isLiveDirections: true,
            );
            _routeCache[key] = result;
            return result;
          }
        }
      }
    } catch (_) {
      // Offline or test environment falls back gracefully.
    }
    return fallbackRoute(origin, destination);
  }

  static double haversineKm(LatLng a, LatLng b) {
    const r = 6371.0;
    final dLat = _degToRad(b.latitude - a.latitude);
    final dLon = _degToRad(b.longitude - a.longitude);
    final sinLat = math.sin(dLat / 2);
    final sinLon = math.sin(dLon / 2);
    final h = sinLat * sinLat +
        math.cos(_degToRad(a.latitude)) *
            math.cos(_degToRad(b.latitude)) *
            sinLon *
            sinLon;
    return 2 * r * math.asin(math.sqrt(h.clamp(0.0, 1.0)));
  }

  static double _degToRad(double deg) => deg * (math.pi / 180.0);
}
