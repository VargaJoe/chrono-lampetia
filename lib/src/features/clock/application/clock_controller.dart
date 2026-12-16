// Copyright (c) 2025-2026 VargaJoe
// SPDX-License-Identifier: LicenseRef-Chrono-Lampetia-1.0

import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:solar_time/src/core/solar_time_calculator.dart';
import 'package:solar_time/src/features/clock/application/clock_session_store.dart';
import 'package:solar_time/src/features/location/application/location_service.dart';
import 'package:solar_time/src/features/location/domain/location_state.dart';

/// One committed location drives the clock, map and widget. Writes are ordered;
/// GPS results from before a newer location choice are discarded.
class ClockController extends ChangeNotifier {
  final ClockSessionStore store;
  final LocationService locationService;
  final DateTime Function() now;
  final Future<void> Function()? onLocationCommitted;
  final bool automaticTimers;
  final _calculator = SolarTimeCalculator();
  late ClockSession _session;
  Future<void>? _initialization;
  final _loaded = Completer<void>();
  Future<void> _writes = Future.value();
  Timer? _clockTimer;
  Timer? _gpsTimer;
  bool _disposed = false;
  bool _suspended = false;
  bool initialized = false;
  bool loading = true;
  bool usingCachedGps = false;
  String? notice;
  int _locationRevision = 0;
  int _pendingLocationChanges = 0;
  DateTime? solarTime;
  late DateTime civilTime;
  Duration? offset;
  ClockController({
    ClockSessionStore? store,
    LocationService? locationService,
    DateTime Function()? now,
    this.onLocationCommitted,
    this.automaticTimers = true,
  }) : store = store ?? ClockSessionStore(),
       locationService = locationService ?? LocationService(),
       now = now ?? DateTime.now {
    civilTime = this.now();
    _session = ClockSession(fixedDateTime: civilTime);
  }
  LocationSourceType get locationSource => _session.source;
  SavedLocation? get activeLocation => _session.activeLocation;
  SavedLocation? get manualLocation => _session.manualLocation;
  List<SavedLocation> get savedLocations => _session.savedLocations;
  DateTime? get gpsCapturedAt => _session.gpsCapturedAt;
  bool get isFixedTimeMode => _session.fixedTimeMode;
  DateTime get fixedDateTime => _session.fixedDateTime;
  bool get running =>
      initialized && activeLocation != null && !isFixedTimeMode && !_suspended;
  Future<void> initialize() => _initialization ??= _initialize();
  Future<void> _initialize() async {
    try {
      _session = await store.load(now());
      if (_disposed) return;
      initialized = true;
      loading = false;
      usingCachedGps =
          locationSource == LocationSourceType.gps && activeLocation != null;
      notice = usingCachedGps ? 'Using cached GPS location.' : null;
      tick();
      _startTimers();
      if (!_loaded.isCompleted) _loaded.complete();
      if (locationSource == LocationSourceType.gps) await refreshLocation();
    } catch (_) {
      if (_disposed) return;
      initialized = true;
      loading = false;
      notice = 'Could not load saved settings. Choose a location to continue.';
      tick();
      _startTimers();
    } finally {
      if (!_loaded.isCompleted) _loaded.complete();
    }
  }

  void tick() {
    if (_disposed) return;
    civilTime = isFixedTimeMode ? fixedDateTime : now();
    final location = activeLocation;
    solarTime =
        location == null
            ? null
            : _calculator.calculateSolarTime(
              latitude: location.latitude,
              longitude: location.longitude,
              date: civilTime,
            );
    offset =
        solarTime == null
            ? null
            : _calculator.calculateOffset(
              solarTime: solarTime!,
              localTime: civilTime,
            );
    notifyListeners();
  }

  void _startTimers() {
    _clockTimer?.cancel();
    _gpsTimer?.cancel();
    if (!automaticTimers || _suspended || _disposed) return;
    if (!isFixedTimeMode) {
      _clockTimer = Timer.periodic(const Duration(seconds: 1), (_) => tick());
    }
    _gpsTimer = Timer.periodic(const Duration(minutes: 1), (_) {
      if (locationSource == LocationSourceType.gps && !loading) {
        unawaited(refreshLocation(requestPermission: false));
      }
    });
  }

  void suspend() {
    _suspended = true;
    _clockTimer?.cancel();
    _gpsTimer?.cancel();
    if (!_disposed) notifyListeners();
  }

  void resume() {
    _suspended = false;
    tick();
    _startTimers();
    if (initialized && locationSource == LocationSourceType.gps) {
      unawaited(refreshLocation(requestPermission: false));
    }
  }

  Future<void> _commit(ClockSession Function(ClockSession) change) {
    if (_disposed) return Future.value();
    if (!initialized) {
      unawaited(initialize());
      return _loaded.future.then((_) => _commit(change));
    }
    final write = _writes.catchError((Object _) {}).then((_) async {
      if (_disposed) return;
      final next = change(_session);
      if (identical(next, _session)) return;
      await store.save(next);
      if (_disposed) return;
      _session = next;
      tick();
    });
    _writes = write;
    return write;
  }

  Future<void> selectLocation(
    LocationSourceType source,
    SavedLocation? location,
  ) async {
    if (source == LocationSourceType.manual &&
        (location == null || !location.isValid)) {
      throw const FormatException('Choose valid latitude and longitude.');
    }
    final revision = ++_locationRevision;
    ++_pendingLocationChanges;
    try {
      await _commit(
        (current) => current.copyWith(
          source: source,
          manualLocation: source == LocationSourceType.manual ? location : null,
        ),
      );
    } catch (_) {
      if (!_disposed && revision == _locationRevision) {
        loading = false;
        tick();
      }
      rethrow;
    } finally {
      --_pendingLocationChanges;
    }
    if (_disposed || revision != _locationRevision) return;
    loading = false;
    usingCachedGps = source == LocationSourceType.gps && activeLocation != null;
    notice = usingCachedGps ? 'Using cached GPS location.' : null;
    tick();
    await _notifyWidget();
    if (source == LocationSourceType.gps &&
        !_disposed &&
        revision == _locationRevision) {
      await refreshLocation();
    }
  }

  Future<void> refreshLocation({bool requestPermission = true}) async {
    if (_disposed ||
        !initialized ||
        locationSource != LocationSourceType.gps ||
        _pendingLocationChanges > 0) {
      return;
    }
    final revision = ++_locationRevision;
    loading = true;
    notifyListeners();
    var receivedFix = false;
    try {
      final fix = await locationService.getCurrentFix(
        requestPermission: requestPermission,
      );
      if (_disposed ||
          revision != _locationRevision ||
          locationSource != LocationSourceType.gps) {
        return;
      }
      final location = SavedLocation(
        name: 'GPS',
        latitude: fix.position.latitude,
        longitude: fix.position.longitude,
      );
      if (!location.isValid) {
        throw const FormatException('Invalid GPS coordinates');
      }
      receivedFix = true;
      var ignoredOlderFix = false;
      await _commit((current) {
        if (revision != _locationRevision ||
            current.source != LocationSourceType.gps) {
          return current;
        }
        final previousCapture = current.gpsCapturedAt;
        if (previousCapture != null &&
            fix.position.timestamp.isBefore(previousCapture)) {
          ignoredOlderFix = true;
          return current;
        }
        return current.copyWith(
          gpsLocation: location,
          gpsCapturedAt: fix.position.timestamp,
        );
      });
      if (_disposed || revision != _locationRevision) return;
      usingCachedGps = fix.isCached || ignoredOlderFix;
      notice =
          usingCachedGps
              ? 'Using cached GPS location; a fresh fix is unavailable.'
              : null;
      await _notifyWidget();
    } catch (_) {
      if (_disposed || revision != _locationRevision) return;
      usingCachedGps = activeLocation != null;
      notice =
          receivedFix
              ? 'Could not save the GPS location. Please refresh to try again.'
              : usingCachedGps
              ? 'Using cached GPS location; GPS is unavailable.'
              : 'Location unavailable. Choose a manual location.';
    } finally {
      if (!_disposed && revision == _locationRevision) {
        loading = false;
        tick();
      }
    }
  }

  Future<void> setTimeSettings(bool fixed, DateTime dateTime) async {
    await _commit(
      (current) =>
          current.copyWith(fixedTimeMode: fixed, fixedDateTime: dateTime),
    );
    _startTimers();
  }

  Future<void> addSavedLocation(SavedLocation location) {
    if (!location.isValid) throw const FormatException('Invalid coordinates');
    return _commit(
      (current) =>
          current.savedLocations.contains(location)
              ? current
              : current.copyWith(
                savedLocations: [...current.savedLocations, location],
              ),
    );
  }

  Future<void> replaceSavedLocations(List<SavedLocation> locations) {
    if (locations.any((location) => !location.isValid)) {
      throw const FormatException('Invalid coordinates');
    }
    return _commit(
      (current) => current.copyWith(savedLocations: locations.toSet().toList()),
    );
  }

  Future<void> _notifyWidget() async {
    if (activeLocation == null) return;
    try {
      await onLocationCommitted?.call();
    } catch (error) {
      debugPrint('Widget refresh deferred: $error');
    }
  }

  @override
  void dispose() {
    _disposed = true;
    if (!_loaded.isCompleted) _loaded.complete();
    ++_locationRevision;
    _clockTimer?.cancel();
    _gpsTimer?.cancel();
    super.dispose();
  }
}
