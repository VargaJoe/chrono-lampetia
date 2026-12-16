// Copyright (c) 2025-2026 VargaJoe
// SPDX-License-Identifier: LicenseRef-Chrono-Lampetia-1.0

import 'package:geolocator/geolocator.dart';

class LocationFix {
  final Position position;
  final bool isCached;
  const LocationFix(this.position, {this.isCached = false});
}

class LocationService {
  /// Resolves the device position for Helio / clock loading.
  ///
  /// Permission and service failures return short, stable English strings that
  /// Helio maps to the "HELY KELL" error row (no raw exception dumps).
  /// If a fresh fix is slow or fails, falls back to [Geolocator.getLastKnownPosition].
  Future<Position> getCurrentLocation() async =>
      (await getCurrentFix()).position;

  Future<LocationFix> getCurrentFix({bool requestPermission = true}) async {
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        throw StateError('Location services are disabled.');
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied && requestPermission) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          throw StateError('Location permissions are denied');
        }
      }

      if (permission == LocationPermission.deniedForever ||
          permission == LocationPermission.denied) {
        throw StateError('Location permissions are unavailable');
      }

      final position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
        timeLimit: const Duration(seconds: 10),
      );
      return LocationFix(position);
    } catch (_) {
      try {
        final lastKnown = await Geolocator.getLastKnownPosition();
        if (lastKnown != null) return LocationFix(lastKnown, isCached: true);
      } catch (_) {
        /* unsupported on web; use the application cache */
      }
      throw StateError('Location unavailable');
    }
  }
}
