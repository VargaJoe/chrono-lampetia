// Copyright (c) 2025-2026 VargaJoe
// SPDX-License-Identifier: LicenseRef-Chrono-Lampetia-1.0

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:solar_time/src/core/solar_time_calculator.dart';
import 'package:solar_time/src/features/clock/application/clock_controller.dart';
import 'package:solar_time/src/features/clock/application/clock_session_store.dart';
import 'package:solar_time/src/features/location/application/location_service.dart';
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
  late _ControlledStore store;
  late DateTime currentTime;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    preferences = await SharedPreferences.getInstance();
    store = _ControlledStore(preferences);
    currentTime = DateTime.utc(2026, 10, 22, 10);
  });

  ClockController controllerFor(_FakeLocationService service) {
    final controller = ClockController(
      store: store,
      locationService: service,
      now: () => currentTime,
      automaticTimers: false,
    );
    addTearDown(controller.dispose);
    return controller;
  }

  test(
    'GPS coordinates and source persist through later clock ticks',
    () async {
      final captured = currentTime;
      final service = _FakeLocationService(
        (_) async => _fix(40.71, -74, captured),
      );
      final controller = controllerFor(service);
      await controller.initialize();
      final location = controller.activeLocation;

      expect(controller.locationSource, LocationSourceType.gps);
      expect(location?.latitude, 40.71);
      expect(location?.longitude, -74);
      expect(controller.gpsCapturedAt, captured);
      expect(controller.usingCachedGps, isFalse);
      expect(controller.running, isTrue);

      for (final elapsed in [1, 60, 3600]) {
        currentTime = captured.add(Duration(seconds: elapsed));
        controller.tick();
        expect(controller.activeLocation, location);
        expect(controller.locationSource, LocationSourceType.gps);
        expect(controller.civilTime, currentTime);
        expect(
          controller.solarTime,
          SolarTimeCalculator().calculateSolarTime(
            latitude: 40.71,
            longitude: -74,
            date: currentTime,
          ),
        );
      }
      expect(service.permissionRequests, [true]);
      final restored = await store.load(currentTime);
      expect(restored.source, LocationSourceType.gps);
      expect(restored.gpsLocation, location);
      expect(restored.gpsCapturedAt, captured);
    },
  );

  test(
    'manual source and exact fixed time survive a controller restart',
    () async {
      final service = _FakeLocationService.unavailable();
      final first = controllerFor(service);
      await first.initialize();
      await first.selectLocation(LocationSourceType.manual, _london);
      final fixed = DateTime(2026, 3, 29, 3, 15, 37, 123, 456);
      await first.setTimeSettings(true, fixed);
      await first.addSavedLocation(_london);
      currentTime = currentTime.add(const Duration(days: 2));

      final restartedService = _FakeLocationService.unavailable();
      final restarted = controllerFor(restartedService);
      await restarted.initialize();
      restarted.tick();
      expect(restarted.locationSource, LocationSourceType.manual);
      expect(restarted.activeLocation, _london);
      expect(restarted.savedLocations, [_london]);
      expect(restarted.isFixedTimeMode, isTrue);
      expect(restarted.fixedDateTime, fixed);
      expect(restarted.civilTime, fixed);
      expect(restarted.running, isFalse);
      expect(
        restarted.solarTime,
        SolarTimeCalculator().calculateSolarTime(
          latitude: _london.latitude,
          longitude: _london.longitude,
          date: fixed,
        ),
      );
      expect(restartedService.permissionRequests, isEmpty);
    },
  );

  test(
    'missing GPS retains migrated widget cache and labels it cached',
    () async {
      await preferences.setDouble('widgetLastLatitude', _budapest.latitude);
      await preferences.setDouble('widgetLastLongitude', _budapest.longitude);
      final controller = controllerFor(_FakeLocationService.unavailable());
      await controller.initialize();

      expect(controller.activeLocation?.latitude, _budapest.latitude);
      expect(controller.activeLocation?.longitude, _budapest.longitude);
      expect(controller.usingCachedGps, isTrue);
      expect(controller.notice?.toLowerCase(), contains('cached'));
      expect(controller.solarTime, isNotNull);
      currentTime = currentTime.add(const Duration(minutes: 2));
      controller.tick();
      expect(controller.activeLocation?.longitude, _budapest.longitude);
      expect(preferences.getDouble('widgetLastLongitude'), _budapest.longitude);
    },
  );

  test('fresh-install GPS failure never invents a default location', () async {
    final controller = controllerFor(_FakeLocationService.unavailable());
    await controller.initialize();
    currentTime = currentTime.add(const Duration(minutes: 1));
    controller.tick();

    expect(controller.initialized, isTrue);
    expect(controller.loading, isFalse);
    expect(controller.activeLocation, isNull);
    expect(controller.solarTime, isNull);
    expect(controller.offset, isNull);
    expect(controller.running, isFalse);
    expect(controller.usingCachedGps, isFalse);
    expect(controller.notice?.toLowerCase(), contains('manual'));
  });

  test('provider fallback fix is labelled cached and persisted', () async {
    final service = _FakeLocationService(
      (_) async => _fix(
        47.5,
        19.04,
        currentTime.subtract(const Duration(hours: 1)),
        cached: true,
      ),
    );
    final controller = controllerFor(service);
    await controller.initialize();

    expect(controller.usingCachedGps, isTrue);
    expect(controller.notice?.toLowerCase(), contains('cached'));
    expect(
      (await store.load(currentTime)).gpsLocation,
      controller.activeLocation,
    );
  });

  test('older OS cached GPS cannot replace a newer persisted fix', () async {
    final captured = currentTime.subtract(const Duration(minutes: 1));
    await store.save(
      ClockSession(
        gpsLocation: _budapest,
        gpsCapturedAt: captured,
        fixedDateTime: currentTime,
      ),
    );
    final service = _FakeLocationService(
      (_) async => _fix(
        _london.latitude,
        _london.longitude,
        captured.subtract(const Duration(hours: 2)),
        cached: true,
      ),
    );
    final controller = controllerFor(service);
    await controller.initialize();

    expect(controller.activeLocation?.latitude, _budapest.latitude);
    expect(controller.activeLocation?.longitude, _budapest.longitude);
    expect(controller.gpsCapturedAt, captured);
    expect(controller.usingCachedGps, isTrue);
    expect(controller.notice?.toLowerCase(), contains('cached'));
    expect(controller.loading, isFalse);
    final restored = await store.load(currentTime);
    expect(restored.gpsLocation?.latitude, _budapest.latitude);
    expect(restored.gpsLocation?.longitude, _budapest.longitude);
    expect(restored.gpsCapturedAt, captured);
  });

  test('newer OS cached GPS replaces an older persisted fix', () async {
    final captured = currentTime.subtract(const Duration(minutes: 1));
    await store.save(
      ClockSession(
        gpsLocation: _budapest,
        gpsCapturedAt: captured.subtract(const Duration(hours: 2)),
        fixedDateTime: currentTime,
      ),
    );
    final service = _FakeLocationService(
      (_) async =>
          _fix(_london.latitude, _london.longitude, captured, cached: true),
    );
    final controller = controllerFor(service);
    await controller.initialize();

    expect(controller.activeLocation?.latitude, _london.latitude);
    expect(controller.activeLocation?.longitude, _london.longitude);
    expect(controller.gpsCapturedAt, captured);
    expect(controller.usingCachedGps, isTrue);
    expect(controller.notice?.toLowerCase(), contains('cached'));
    final restored = await store.load(currentTime);
    expect(restored.gpsLocation, controller.activeLocation);
    expect(restored.gpsCapturedAt, captured);
  });

  test('invalid GPS fixes preserve the last committed cache', () async {
    final service = _FakeLocationService(
      (_) async => _fix(47.5, 19.04, currentTime),
    );
    final controller = controllerFor(service);
    await controller.initialize();
    final previous = controller.activeLocation;
    final captured = controller.gpsCapturedAt;
    for (final coordinates in [
      (latitude: double.nan, longitude: 19.04),
      (latitude: 47.5, longitude: double.infinity),
      (latitude: 91.0, longitude: 19.04),
      (latitude: 47.5, longitude: -181.0),
    ]) {
      service.fetch =
          (_) async => _fix(
            coordinates.latitude,
            coordinates.longitude,
            currentTime.add(const Duration(minutes: 1)),
          );
      await controller.refreshLocation();
      expect(controller.activeLocation, previous);
      expect(controller.gpsCapturedAt, captured);
      expect(controller.usingCachedGps, isTrue);
      expect(controller.loading, isFalse);
      expect((await store.load(currentTime)).gpsLocation, previous);
    }
  });

  test('delayed GPS cannot replace a newer committed manual choice', () async {
    final pending = Completer<LocationFix>();
    final service = _FakeLocationService((_) => pending.future);
    final controller = controllerFor(service);
    final initialization = controller.initialize();
    await service.firstRequest.future;
    await controller.selectLocation(LocationSourceType.manual, _london);
    pending.complete(_fix(47.5, 19.04, currentTime));
    await initialization;

    expect(controller.locationSource, LocationSourceType.manual);
    expect(controller.activeLocation, _london);
    expect(controller.loading, isFalse);
    expect((await store.load(currentTime)).activeLocation, _london);
  });

  test(
    'concurrent time, location and saved-place writes retain all changes',
    () async {
      final controller = controllerFor(_FakeLocationService.unavailable());
      await controller.initialize();
      final gate = Completer<void>();
      final started = Completer<void>();
      store.nextSaveGate = gate;
      store.nextSaveStarted = started;
      final fixed = DateTime.utc(2027, 1, 1, 12, 34, 56);
      final timeWrite = controller.setTimeSettings(true, fixed);
      await started.future;
      final locationWrite = controller.selectLocation(
        LocationSourceType.manual,
        _london,
      );
      final savedWrite = controller.addSavedLocation(_budapest);
      expect(controller.isFixedTimeMode, isFalse);
      expect(controller.activeLocation, isNull);
      gate.complete();
      await Future.wait([timeWrite, locationWrite, savedWrite]);

      expect(controller.isFixedTimeMode, isTrue);
      expect(controller.fixedDateTime, fixed);
      expect(controller.activeLocation, _london);
      expect(controller.savedLocations, [_budapest]);
      final restored = await store.load(currentTime);
      expect(restored.fixedTimeMode, isTrue);
      expect(restored.fixedDateTime, fixed);
      expect(restored.activeLocation, _london);
      expect(restored.savedLocations, [_budapest]);
    },
  );

  test(
    'failed persistence keeps prior committed location and permits retry',
    () async {
      final controller = controllerFor(_FakeLocationService.unavailable());
      await controller.initialize();
      await controller.selectLocation(LocationSourceType.manual, _budapest);
      final previousSolar = controller.solarTime;
      store.failNextSave = true;
      await expectLater(
        controller.selectLocation(LocationSourceType.manual, _london),
        throwsA(isA<StateError>()),
      );

      expect(controller.activeLocation, _budapest);
      expect(controller.solarTime, previousSolar);
      expect((await store.load(currentTime)).activeLocation, _budapest);
      await controller.selectLocation(LocationSourceType.manual, _london);
      expect(controller.activeLocation, _london);
      expect((await store.load(currentTime)).activeLocation, _london);
    },
  );

  test(
    'failed manual save during GPS refresh clears the loading state',
    () async {
      final service = _FakeLocationService(
        (_) async => _fix(47.5, 19.04, currentTime),
      );
      final controller = controllerFor(service);
      await controller.initialize();
      final previous = controller.activeLocation;
      final delayed = Completer<LocationFix>();
      service.fetch = (_) => delayed.future;
      final refresh = controller.refreshLocation();
      expect(controller.loading, isTrue);
      store.failNextSave = true;
      await expectLater(
        controller.selectLocation(LocationSourceType.manual, _london),
        throwsA(isA<StateError>()),
      );
      delayed.complete(_fix(10, 20, currentTime));
      await refresh;

      expect(controller.locationSource, LocationSourceType.gps);
      expect(controller.activeLocation, previous);
      expect(controller.loading, isFalse);
      await controller.selectLocation(LocationSourceType.manual, _london);
      expect(controller.activeLocation, _london);
    },
  );

  test(
    'settings changed while loading are not overwritten by the old snapshot',
    () async {
      final gate = Completer<void>();
      final started = Completer<void>();
      store.loadGate = gate;
      store.loadStarted = started;
      final controller = controllerFor(_FakeLocationService.unavailable());
      final initialization = controller.initialize();
      await started.future;
      final fixed = DateTime.utc(2027, 1, 2, 3, 4, 5);
      final change = controller.setTimeSettings(true, fixed);
      // Let an immediate write finish; a controller may also queue it until load.
      await Future<void>.delayed(Duration.zero);
      gate.complete();
      await Future.wait([initialization, change]);

      expect(controller.isFixedTimeMode, isTrue);
      expect(controller.fixedDateTime, fixed);
      expect(controller.civilTime, fixed);
      expect((await store.load(currentTime)).fixedDateTime, fixed);
    },
  );

  test(
    'disposing during a GPS request suppresses its result and notifications',
    () async {
      final pending = Completer<LocationFix>();
      final service = _FakeLocationService((_) => pending.future);
      final controller = ClockController(
        store: store,
        locationService: service,
        now: () => currentTime,
        automaticTimers: false,
      );
      var notifications = 0;
      controller.addListener(() => notifications++);
      final initialization = controller.initialize();
      await service.firstRequest.future;
      controller.dispose();
      final before = notifications;
      pending.complete(_fix(47.5, 19.04, currentTime));
      await initialization;

      expect(notifications, before);
      expect(controller.activeLocation, isNull);
      expect(preferences.containsKey(ClockSessionStore.preferenceKey), isFalse);
    },
  );

  test(
    'invalid manual and saved coordinates are rejected without committing',
    () async {
      final controller = controllerFor(_FakeLocationService.unavailable());
      await controller.initialize();
      await controller.selectLocation(LocationSourceType.manual, _budapest);
      for (final invalid in [
        const SavedLocation(latitude: double.nan, longitude: 0),
        const SavedLocation(latitude: 0, longitude: double.nan),
        const SavedLocation(latitude: double.infinity, longitude: 0),
        const SavedLocation(latitude: 91, longitude: 0),
        const SavedLocation(latitude: -91, longitude: 0),
        const SavedLocation(latitude: 0, longitude: 181),
        const SavedLocation(latitude: 0, longitude: -181),
      ]) {
        await expectLater(
          controller.selectLocation(LocationSourceType.manual, invalid),
          throwsFormatException,
        );
        expect(
          () => controller.addSavedLocation(invalid),
          throwsFormatException,
        );
        expect(
          () => controller.replaceSavedLocations([_budapest, invalid]),
          throwsFormatException,
        );
      }
      expect(controller.activeLocation, _budapest);
      expect(controller.savedLocations, isEmpty);
      expect((await store.load(currentTime)).activeLocation, _budapest);
    },
  );
}

LocationFix _fix(
  double latitude,
  double longitude,
  DateTime timestamp, {
  bool cached = false,
}) => LocationFix(
  Position(
    latitude: latitude,
    longitude: longitude,
    timestamp: timestamp,
    accuracy: 1,
    altitude: 0,
    altitudeAccuracy: 1,
    heading: 0,
    headingAccuracy: 1,
    speed: 0,
    speedAccuracy: 1,
  ),
  isCached: cached,
);

class _FakeLocationService extends LocationService {
  _FakeLocationService(this.fetch);
  _FakeLocationService.unavailable()
    : this((_) async => throw StateError('GPS unavailable'));
  Future<LocationFix> Function(bool) fetch;
  final firstRequest = Completer<void>();
  final permissionRequests = <bool>[];

  @override
  Future<LocationFix> getCurrentFix({bool requestPermission = true}) {
    permissionRequests.add(requestPermission);
    if (!firstRequest.isCompleted) firstRequest.complete();
    return fetch(requestPermission);
  }
}

class _ControlledStore extends ClockSessionStore {
  _ControlledStore(SharedPreferences preferences)
    : super(preferences: () async => preferences);
  bool failNextSave = false;
  Completer<void>? nextSaveGate;
  Completer<void>? nextSaveStarted;
  Completer<void>? loadGate;
  Completer<void>? loadStarted;

  @override
  Future<ClockSession> load(DateTime now) async {
    final snapshot = await super.load(now);
    loadStarted?.complete();
    loadStarted = null;
    final gate = loadGate;
    loadGate = null;
    if (gate != null) await gate.future;
    return snapshot;
  }

  @override
  Future<void> save(ClockSession session) async {
    final gate = nextSaveGate;
    nextSaveGate = null;
    nextSaveStarted?.complete();
    nextSaveStarted = null;
    if (gate != null) await gate.future;
    if (failNextSave) {
      failNextSave = false;
      throw StateError('Simulated persistence failure');
    }
    await super.save(session);
  }
}
