import 'dart:async';

import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

import 'mapbox_service.dart';

class DetectedLocation {
  const DetectedLocation({
    required this.latitude,
    required this.longitude,
    required this.area,
    required this.street,
  });

  final double latitude;
  final double longitude;
  final String area;
  final String street;
}

class LocationLookupResult {
  const LocationLookupResult({
    this.location,
    this.errorMessage,
    this.permissionDenied = false,
    this.serviceDisabled = false,
  });

  final DetectedLocation? location;
  final String? errorMessage;
  final bool permissionDenied;
  final bool serviceDisabled;

  bool get ok => location != null;
}

/// Real GPS + Mapbox reverse-geocoding location service.
/// Prompts the OS location permission dialog and resolves the shopper's actual
/// coordinates and real place name anywhere in the country or world—never
/// snapping to a fixed list of neighborhoods.
class LocationService {
  LocationService({MapboxService? mapboxService})
      : _mapbox = mapboxService ?? MapboxService();

  final MapboxService _mapbox;

  Future<LocationLookupResult> detectCurrentLocation() async {
    try {
      final enabled = await Geolocator.isLocationServiceEnabled();
      if (!enabled) {
        return const LocationLookupResult(
          serviceDisabled: true,
          errorMessage: 'Turn on GPS or pick your location on the map.',
        );
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        return const LocationLookupResult(
          permissionDenied: true,
          errorMessage:
              'Location permission was denied. Pin your location on the map.',
        );
      }

      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 12),
        ),
      );

      final place = await _mapbox.reverseGeocode(
        LatLng(pos.latitude, pos.longitude),
      );
      return LocationLookupResult(
        location: DetectedLocation(
          latitude: pos.latitude,
          longitude: pos.longitude,
          area: place.area,
          street: place.street,
        ),
      );
    } on TimeoutException {
      return const LocationLookupResult(
        errorMessage: 'GPS lookup timed out. Pin your location on the map.',
      );
    } catch (_) {
      return const LocationLookupResult(
        errorMessage: 'Could not read GPS right now. Pin your location on the map.',
      );
    }
  }
}
