// Copyright (c) 2025-2026 VargaJoe
// SPDX-License-Identifier: LicenseRef-Chrono-Lampetia-1.0

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:solar_time/main.dart';
import 'package:solar_time/src/core/theme/app_skin.dart';
import 'package:solar_time/src/core/theme/clock_theme.dart';
import 'package:solar_time/src/features/clock/application/clock_controller.dart';
import 'package:solar_time/src/features/clock/application/clock_session_store.dart';
import 'package:solar_time/src/features/clock/presentation/analog_clock.dart';
import 'package:solar_time/src/features/clock/presentation/helio_home.dart';
import 'package:solar_time/src/features/settings/domain/display_preferences.dart';
import 'package:solar_time/src/features/settings/presentation/location_settings_page.dart';
import 'package:solar_time/src/features/location/application/location_service.dart';

class _UnavailableGps extends LocationService {
  @override
  Future<LocationFix> getCurrentFix({bool requestPermission = true}) async =>
      throw StateError('GPS off');
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets(
    'returning from GPS to manual restores the previous unsaved manual draft',
    (tester) async {
      const manual = SavedLocation(
        name: 'Manual draft',
        latitude: 47.5,
        longitude: 19.04,
      );
      const gps = SavedLocation(name: 'GPS', latitude: 40.7, longitude: -74);
      final store = ClockSessionStore();
      await store.save(
        ClockSession(
          manualLocation: manual,
          gpsLocation: gps,
          fixedDateTime: DateTime(2026, 10, 22, 12),
        ),
      );
      final clock = ClockController(
        store: store,
        locationService: _UnavailableGps(),
        automaticTimers: false,
      );
      await clock.initialize();
      await tester.pumpWidget(
        MaterialApp(
          home: MyHomePage(
            title: 'Test',
            currentThemeMode: ThemeMode.light,
            setThemeMode: (_) {},
            selectedSkin: AppSkin.helio,
            setSelectedSkin: (_) {},
            displayPreferences: DisplayPreferences.defaults(),
            onDisplayPreferencesChanged: (_) {},
            clockController: clock,
          ),
        ),
      );
      await tester.pump();
      final button = tester.widget<HelioGlassFab>(
        find.widgetWithIcon(HelioGlassFab, Icons.location_on),
      );
      button.onPressed!();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      final page = tester.widget<LocationSettingsPage>(
        find.byType(LocationSettingsPage),
      );
      expect(page.manualLocationDetails, manual);
      expect(clock.activeLocation, gps);
      await tester.pumpWidget(const SizedBox());
      clock.dispose();
    },
  );

  testWidgets(
    'fixed analog notifier freezes and resumes without a local timezone conversion',
    (tester) async {
      final time = DateTime.utc(2026, 3, 29, 2, 25, 52);
      final synced = ValueNotifier(time);
      Widget view(bool running) => MaterialApp(
        home: AnalogClock(
          time: time,
          running: running,
          smoothSeconds: true,
          syncedTime: synced,
          clockTheme: ClockTheme.defaultForSkin(AppSkin.classic, false),
        ),
      );
      await tester.pumpWidget(view(false));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump(const Duration(seconds: 2));
      expect(synced.value, time);
      expect(synced.value.isUtc, isTrue);
      await tester.pumpWidget(view(true));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump(const Duration(milliseconds: 16));
      expect(synced.value.isAfter(time), isTrue);
      expect(synced.value.isUtc, isTrue);
      await tester.pumpWidget(const SizedBox());
      synced.dispose();
    },
  );

  testWidgets(
    'overlay digital works without analog and unsaved active place is selectable',
    (tester) async {
      const active = SavedLocation(
        name: 'Same name',
        latitude: 40.7,
        longitude: -74,
      );
      final store = ClockSessionStore();
      await store.save(
        ClockSession(
          source: LocationSourceType.manual,
          manualLocation: active,
          fixedTimeMode: true,
          fixedDateTime: DateTime(2026, 10, 22, 12),
          savedLocations: const [
            SavedLocation(name: 'Same name', latitude: 47.5, longitude: 19.04),
          ],
        ),
      );
      final clock = ClockController(store: store, automaticTimers: false);
      await clock.initialize();
      var preferences = DisplayPreferences.defaults().copyWith(
        componentVisibility: {
          for (final item in ClockComponent.values)
            item: item != ClockComponent.analogClock,
        },
      );
      Widget view() => MaterialApp(
        home: MyHomePage(
          title: 'Test',
          currentThemeMode: ThemeMode.light,
          setThemeMode: (_) {},
          selectedSkin: AppSkin.helio,
          setSelectedSkin: (_) {},
          displayPreferences: preferences,
          onDisplayPreferencesChanged: (_) {},
          clockController: clock,
        ),
      );
      await tester.pumpWidget(view());
      await tester.pump();
      expect(find.byType(AnalogClock), findsNothing);
      expect(
        tester
            .widget<HelioDigitalSolar>(find.byType(HelioDigitalSolar))
            .solarTime,
        clock.solarTime,
      );
      expect(tester.takeException(), isNull);
      preferences = DisplayPreferences.defaults();
      await tester.pumpWidget(view());
      await tester.pump();
      expect(
        tester.widget<AnalogClock>(find.byType(AnalogClock)).running,
        isFalse,
      );
      final before =
          tester
              .widget<HelioDigitalSolar>(find.byType(HelioDigitalSolar))
              .solarTime;
      await tester.pump(const Duration(seconds: 5));
      expect(
        tester
            .widget<HelioDigitalSolar>(find.byType(HelioDigitalSolar))
            .solarTime,
        before,
      );
      await tester.pumpWidget(const SizedBox());
      clock.dispose();
    },
  );
}
