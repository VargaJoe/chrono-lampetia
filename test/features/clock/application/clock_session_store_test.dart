// Copyright (c) 2025-2026 VargaJoe
// SPDX-License-Identifier: LicenseRef-Chrono-Lampetia-1.0

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:solar_time/src/features/clock/application/clock_session_store.dart';
import 'package:solar_time/src/features/location/domain/location_state.dart';

const _budapest = SavedLocation(
  name: 'Budapest',
  latitude: 47.5,
  longitude: 19.04,
);
const _london = SavedLocation(name: 'London', latitude: 51.5, longitude: -0.12);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late SharedPreferences preferences;
  late ClockSessionStore store;
  final now = DateTime.utc(2026, 10, 22, 10);

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    preferences = await SharedPreferences.getInstance();
    store = ClockSessionStore(preferences: () async => preferences);
  });

  test(
    'round-trip retains source, both locations, capture time and fixed time',
    () async {
      final fixed = DateTime(2026, 3, 29, 3, 15, 37, 123, 456);
      final captured = DateTime.utc(2026, 10, 22, 9, 59, 30);
      await store.save(
        ClockSession(
          source: LocationSourceType.manual,
          manualLocation: _london,
          gpsLocation: _budapest,
          gpsCapturedAt: captured,
          fixedTimeMode: true,
          fixedDateTime: fixed,
          savedLocations: [_budapest, _london],
        ),
      );
      final restored = await store.load(now.add(const Duration(days: 1)));

      expect(restored.source, LocationSourceType.manual);
      expect(restored.activeLocation, _london);
      expect(restored.manualLocation, _london);
      expect(restored.gpsLocation, _budapest);
      expect(restored.gpsCapturedAt, captured);
      expect(restored.fixedTimeMode, isTrue);
      expect(restored.fixedDateTime, fixed);
      expect(restored.savedLocations, [_budapest, _london]);
    },
  );

  test('missing preferences leave location empty and time mode live', () async {
    final restored = await store.load(now);

    expect(restored.source, LocationSourceType.gps);
    expect(restored.activeLocation, isNull);
    expect(restored.manualLocation, isNull);
    expect(restored.gpsCapturedAt, isNull);
    expect(restored.fixedTimeMode, isFalse);
    expect(restored.fixedDateTime, now);
    expect(restored.savedLocations, isEmpty);
  });

  test(
    'valid legacy widget coordinates migrate without changing legacy values',
    () async {
      await preferences.setDouble('widgetLastLatitude', _budapest.latitude);
      await preferences.setDouble('widgetLastLongitude', _budapest.longitude);
      final restored = await store.load(now);

      expect(restored.source, LocationSourceType.gps);
      expect(restored.gpsLocation?.latitude, _budapest.latitude);
      expect(restored.gpsLocation?.longitude, _budapest.longitude);
      expect(restored.gpsCapturedAt, isNull);
      expect(preferences.getDouble('widgetLastLatitude'), _budapest.latitude);
      expect(preferences.getDouble('widgetLastLongitude'), _budapest.longitude);
    },
  );

  test('corrupted legacy saved entries do not discard valid entries', () async {
    await preferences.setStringList('savedLocations', [
      jsonEncode(_budapest.toJson()),
      'invalid JSON',
      'null',
      '[]',
      jsonEncode({'name': 'missing longitude', 'latitude': 47.5}),
      jsonEncode({'latitude': 91, 'longitude': 19.04}),
      jsonEncode(_london.toJson()),
      jsonEncode(_budapest.toJson()),
    ]);
    final restored = await store.load(now);

    expect(restored.savedLocations, [_budapest, _london]);
    expect(preferences.getStringList('savedLocations'), hasLength(8));
  });

  test(
    'a malformed legacy GPS key does not discard valid saved places',
    () async {
      await preferences.setStringList('savedLocations', [
        jsonEncode(_london.toJson()),
      ]);
      await preferences.setString('widgetLastLatitude', 'not a coordinate');
      await preferences.setDouble('widgetLastLongitude', 19.04);
      final restored = await store.load(now);

      expect(restored.activeLocation, isNull);
      expect(restored.savedLocations, [_london]);
    },
  );

  test(
    'invalid or partial legacy GPS coordinates are not used as a location',
    () async {
      for (final latitude in [double.nan, double.infinity, 91.0, -91.0]) {
        await preferences.setDouble('widgetLastLatitude', latitude);
        await preferences.setDouble('widgetLastLongitude', 19.04);
        expect((await store.load(now)).activeLocation, isNull);
      }
      await preferences.setDouble('widgetLastLatitude', 47.5);
      for (final longitude in [double.nan, double.infinity, 181.0, -181.0]) {
        await preferences.setDouble('widgetLastLongitude', longitude);
        expect((await store.load(now)).activeLocation, isNull);
      }
      await preferences.remove('widgetLastLongitude');
      expect((await store.load(now)).activeLocation, isNull);
    },
  );

  test('invalid modern saved entries are skipped individually', () async {
    final document =
        ClockSession(
          fixedDateTime: now,
          manualLocation: _london,
          source: LocationSourceType.manual,
        ).toJson();
    document['savedLocations'] = [
      _budapest.toJson(),
      {'name': 'outside range', 'latitude': 0, 'longitude': -181},
      {'name': 42, 'latitude': 0, 'longitude': 0},
      null,
      _london.toJson(),
    ];
    await preferences.setString(
      ClockSessionStore.preferenceKey,
      jsonEncode(document),
    );
    final restored = await store.load(now);

    expect(restored.activeLocation, _london);
    expect(restored.savedLocations, [_budapest, _london]);
  });

  test(
    'corrupt or unsupported modern document falls back to valid legacy data',
    () async {
      await preferences.setStringList('savedLocations', [
        jsonEncode(_london.toJson()),
      ]);
      await preferences.setDouble('widgetLastLatitude', 47.5);
      await preferences.setDouble('widgetLastLongitude', 19.04);
      for (final raw in ['not JSON', '[]', '{"version":2}']) {
        await preferences.setString(ClockSessionStore.preferenceKey, raw);
        final restored = await store.load(now);
        expect(restored.gpsLocation?.latitude, 47.5);
        expect(restored.savedLocations, [_london]);
      }
    },
  );

  test('valid coordinate boundaries remain acceptable', () {
    for (final location in [
      const SavedLocation(latitude: 90, longitude: 180),
      const SavedLocation(latitude: -90, longitude: -180),
      const SavedLocation(latitude: 0, longitude: 0),
    ]) {
      expect(location.isValid, isTrue);
      expect(SavedLocation.fromJson(location.toJson()), location);
    }
  });
}
