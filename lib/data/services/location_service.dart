import 'dart:convert';

import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;

import '../../config/app_config.dart';
import '../../domain/models/location_snapshot.dart';

class LocationAccessException implements Exception {
  LocationAccessException(this.message, {this.isPermanent = false});

  final String message;
  final bool isPermanent;

  @override
  String toString() => message;
}

class LocationService {
  Future<LocationSnapshot> getCurrentLocation() async {
    final serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      throw LocationAccessException(
        'Location services (GPS) are disabled. Please enable GPS in device settings.',
      );
    }

    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) {
        throw LocationAccessException(
          'Location permission is required to display and transmit your GPS position.',
        );
      }
    }

    if (permission == LocationPermission.deniedForever) {
      throw LocationAccessException(
        'Location permission is permanently denied. Enable it in Android App Settings.',
        isPermanent: true,
      );
    }

    final position = await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        timeLimit: Duration(seconds: 12),
      ),
    );

    final address = await reverseGeocode(position.latitude, position.longitude);
    return LocationSnapshot(
      latitude: position.latitude,
      longitude: position.longitude,
      locationName: address,
      capturedAt: DateTime.now(),
    );
  }

  Future<String> reverseGeocode(double latitude, double longitude) async {
    try {
      final placemarks =
          await Geocoding().placemarkFromCoordinates(latitude, longitude);
      if (placemarks.isNotEmpty) {
        final p = placemarks.first;
        final parts = <String>[
          if ((p.street ?? '').trim().isNotEmpty) p.street!.trim(),
          if ((p.subLocality ?? '').trim().isNotEmpty) p.subLocality!.trim(),
          if ((p.locality ?? '').trim().isNotEmpty) p.locality!.trim(),
          if ((p.administrativeArea ?? '').trim().isNotEmpty)
            p.administrativeArea!.trim(),
        ];
        final unique = <String>[];
        for (final part in parts) {
          if (!unique.contains(part)) {
            unique.add(part);
          }
        }
        if (unique.isNotEmpty) {
          return unique.join(', ');
        }
      }
    } catch (_) {
      // Try OpenStreetMap Nominatim fallback below.
    }

    try {
      final uri = Uri.https('nominatim.openstreetmap.org', '/reverse', {
        'format': 'jsonv2',
        'lat': latitude.toString(),
        'lon': longitude.toString(),
      });
      final response = await http
          .get(uri, headers: {'User-Agent': '${AppConfig.appName}/${AppConfig.appVersion}'})
          .timeout(const Duration(seconds: 6));
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        final displayName = (data['display_name'] ?? '').toString().trim();
        if (displayName.isNotEmpty) {
          return displayName;
        }
      }
    } catch (_) {
      // Fallback to formatted coordinate string below.
    }

    return 'GPS (${latitude.toStringAsFixed(5)}, ${longitude.toStringAsFixed(5)})';
  }

  Future<LocationSnapshot?> geocodeLocation(String query) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) return null;

    try {
      final locations = await Geocoding().locationFromAddress(trimmed);
      if (locations.isNotEmpty) {
        final loc = locations.first;
        final resolvedName = await reverseGeocode(loc.latitude, loc.longitude);
        return LocationSnapshot(
          latitude: loc.latitude,
          longitude: loc.longitude,
          locationName: resolvedName.startsWith('GPS (') ? trimmed : resolvedName,
          capturedAt: DateTime.now(),
        );
      }
    } catch (_) {
      // Fall back to OpenStreetMap Nominatim search below.
    }

    try {
      final uri = Uri.https('nominatim.openstreetmap.org', '/search', {
        'format': 'jsonv2',
        'limit': '1',
        'q': trimmed,
      });
      final response = await http
          .get(uri, headers: {'User-Agent': '${AppConfig.appName}/${AppConfig.appVersion}'})
          .timeout(const Duration(seconds: 8));
      if (response.statusCode == 200) {
        final results = jsonDecode(response.body);
        if (results is List && results.isNotEmpty) {
          final first = results.first as Map<String, dynamic>;
          final lat = double.tryParse(first['lat'].toString());
          final lng = double.tryParse(first['lon'].toString());
          if (lat != null && lng != null) {
            final name = (first['display_name'] ?? trimmed).toString().trim();
            return LocationSnapshot(
              latitude: lat,
              longitude: lng,
              locationName: name.isNotEmpty ? name : trimmed,
              capturedAt: DateTime.now(),
            );
          }
        }
      }
    } catch (_) {
      return null;
    }

    return null;
  }
}
