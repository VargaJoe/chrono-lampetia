// Copyright (c) 2025-2026 VargaJoe
// SPDX-License-Identifier: LicenseRef-Chrono-Lampetia-1.0

import 'dart:convert';

enum LocationSourceType { gps, manual }

class SavedLocation {
  final String? name;
  final double latitude;
  final double longitude;
  const SavedLocation({
    this.name,
    required this.latitude,
    required this.longitude,
  });
  bool get isValid =>
      latitude.isFinite &&
      longitude.isFinite &&
      latitude >= -90 &&
      latitude <= 90 &&
      longitude >= -180 &&
      longitude <= 180;
  String get selectionKey => jsonEncode([name, latitude, longitude]);
  Map<String, dynamic> toJson() => {
    'name': name,
    'latitude': latitude,
    'longitude': longitude,
  };
  factory SavedLocation.fromJson(Map<String, dynamic> json) {
    final location = SavedLocation(
      name: json['name'] as String?,
      latitude: (json['latitude'] as num).toDouble(),
      longitude: (json['longitude'] as num).toDouble(),
    );
    if (!location.isValid) throw const FormatException('Invalid coordinates');
    return location;
  }
  @override
  String toString() =>
      name?.isNotEmpty == true
          ? name!
          : 'Lat: ${latitude.toStringAsFixed(2)}, Lon: ${longitude.toStringAsFixed(2)}';
  @override
  bool operator ==(Object other) =>
      other is SavedLocation &&
      name == other.name &&
      latitude == other.latitude &&
      longitude == other.longitude;
  @override
  int get hashCode => Object.hash(name, latitude, longitude);
}
