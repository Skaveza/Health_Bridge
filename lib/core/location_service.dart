import 'package:geolocator/geolocator.dart';
import 'package:geocoding/geocoding.dart';

class LocationService {

  /// Check and request location permission.
  /// Returns true if granted.
  static Future<bool> requestPermission() async {
    LocationPermission permission = await Geolocator.checkPermission();

    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }

    return permission == LocationPermission.always ||
        permission == LocationPermission.whileInUse;
  }

  /// Get exact GPS coordinates.
  /// Returns formatted string: "lat,lng"
  static Future<String> getExactLocation() async {
    final granted = await requestPermission();
    if (!granted) throw Exception('Location permission denied');

    final position = await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        timeLimit: Duration(seconds: 10),
      ),
    );

    return '${position.latitude.toStringAsFixed(6)},${position.longitude.toStringAsFixed(6)}';
  }

  /// Get approximate area — district/town level only.
  /// Never returns a street address.
  static Future<String> getApproximateArea() async {
    final granted = await requestPermission();
    if (!granted) throw Exception('Location permission denied');

    final position = await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.low,
        timeLimit: Duration(seconds: 10),
      ),
    );

    try {
      // Reverse geocode to get place name
      final placemarks = await placemarkFromCoordinates(
        position.latitude,
        position.longitude,
      );

      if (placemarks.isEmpty) {
        return 'Approximate area: unknown';
      }

      final place = placemarks.first;

      // Return only district/county/country — never street or house
      final parts = <String>[];
      if (place.subAdministrativeArea?.isNotEmpty == true) {
        parts.add(place.subAdministrativeArea!);
      }
      if (place.administrativeArea?.isNotEmpty == true) {
        parts.add(place.administrativeArea!);
      }
      if (place.country?.isNotEmpty == true) {
        parts.add(place.country!);
      }

      return 'Approximate area: ${parts.join(', ')}';
    } catch (_) {
      // Geocoding failed — return coordinates rounded to ~10km precision
      final lat = (position.latitude * 10).round() / 10;
      final lng = (position.longitude * 10).round() / 10;
      return 'Approximate area: near $lat, $lng';
    }
  }

  /// Format exact coords as a Google Maps link
  static String toMapsLink(String latLng) {
    return 'https://maps.google.com/?q=$latLng';
  }
}