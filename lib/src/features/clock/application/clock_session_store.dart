// Copyright (c) 2025-2026 VargaJoe
// SPDX-License-Identifier: LicenseRef-Chrono-Lampetia-1.0

import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:solar_time/src/features/location/domain/location_state.dart';

/// A single document keeps source, coordinates, saved places and time mode
/// together. Legacy preferences are read for migration and never erased.
class ClockSession {
  final LocationSourceType source;
  final SavedLocation? manualLocation;
  final SavedLocation? gpsLocation;
  final DateTime? gpsCapturedAt;
  final bool fixedTimeMode;
  final DateTime fixedDateTime;
  final List<SavedLocation> savedLocations;
  ClockSession({
    this.source = LocationSourceType.gps,
    this.manualLocation,
    this.gpsLocation,
    this.gpsCapturedAt,
    this.fixedTimeMode = false,
    required this.fixedDateTime,
    List<SavedLocation> savedLocations = const [],
  }) : savedLocations = List.unmodifiable(savedLocations);
  SavedLocation? get activeLocation =>
      source == LocationSourceType.manual ? manualLocation : gpsLocation;
  ClockSession copyWith({
    LocationSourceType? source,
    SavedLocation? manualLocation,
    SavedLocation? gpsLocation,
    DateTime? gpsCapturedAt,
    bool? fixedTimeMode,
    DateTime? fixedDateTime,
    List<SavedLocation>? savedLocations,
  }) => ClockSession(
    source: source ?? this.source,
    manualLocation: manualLocation ?? this.manualLocation,
    gpsLocation: gpsLocation ?? this.gpsLocation,
    gpsCapturedAt: gpsCapturedAt ?? this.gpsCapturedAt,
    fixedTimeMode: fixedTimeMode ?? this.fixedTimeMode,
    fixedDateTime: fixedDateTime ?? this.fixedDateTime,
    savedLocations: savedLocations ?? this.savedLocations,
  );
  Map<String, dynamic> toJson() => {
    'version': 1,
    'source': source.name,
    'manualLocation': manualLocation?.toJson(),
    'gpsLocation': gpsLocation?.toJson(),
    'gpsCapturedAt': gpsCapturedAt?.toUtc().toIso8601String(),
    'fixedTimeMode': fixedTimeMode,
    'fixedDateTime': fixedDateTime.toIso8601String(),
    'savedLocations':
        savedLocations.map((location) => location.toJson()).toList(),
  };
  static SavedLocation? decodeLocation(dynamic data) {
    try {
      return SavedLocation.fromJson(Map<String, dynamic>.from(data as Map));
    } on Object {
      return null;
    }
  }

  static List<SavedLocation> decodeLocations(Iterable<dynamic> data) =>
      data.map(decodeLocation).whereType<SavedLocation>().toSet().toList();
  factory ClockSession.fromJson(Map<String, dynamic> json, DateTime now) =>
      ClockSession(
        source:
            json['source'] == 'manual'
                ? LocationSourceType.manual
                : LocationSourceType.gps,
        manualLocation: decodeLocation(json['manualLocation']),
        gpsLocation: decodeLocation(json['gpsLocation']),
        gpsCapturedAt: DateTime.tryParse(
          json['gpsCapturedAt']?.toString() ?? '',
        ),
        fixedTimeMode: json['fixedTimeMode'] == true,
        fixedDateTime:
            DateTime.tryParse(json['fixedDateTime']?.toString() ?? '') ?? now,
        savedLocations: decodeLocations(
          json['savedLocations'] is List
              ? json['savedLocations'] as List
              : const [],
        ),
      );
}

class ClockSessionStore {
  static const preferenceKey = 'clockSession.v1';
  final Future<SharedPreferences> Function() preferences;
  ClockSessionStore({Future<SharedPreferences> Function()? preferences})
    : preferences = preferences ?? SharedPreferences.getInstance;
  static ClockSession? readSession(SharedPreferences prefs, DateTime now) {
    try {
      final raw = prefs.get(preferenceKey);
      if (raw is! String) return null;
      final json = jsonDecode(raw) as Map<String, dynamic>;
      return json['version'] == 1 ? ClockSession.fromJson(json, now) : null;
    } on Object {
      return null;
    }
  }

  Future<ClockSession> load(DateTime now) async {
    final prefs = await preferences();
    final current = readSession(prefs, now);
    if (current != null) return current;
    final saved = <dynamic>[];
    final legacyLocations = prefs.get('savedLocations');
    for (final raw in legacyLocations is List ? legacyLocations : const []) {
      if (raw is! String) continue;
      try {
        saved.add(jsonDecode(raw));
      } on Object {
        /* retain valid entries */
      }
    }
    final lat = prefs.get('widgetLastLatitude');
    final lon = prefs.get('widgetLastLongitude');
    final previousGps =
        lat is num && lon is num
            ? SavedLocation(
              name: 'GPS',
              latitude: lat.toDouble(),
              longitude: lon.toDouble(),
            )
            : null;
    return ClockSession(
      fixedDateTime: now,
      gpsLocation: previousGps?.isValid == true ? previousGps : null,
      savedLocations: ClockSession.decodeLocations(saved),
    );
  }

  Future<void> save(ClockSession session) async {
    final prefs = await preferences();
    if (!await prefs.setString(preferenceKey, jsonEncode(session.toJson()))) {
      throw StateError('Could not save clock settings. Please try again.');
    }
  }
}
